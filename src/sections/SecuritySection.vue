<script setup lang="ts">
import { computed } from 'vue'
import type { MonItReport } from '../types'
import { securityChecks } from '../lib/health'
import SectionCard from '../components/SectionCard.vue'
import StatusPill from '../components/StatusPill.vue'

const props = defineProps<{ report: MonItReport }>()
const checks = computed(() => securityChecks(props.report))
</script>

<template>
  <SectionCard title="Sécurité" icon="shield" :section="report.sections.security" flush>
    <div class="table-wrap">
      <table class="table">
        <thead>
          <tr>
            <th scope="col">Contrôle</th>
            <th scope="col">État</th>
            <th scope="col">Détail</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="check in checks" :key="check.label">
            <th scope="row">{{ check.label }}</th>
            <td><StatusPill :level="check.level" /></td>
            <td>{{ check.value }}</td>
          </tr>
        </tbody>
      </table>
    </div>
  </SectionCard>
</template>
