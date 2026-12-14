<script setup lang="ts">
import { computed } from 'vue'
import type { MonItReport } from './types'
import { backupHealth, hardwareHealth, securityHealth, storageHealth } from './lib/health'
import AppHeader from './components/AppHeader.vue'
import Icon from './components/Icon'
import SummaryTile from './components/SummaryTile.vue'
import SystemSection from './sections/SystemSection.vue'
import VolumesSection from './sections/VolumesSection.vue'
import HardwareSection from './sections/HardwareSection.vue'
import BackupSection from './sections/BackupSection.vue'
import SecuritySection from './sections/SecuritySection.vue'
import NetworkSection from './sections/NetworkSection.vue'
import ReliabilitySection from './sections/ReliabilitySection.vue'

const props = defineProps<{ report: MonItReport }>()

const sections = computed(() => props.report.sections)
const tiles = computed(() => [
  { title: 'Stockage', health: storageHealth(props.report) },
  { title: 'Matériel', health: hardwareHealth(props.report) },
  { title: 'Sauvegardes', health: backupHealth(props.report) },
  { title: 'Sécurité', health: securityHealth(props.report) },
])
const hostTitle = computed(() => {
  const system = props.report.sections.system.data
  return system?.domain ? `${props.report.computer}.${system.domain}` : props.report.computer
})
const collectSeconds = computed(() =>
  Math.max(...Object.values(props.report.sections).map((s) => s.durationMs)) / 1000,
)
</script>

<template>
  <AppHeader
    :app-name="report.app.name"
    :version="report.app.version"
    :title="hostTitle"
    :generated-at="report.generatedAt"
    color="#206bc4"
  />

  <main class="container page">
    <div v-if="report.update?.available" class="banner banner--info no-print">
      <Icon name="download" />
      <div>
        <p>
          <strong>MonIT v{{ report.update.latest }} est disponible</strong> (version installée : v{{ report.update.current }}).
        </p>
        <p class="muted">
          Pour mettre à jour, exécutez <code>MonIT.ps1 -Update</code> : la version publiée est téléchargée puis vérifiée (SHA-256) avant installation.
        </p>
      </div>
    </div>

    <div v-for="(warning, index) in report.warnings" :key="index" class="banner banner--warn" role="note">
      <Icon name="alert" />
      <p>{{ warning }}</p>
    </div>

    <section class="tiles" aria-label="Synthèse">
      <SummaryTile v-for="tile in tiles" :key="tile.title" :title="tile.title" :health="tile.health" />
    </section>

    <div class="grid">
      <VolumesSection :section="sections.disks" />
      <SystemSection :section="sections.system" />
      <SecuritySection :report="report" />
      <BackupSection :wsb="sections.wsb" :veeam="sections.veeam" :generated-at="report.generatedAt" />
      <HardwareSection :physical="sections.physicalDisks" :open-manage="sections.openManage" />
      <NetworkSection :network="sections.network" :speedtest="sections.speedtest" />
      <ReliabilitySection :section="sections.reliability" />
    </div>

    <footer class="app-footer">
      Rapport généré par {{ report.app.name }} v{{ report.app.version }}
      en {{ collectSeconds.toLocaleString('fr-FR', { maximumFractionDigits: 1 }) }} s
      <template v-if="!report.elevated"> · exécuté sans droits administrateur</template>
      · <a :href="report.app.repository" rel="noopener noreferrer" target="_blank">{{ report.app.repository.replace('https://', '') }}</a>
    </footer>
  </main>
</template>
