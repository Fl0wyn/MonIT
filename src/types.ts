// Contrat de données entre MonIT.ps1 (producteur) et le rapport (consommateur). Schéma v2.

export type SectionStatus = 'ok' | 'unavailable' | 'error'

export interface Section<T> {
  status: SectionStatus
  message: string | null
  data: T | null
  durationMs: number
}

export interface UpdateInfo {
  current: string
  latest: string
  available: boolean
  url: string
}

export interface SystemInfo {
  hostname: string
  domain: string | null
  workgroup: string | null
  os: string
  osRelease: string | null
  osBuild: string
  architecture: string
  installDate: string | null
  lastBoot: string | null
  uptimeSeconds: number
  manufacturer: string
  model: string
  isVirtual: boolean
  serialNumber: string
  biosVersion: string
  cpu: string
  cpuSockets: number
  cpuCores: number
  cpuThreads: number
  memoryBytes: number
  memoryFreeBytes: number
  timeZone: string
}

export interface Volume {
  name: string
  label: string
  fileSystem: string
  sizeBytes: number
  freeBytes: number
  usedBytes: number
}

export interface PhysicalDisk {
  id: string
  name: string
  mediaType: string
  busType: string
  health: string
  operational: string
  sizeBytes: number
  serial: string
}

export interface OmPhysicalDisk {
  controller: string
  id: string
  name: string
  status: string
  state: string
  failurePredicted: string
  media: string
  busProtocol: string
  capacityBytes: number | null
  model: string
  serial: string
}

export interface OmVirtualDisk {
  id: string
  name: string
  status: string
  state: string
  layout: string
  media: string
  capacityBytes: number | null
}

export interface OmChassis {
  component: string
  severity: string
}

export interface OpenManage {
  physicalDisks: OmPhysicalDisk[]
  virtualDisks: OmVirtualDisk[]
  chassis: OmChassis[]
}

export interface WsbSummary {
  lastSuccess: string | null
  lastBackup: string | null
  nextBackup: string | null
  lastResultCode: number
  detail: string
  versions: number
  target: string
}

export interface VeeamJob {
  time: string | null
  result: 'success' | 'warning' | 'error'
  message: string
}

export interface DefenderStatus {
  antivirusEnabled: boolean
  realTime: boolean
  tamperProtected: boolean
  signatureUpdated: string | null
  signatureAgeDays: number
  lastQuickScan: string | null
}

export interface SecurityInfo {
  lastHotfix: { id: string; description: string; installedOn: string | null } | null
  hotfixCount: number
  pendingReboot: string[]
  defender: DefenderStatus | null
  firewall: { name: string; enabled: boolean }[]
  smb1Enabled: boolean | null
  rdpEnabled: boolean
  rdpNla: boolean
  uacEnabled: boolean
}

export interface NetworkAdapter {
  name: string
  description: string
  macAddress: string
  dhcp: boolean
  ipv4: string[]
  ipv6: string[]
  gateways: string[]
  dnsServers: string[]
  speedBps: number | null
}

export interface SpeedTestResult {
  time: string
  pingMs: number
  jitterMs: number
  downloadBps: number
  uploadBps: number
  isp: string
  externalIp: string
  server: string
  resultUrl: string
}

export interface ReliabilityIncident {
  time: string | null
  source: string
  product: string
  eventId: number
  severity: 'error' | 'warning'
  message: string
}

export interface Reliability {
  days: number
  stabilityIndex: number | null
  installs: number
  incidentCount: number
  incidents: ReliabilityIncident[]
}

export interface MonItReport {
  schema: number
  app: { name: string; version: string; repository: string }
  generatedAt: string
  computer: string
  elevated: boolean
  warnings: string[]
  update: UpdateInfo | null
  sections: {
    system: Section<SystemInfo>
    disks: Section<Volume[]>
    physicalDisks: Section<PhysicalDisk[]>
    openManage: Section<OpenManage>
    wsb: Section<WsbSummary>
    veeam: Section<VeeamJob[]>
    security: Section<SecurityInfo>
    network: Section<NetworkAdapter[]>
    speedtest: Section<SpeedTestResult>
    reliability: Section<Reliability>
  }
}

/** Niveau de santé affiché (couleur + icône + texte, jamais la couleur seule). */
export type Level = 'ok' | 'warn' | 'crit' | 'unknown'

export interface Health {
  level: Level
  label: string
  detail?: string
}
