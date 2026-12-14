// Règles d'évaluation affichées dans la synthèse du rapport.
import type { Health, Level, MonItReport, Volume } from '../types'
import { ageInDays, formatPercent, formatRelative } from './format'

export const DISK_WARNING = 0.8
export const DISK_CRITICAL = 0.9

const rank: Record<Level, number> = { unknown: 0, ok: 1, warn: 2, crit: 3 }

export function worst(...levels: Level[]): Level {
  return levels.reduce<Level>((acc, level) => (rank[level] > rank[acc] ? level : acc), 'unknown')
}

export function usageRatio(volume: Pick<Volume, 'usedBytes' | 'freeBytes'>): number {
  const total = volume.usedBytes + volume.freeBytes
  return total > 0 ? volume.usedBytes / total : 0
}

export function usageLevel(ratio: number): Level {
  if (ratio >= DISK_CRITICAL) return 'crit'
  if (ratio >= DISK_WARNING) return 'warn'
  return 'ok'
}

/** Statuts OpenManage : Ok / Non-Critical / Critical / Unknown. */
export function omLevel(status: string): Level {
  const value = status.trim().toLowerCase()
  if (value === 'ok') return 'ok'
  if (value.startsWith('non-critical') || value === 'warning') return 'warn'
  if (!value || value === 'unknown') return 'unknown'
  return 'crit'
}

export function storageHealth(report: MonItReport): Health {
  const section = report.sections.disks
  if (section.status !== 'ok' || !section.data?.length) return { level: 'unknown', label: 'Non disponible' }
  const fullest = section.data.reduce((a, b) => (usageRatio(b) > usageRatio(a) ? b : a))
  const ratio = usageRatio(fullest)
  const level = usageLevel(ratio)
  const label = level === 'ok' ? 'Espace suffisant' : level === 'warn' ? 'Espace à surveiller' : 'Espace critique'
  return { level, label, detail: `${fullest.name} utilisé à ${formatPercent(ratio)}` }
}

export function hardwareHealth(report: MonItReport): Health {
  const levels: Level[] = []
  const problems: string[] = []
  const physical = report.sections.physicalDisks
  if (physical.status === 'ok' && physical.data) {
    for (const disk of physical.data) {
      const level: Level = disk.health === 'Healthy' ? 'ok' : disk.health === 'Warning' ? 'warn' : 'crit'
      levels.push(level)
      if (level !== 'ok') problems.push(`Disque ${disk.id} : ${disk.health}`)
    }
  }
  const om = report.sections.openManage
  if (om.status === 'ok' && om.data) {
    for (const disk of om.data.physicalDisks) {
      const failing = disk.failurePredicted.toLowerCase() === 'yes'
      const level = failing ? 'crit' : omLevel(disk.status)
      levels.push(level)
      if (level !== 'ok') problems.push(`Disque ${disk.id} : ${failing ? 'défaillance prévue' : disk.status}`)
    }
    for (const vdisk of om.data.virtualDisks) {
      const level = omLevel(vdisk.status)
      levels.push(level)
      if (level !== 'ok') problems.push(`RAID ${vdisk.name} : ${vdisk.state || vdisk.status}`)
    }
    for (const item of om.data.chassis) {
      const level = omLevel(item.severity)
      levels.push(level)
      if (level !== 'ok') problems.push(`${item.component} : ${item.severity}`)
    }
  }
  if (levels.length === 0) return { level: 'unknown', label: 'Non disponible' }
  const level = worst(...levels)
  return {
    level,
    label: level === 'ok' ? 'Aucune anomalie' : `${problems.length} anomalie${problems.length > 1 ? 's' : ''}`,
    detail: problems[0],
  }
}

export function backupHealth(report: MonItReport): Health {
  const reference = new Date(report.generatedAt)
  const levels: Level[] = []
  const details: string[] = []

  const wsb = report.sections.wsb
  if (wsb.status === 'ok' && wsb.data) {
    const age = ageInDays(wsb.data.lastSuccess, reference)
    if (wsb.data.lastResultCode !== 0) {
      levels.push('crit')
      details.push('WSB : dernière sauvegarde en échec')
    } else if (age === null) {
      levels.push('warn')
      details.push('WSB : aucune sauvegarde réussie')
    } else {
      levels.push(age > 2 ? 'warn' : 'ok')
      details.push(`WSB : réussie ${formatRelative(wsb.data.lastSuccess, reference)}`)
    }
  }

  const veeam = report.sections.veeam
  if (veeam.status === 'ok' && veeam.data?.length) {
    const last = veeam.data[0]!
    const age = ageInDays(last.time, reference)
    const level: Level = last.result === 'error' ? 'crit' : last.result === 'warning' || (age ?? 99) > 2 ? 'warn' : 'ok'
    levels.push(level)
    const verb = last.result === 'error' ? 'en échec' : last.result === 'warning' ? 'avec avertissement' : 'réussie'
    details.push(`Veeam : ${verb} ${formatRelative(last.time, reference)}`)
  }

  if (levels.length === 0) return { level: 'unknown', label: 'Aucune sauvegarde détectée' }
  const level = worst(...levels)
  return {
    level,
    label: level === 'ok' ? 'Sauvegardes à jour' : level === 'warn' ? 'À vérifier' : 'Sauvegarde en échec',
    detail: details.join(' · '),
  }
}

export interface SecurityCheck {
  label: string
  level: Level
  value: string
}

export function securityChecks(report: MonItReport): SecurityCheck[] {
  const section = report.sections.security
  if (section.status !== 'ok' || !section.data) return []
  const data = section.data
  const reference = new Date(report.generatedAt)
  const checks: SecurityCheck[] = []

  const patchAge = ageInDays(data.lastHotfix?.installedOn, reference)
  checks.push({
    label: 'Dernière mise à jour Windows',
    level: patchAge === null ? 'unknown' : patchAge > 90 ? 'crit' : patchAge > 45 ? 'warn' : 'ok',
    value: data.lastHotfix
      ? `${data.lastHotfix.id}, ${formatRelative(data.lastHotfix.installedOn, reference)}`
      : 'Inconnue',
  })
  checks.push({
    label: 'Redémarrage en attente',
    level: data.pendingReboot.length ? 'warn' : 'ok',
    value: data.pendingReboot.length ? data.pendingReboot.join(', ') : 'Non',
  })
  if (data.defender) {
    const d = data.defender
    checks.push({
      label: 'Antivirus Microsoft Defender',
      level: !d.antivirusEnabled || !d.realTime ? 'crit' : d.signatureAgeDays > 3 ? 'warn' : 'ok',
      value: !d.antivirusEnabled
        ? 'Désactivé'
        : !d.realTime
          ? 'Protection en temps réel désactivée'
          : `Actif, signatures ${d.signatureAgeDays === 0 ? "du jour" : `de ${d.signatureAgeDays} j`}`,
    })
  } else {
    checks.push({ label: 'Antivirus Microsoft Defender', level: 'unknown', value: 'Non disponible (autre antivirus ?)' })
  }
  if (data.firewall.length) {
    const off = data.firewall.filter((p) => !p.enabled).map((p) => p.name)
    checks.push({
      label: 'Pare-feu Windows',
      level: off.length ? 'warn' : 'ok',
      value: off.length ? `Désactivé : ${off.join(', ')}` : 'Actif sur tous les profils',
    })
  }
  if (data.smb1Enabled !== null) {
    checks.push({ label: 'Protocole SMBv1', level: data.smb1Enabled ? 'crit' : 'ok', value: data.smb1Enabled ? 'Activé' : 'Désactivé' })
  }
  checks.push({
    label: 'Bureau à distance',
    level: data.rdpEnabled && !data.rdpNla ? 'crit' : 'ok',
    value: !data.rdpEnabled ? 'Désactivé' : data.rdpNla ? 'Activé avec NLA' : 'Activé sans NLA',
  })
  checks.push({ label: 'Contrôle de compte (UAC)', level: data.uacEnabled ? 'ok' : 'warn', value: data.uacEnabled ? 'Activé' : 'Désactivé' })
  return checks
}

export function securityHealth(report: MonItReport): Health {
  const checks = securityChecks(report)
  if (!checks.length) return { level: 'unknown', label: 'Non disponible' }
  const failing = checks.filter((c) => c.level === 'warn' || c.level === 'crit')
  const level = worst(...checks.map((c) => c.level))
  return {
    level: level === 'unknown' ? 'ok' : level,
    label: failing.length ? `${failing.length} point${failing.length > 1 ? 's' : ''} à corriger` : 'Conforme',
    detail: failing[0]?.label,
  }
}

export const levelText: Record<Level, string> = {
  ok: 'OK',
  warn: 'Attention',
  crit: 'Critique',
  unknown: 'Inconnu',
}
