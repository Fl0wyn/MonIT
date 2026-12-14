<script setup lang="ts">
import { computed } from 'vue'
import type { Reliability, Section } from '../types'
import { formatDateTime, formatNumber, plural } from '../lib/format'
import SectionCard from '../components/SectionCard.vue'
import Icon from '../components/Icon'

const props = defineProps<{ section: Section<Reliability> }>()

const aside = computed(() => {
  const index = props.section.data?.stabilityIndex
  return index == null ? undefined : `Indice de stabilité ${formatNumber(index)} / 10`
})
</script>

<template>
  <SectionCard title="Historique de fiabilité" icon="history" :section="section" :aside="aside" flush wide>
    <template v-if="section.data">
      <p class="card__empty">
        {{ section.data.days }} derniers jours :
        {{ plural(section.data.incidentCount, 'incident') }} ·
        {{ plural(section.data.installs, 'installation réussie', 'installations réussies') }} (non détaillées).
        <template v-if="section.data.incidentCount > section.data.incidents.length">
          Seuls les {{ section.data.incidents.length }} plus récents sont listés.
        </template>
      </p>
      <ol v-if="section.data.incidents.length" class="timeline">
        <li v-for="(incident, index) in section.data.incidents" :key="index" class="timeline__item">
          <Icon :name="incident.severity === 'error' ? 'x-circle' : 'alert'" :class="`text-${incident.severity === 'error' ? 'crit' : 'warn'}`" />
          <div class="timeline__meta">
            {{ formatDateTime(incident.time) }} · {{ incident.source }} ({{ incident.eventId }})
          </div>
          <div class="timeline__title">{{ incident.product || incident.source }}</div>
          <div class="timeline__message">{{ incident.message }}</div>
        </li>
      </ol>
    </template>
  </SectionCard>
</template>
