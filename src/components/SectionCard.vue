<script setup lang="ts">
import { useId } from 'vue'
import type { Section } from '../types'
import Icon, { type IconName } from './Icon'

defineProps<{
  title: string
  icon: IconName
  /** Section collectée : gère seule les cas « non disponible » et « erreur ». */
  section?: Section<unknown>
  aside?: string
  flush?: boolean
  wide?: boolean
}>()

const titleId = useId()
</script>

<template>
  <section class="card" :class="{ 'span-all': wide }" :aria-labelledby="titleId">
    <header class="card__header">
      <Icon :name="icon" />
      <h2 :id="titleId" class="card__title">{{ title }}</h2>
      <span v-if="aside" class="card__aside">{{ aside }}</span>
    </header>
    <p v-if="section?.status === 'unavailable'" class="card__empty">
      {{ section.message || 'Données non disponibles sur ce serveur.' }}
    </p>
    <p v-else-if="section?.status === 'error'" class="card__empty text-crit">
      Erreur lors de la collecte : {{ section.message }}
    </p>
    <div v-else class="card__body" :class="{ 'card__body--flush': flush }">
      <slot />
    </div>
  </section>
</template>
