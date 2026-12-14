<script setup lang="ts">
import { computed } from 'vue'
import type { Section, SystemInfo } from '../types'
import { formatBytes, formatDate, formatDateTime, formatDuration } from '../lib/format'
import SectionCard from '../components/SectionCard.vue'
import UsageMeter from '../components/UsageMeter.vue'

const props = defineProps<{ section: Section<SystemInfo> }>()
const s = computed(() => props.section.data)
</script>

<template>
  <SectionCard title="Système" icon="server" :section="section">
    <dl v-if="s" class="kv">
      <dt>Nom</dt>
      <dd>
        <strong>{{ s.hostname }}</strong>
        <span v-if="s.domain" class="muted"> · domaine {{ s.domain }}</span>
        <span v-else-if="s.workgroup" class="muted"> · groupe de travail {{ s.workgroup }}</span>
      </dd>
      <dt>Système</dt>
      <dd>
        {{ s.os }}<template v-if="s.osRelease"> ({{ s.osRelease }})</template>
        <span class="muted"> · build {{ s.osBuild }} · {{ s.architecture }}</span>
      </dd>
      <dt>Matériel</dt>
      <dd>
        {{ s.manufacturer }} {{ s.model }}
        <span v-if="s.isVirtual" class="muted"> · machine virtuelle</span>
      </dd>
      <dt>Numéro de série</dt>
      <dd class="mono">{{ s.serialNumber || '—' }}</dd>
      <dt>BIOS</dt>
      <dd>{{ s.biosVersion || '—' }}</dd>
      <dt>Processeur</dt>
      <dd>
        {{ s.cpu }}
        <span class="muted">
          · {{ s.cpuSockets > 1 ? `${s.cpuSockets} sockets, ` : '' }}{{ s.cpuCores }} cœurs, {{ s.cpuThreads }} threads
        </span>
      </dd>
      <dt>Mémoire</dt>
      <dd>
        <UsageMeter
          :name="formatBytes(s.memoryBytes)"
          detail="installés"
          :used-bytes="s.memoryBytes - s.memoryFreeBytes"
          :free-bytes="s.memoryFreeBytes"
        />
      </dd>
      <dt>Dernier démarrage</dt>
      <dd>
        {{ formatDateTime(s.lastBoot) }}
        <span class="muted"> · en service depuis {{ formatDuration(s.uptimeSeconds) }}</span>
      </dd>
      <dt>Installé le</dt>
      <dd>{{ formatDate(s.installDate) }}</dd>
      <dt>Fuseau horaire</dt>
      <dd>{{ s.timeZone }}</dd>
    </dl>
  </SectionCard>
</template>
