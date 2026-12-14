<script setup lang="ts">
import type { Level, OpenManage, PhysicalDisk, Section } from '../types'
import { formatBytes } from '../lib/format'
import { omLevel } from '../lib/health'
import SectionCard from '../components/SectionCard.vue'
import StatusPill from '../components/StatusPill.vue'

defineProps<{ physical: Section<PhysicalDisk[]>; openManage: Section<OpenManage> }>()

function healthLevel(health: string): Level {
  if (health === 'Healthy') return 'ok'
  if (health === 'Warning') return 'warn'
  return health ? 'crit' : 'unknown'
}

const healthText: Record<string, string> = { Healthy: 'Sain', Warning: 'Avertissement', Unhealthy: 'Défaillant' }
</script>

<template>
  <SectionCard title="Disques physiques" icon="drive" :section="physical" flush>
    <div class="table-wrap">
      <table class="table">
        <thead>
          <tr>
            <th scope="col">Disque</th>
            <th scope="col">Type</th>
            <th scope="col" class="num">Taille</th>
            <th scope="col">Santé</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="disk in physical.data ?? []" :key="disk.id">
            <th scope="row">
              {{ disk.name }}
              <div v-if="disk.serial" class="muted mono">{{ disk.serial }}</div>
            </th>
            <td>{{ [disk.mediaType, disk.busType].filter((v) => v && v !== 'Unspecified').join(' · ') || '—' }}</td>
            <td class="num">{{ formatBytes(disk.sizeBytes) }}</td>
            <td><StatusPill :level="healthLevel(disk.health)" :label="healthText[disk.health] ?? disk.health" /></td>
          </tr>
        </tbody>
      </table>
    </div>
  </SectionCard>

  <SectionCard title="Santé matériel Dell (OpenManage)" icon="cpu" :section="openManage" flush
    :wide="openManage.status === 'ok'">
    <template v-if="openManage.data">
      <div class="card__body">
        <h3 class="card__subtitle">Disques physiques</h3>
      </div>
      <div class="table-wrap">
        <table class="table">
          <thead>
            <tr>
              <th scope="col">ID</th>
              <th scope="col">Statut</th>
              <th scope="col">Défaillance prévue</th>
              <th scope="col">État</th>
              <th scope="col" class="num">Taille</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="disk in openManage.data.physicalDisks" :key="`${disk.controller}-${disk.id}`">
              <th scope="row">
                {{ disk.id }}
                <div class="muted">{{ [disk.media, disk.model].filter(Boolean).join(' · ') }}</div>
              </th>
              <td><StatusPill :level="omLevel(disk.status)" :label="disk.status" /></td>
              <td>
                <StatusPill
                  :level="disk.failurePredicted.toLowerCase() === 'yes' ? 'crit' : 'ok'"
                  :label="disk.failurePredicted.toLowerCase() === 'yes' ? 'Oui' : 'Non'"
                />
              </td>
              <td>{{ disk.state }}</td>
              <td class="num">{{ formatBytes(disk.capacityBytes) }}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <div class="card__body">
        <h3 class="card__subtitle">Grappes RAID</h3>
      </div>
      <p v-if="!openManage.data.virtualDisks.length" class="card__empty">Aucun disque virtuel.</p>
      <div v-else class="table-wrap">
        <table class="table">
          <thead>
            <tr>
              <th scope="col">Nom</th>
              <th scope="col">Type</th>
              <th scope="col">Statut</th>
              <th scope="col">État</th>
              <th scope="col" class="num">Taille</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="vdisk in openManage.data.virtualDisks" :key="vdisk.id">
              <th scope="row">{{ vdisk.name }}</th>
              <td>{{ vdisk.layout }}<span v-if="vdisk.media" class="muted"> · {{ vdisk.media }}</span></td>
              <td><StatusPill :level="omLevel(vdisk.status)" :label="vdisk.status" /></td>
              <td>{{ vdisk.state }}</td>
              <td class="num">{{ formatBytes(vdisk.capacityBytes) }}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <div class="card__body">
        <h3 class="card__subtitle">Châssis</h3>
      </div>
      <div class="table-wrap">
        <table class="table">
          <thead>
            <tr>
              <th scope="col">Composant</th>
              <th scope="col">État</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="item in openManage.data.chassis" :key="item.component">
              <th scope="row">{{ item.component }}</th>
              <td><StatusPill :level="omLevel(item.severity)" :label="item.severity" /></td>
            </tr>
          </tbody>
        </table>
      </div>
    </template>
  </SectionCard>
</template>
