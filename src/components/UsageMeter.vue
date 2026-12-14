<script setup lang="ts">
import { computed, useId } from 'vue'
import { DISK_CRITICAL, DISK_WARNING, usageLevel, usageRatio } from '../lib/health'
import { formatBytes, formatPercent } from '../lib/format'

const props = defineProps<{ name: string; detail?: string; usedBytes: number; freeBytes: number }>()

const labelId = useId()
const ratio = computed(() => usageRatio(props))
const level = computed(() => usageLevel(ratio.value))
</script>

<template>
  <div class="usage">
    <div class="usage__head">
      <span :id="labelId" class="usage__name">
        {{ name }} <span v-if="detail" class="muted">{{ detail }}</span>
      </span>
      <span class="usage__percent" :class="`text-${level}`">{{ formatPercent(ratio) }}</span>
    </div>
    <meter
      class="meter"
      :class="`meter--${level}`"
      :aria-labelledby="labelId"
      min="0"
      max="1"
      :low="DISK_WARNING"
      :high="DISK_CRITICAL"
      optimum="0"
      :value="ratio"
    ></meter>
    <div class="usage__foot">
      {{ formatBytes(freeBytes) }} libres sur {{ formatBytes(usedBytes + freeBytes) }}
    </div>
  </div>
</template>
