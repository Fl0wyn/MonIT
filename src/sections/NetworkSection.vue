<script setup lang="ts">
import type { NetworkAdapter, Section, SpeedTestResult } from '../types'
import { formatBitrate, formatNumber } from '../lib/format'
import SectionCard from '../components/SectionCard.vue'

defineProps<{ network: Section<NetworkAdapter[]>; speedtest: Section<SpeedTestResult> }>()
</script>

<template>
  <SectionCard title="Réseau" icon="network" :section="network">
    <template v-for="(adapter, index) in network.data ?? []" :key="adapter.macAddress || index">
      <h3 class="card__subtitle">{{ adapter.name }}</h3>
      <dl class="kv">
        <dt>Carte</dt>
        <dd>
          {{ adapter.description }}
          <span v-if="adapter.speedBps" class="muted"> · {{ formatBitrate(adapter.speedBps) }}</span>
        </dd>
        <dt>Adresse IPv4</dt>
        <dd>
          {{ adapter.ipv4.join(', ') || '—' }}
          <span class="muted"> · {{ adapter.dhcp ? 'DHCP' : 'statique' }}</span>
        </dd>
        <template v-if="adapter.ipv6.length">
          <dt>Adresse IPv6</dt>
          <dd class="mono">{{ adapter.ipv6.join(', ') }}</dd>
        </template>
        <dt>Passerelle</dt>
        <dd>{{ adapter.gateways.join(', ') || '—' }}</dd>
        <dt>Serveurs DNS</dt>
        <dd>{{ adapter.dnsServers.join(', ') || '—' }}</dd>
        <dt>Adresse MAC</dt>
        <dd class="mono">{{ adapter.macAddress || '—' }}</dd>
      </dl>
    </template>

    <h3 class="card__subtitle">Test de débit</h3>
    <dl v-if="speedtest.status === 'ok' && speedtest.data" class="kv">
      <dt>Descendant</dt>
      <dd><strong>{{ formatBitrate(speedtest.data.downloadBps) }}</strong></dd>
      <dt>Montant</dt>
      <dd><strong>{{ formatBitrate(speedtest.data.uploadBps) }}</strong></dd>
      <dt>Latence</dt>
      <dd>{{ formatNumber(speedtest.data.pingMs) }} ms <span class="muted">(gigue {{ formatNumber(speedtest.data.jitterMs) }} ms)</span></dd>
      <dt>Fournisseur</dt>
      <dd>{{ speedtest.data.isp }}</dd>
      <dt>Adresse IP publique</dt>
      <dd>{{ speedtest.data.externalIp }}</dd>
      <dt>Serveur de test</dt>
      <dd>{{ speedtest.data.server }}</dd>
    </dl>
    <p v-else-if="speedtest.status === 'error'" class="text-crit">Erreur : {{ speedtest.message }}</p>
    <p v-else class="muted">{{ speedtest.message || 'Non réalisé.' }}</p>
  </SectionCard>
</template>
