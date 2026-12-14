<script setup lang="ts">
import { computed } from 'vue'
import type { Level, Section, VeeamJob, WsbSummary } from '../types'
import { formatDateTime, formatRelative } from '../lib/format'
import SectionCard from '../components/SectionCard.vue'
import StatusPill from '../components/StatusPill.vue'

const props = defineProps<{ wsb: Section<WsbSummary>; veeam: Section<VeeamJob[]>; generatedAt: string }>()

const reference = computed(() => new Date(props.generatedAt))
const nothing = computed(() => props.wsb.status !== 'ok' && props.veeam.status !== 'ok')

const veeamLevel: Record<VeeamJob['result'], Level> = { success: 'ok', warning: 'warn', error: 'crit' }
const veeamText: Record<VeeamJob['result'], string> = { success: 'Réussie', warning: 'Avertissement', error: 'Échec' }
</script>

<template>
  <SectionCard title="Sauvegardes" icon="archive">
    <p v-if="nothing" class="muted">
      Aucune solution de sauvegarde détectée (Sauvegarde Windows Server, Veeam Agent).
    </p>

    <template v-if="wsb.status !== 'unavailable'">
      <h3 class="card__subtitle">Sauvegarde Windows Server</h3>
      <p v-if="wsb.status === 'error'" class="text-crit">Erreur : {{ wsb.message }}</p>
      <dl v-else-if="wsb.data" class="kv">
        <dt>Dernier résultat</dt>
        <dd>
          <StatusPill
            :level="wsb.data.lastResultCode === 0 ? 'ok' : 'crit'"
            :label="wsb.data.lastResultCode === 0 ? 'Réussie' : `Échec (0x${(wsb.data.lastResultCode >>> 0).toString(16)})`"
          />
        </dd>
        <dt>Dernière réussite</dt>
        <dd>
          {{ formatDateTime(wsb.data.lastSuccess) }}
          <span class="muted">{{ formatRelative(wsb.data.lastSuccess, reference) }}</span>
        </dd>
        <dt>Prochaine</dt>
        <dd>{{ formatDateTime(wsb.data.nextBackup) }}</dd>
        <dt>Versions disponibles</dt>
        <dd>{{ wsb.data.versions }}</dd>
        <template v-if="wsb.data.target">
          <dt>Cible</dt>
          <dd>{{ wsb.data.target }}</dd>
        </template>
        <template v-if="wsb.data.detail">
          <dt>Détail</dt>
          <dd>{{ wsb.data.detail }}</dd>
        </template>
      </dl>
    </template>

    <template v-if="veeam.status !== 'unavailable'">
      <h3 class="card__subtitle">Veeam Agent</h3>
      <p v-if="veeam.status === 'error'" class="text-crit">Erreur : {{ veeam.message }}</p>
      <ul v-else class="job-list">
        <li v-for="(job, index) in veeam.data ?? []" :key="index" class="job">
          <StatusPill :level="veeamLevel[job.result]" :label="veeamText[job.result]" />
          <div>
            <div>
              {{ formatDateTime(job.time) }}
              <span class="muted">{{ formatRelative(job.time, reference) }}</span>
            </div>
            <div class="muted">{{ job.message }}</div>
          </div>
        </li>
      </ul>
    </template>
  </SectionCard>
</template>
