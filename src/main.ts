import { createApp } from 'vue'
import App from './App.vue'
import ErrorView from './components/ErrorView.vue'
import { loadReport } from './lib/report'
import type { MonItReport } from './types'
import './styles/main.css'

const SCHEMA = 2

loadReport<MonItReport>(SCHEMA)
  .then((report) => {
    // Le titre sert de nom de fichier proposé lors de l'enregistrement en PDF.
    document.title = `MonIT_${report.computer}_${report.generatedAt.slice(0, 10)}`
    createApp(App, { report }).mount('#app')
  })
  .catch((error: unknown) => {
    createApp(ErrorView, { message: error instanceof Error ? error.message : String(error) }).mount('#app')
  })
