<script setup lang="ts">
import type { Section, Volume } from '../types'
import SectionCard from '../components/SectionCard.vue'
import UsageMeter from '../components/UsageMeter.vue'

defineProps<{ section: Section<Volume[]> }>()
</script>

<template>
  <SectionCard
    title="Volumes"
    icon="drive"
    :section="section"
    :aside="section.data ? `${section.data.length} volume${section.data.length > 1 ? 's' : ''}` : undefined"
    wide
  >
    <p v-if="!section.data?.length" class="muted">Aucun volume local détecté.</p>
    <ul v-else class="volume-grid">
      <li v-for="volume in section.data" :key="volume.name">
        <UsageMeter
          :name="volume.label ? `${volume.name} ${volume.label}` : volume.name"
          :detail="volume.fileSystem"
          :used-bytes="volume.usedBytes"
          :free-bytes="volume.freeBytes"
        />
      </li>
    </ul>
  </SectionCard>
</template>
