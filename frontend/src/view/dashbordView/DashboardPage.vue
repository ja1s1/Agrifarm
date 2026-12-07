<script setup lang="ts">
import { ref } from 'vue'
import { useAuth } from '../../auth/useAuth'

const { utilisateur, deconnecter } = useAuth()
const activeSection = ref('Tableau de bord')
const activePeriod = ref('Annuel')
const activeForecast = ref('Prévision')
const openPanel = ref<'profile' | 'task' | 'search' | 'date' | 'notifications' | 'settings' | null>(null)
const newTaskTitle = ref('')
const toast = ref('')

function selectSection(section: string) {
  activeSection.value = section
  toast.value = section === 'Tableau de bord' ? '' : `${section} est prêt à être connecté aux données métier.`
}

function showPanel(panel: NonNullable<typeof openPanel.value>) {
  openPanel.value = panel
}

function closePanel() {
  openPanel.value = null
}

function createTask() {
  if (!newTaskTitle.value.trim()) return
  toast.value = `Tâche « ${newTaskTitle.value.trim()} » ajoutée à votre liste.`
  newTaskTitle.value = ''
  closePanel()
}

async function logout() {
  await deconnecter()
}
const activities = [
  { icon: '💧', title: 'Irrigation — parcelle A', date: 'Aujourd’hui · 14:30', status: 'Planifiée', amount: '2,4 ha' },
  { icon: '🌿', title: 'Traitement phytosanitaire', date: 'Hier · 09:15', status: 'Terminée', amount: '8,1 ha' },
  { icon: '🌾', title: 'Récolte de blé — parcelle 3', date: '15 oct. · 08:00', status: 'Planifiée', amount: '4,2 t' },
]
const months = [{ label: 'Avr.', value: 42 }, { label: 'Mai', value: 58 }, { label: 'Juin', value: 48 }, { label: 'Juil.', value: 79, current: true }, { label: 'Août', value: 64 }, { label: 'Sept.', value: 71 }]
</script>

<template>
  <div class="farm-dashboard">
    <aside class="farm-rail" aria-label="Navigation principale">
      <div class="rail-logo">A</div>
      <nav class="rail-nav">
        <button class="rail-button" :class="{ active: activeSection === 'Tableau de bord' }" type="button" aria-label="Tableau de bord" @click="selectSection('Tableau de bord')"><svg viewBox="0 0 24 24"><path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z" /></svg></button>
        <button class="rail-button" :class="{ active: activeSection === 'Parcelles' }" type="button" aria-label="Mes parcelles" @click="selectSection('Parcelles')"><svg viewBox="0 0 24 24"><path d="M4 20c4-1 7-4 8-10 3 1 6 4 8 10M4 20h16M12 10V4M12 4c2 0 4 1 5 3-2 1-4 1-5-3Z" /></svg></button>
        <button class="rail-button" :class="{ active: activeSection === 'Tâches' }" type="button" aria-label="Tâches" @click="selectSection('Tâches')"><svg viewBox="0 0 24 24"><path d="m5 12 4 4L19 6M5 5h9M5 19h9" /></svg></button>
        <button class="rail-button" :class="{ active: activeSection === 'Rapports' }" type="button" aria-label="Rapports" @click="selectSection('Rapports')"><svg viewBox="0 0 24 24"><path d="M4 19V5M8 17v-5M12 17V8M16 17v-9M20 17v-3" /></svg></button>
      </nav>
      <div class="rail-bottom"><button class="rail-button" type="button" aria-label="Paramètres" @click="showPanel('settings')">⚙</button><button class="rail-button" type="button" aria-label="Se déconnecter" @click="logout">↪</button></div>
    </aside>
    <main class="farm-workspace">
      <header class="farm-topbar">
        <div class="farm-brand"><span class="brand-leaf">◒</span><strong>AgriFarm</strong></div>
        <nav class="top-nav"><button v-for="section in ['Tableau de bord', 'Parcelles', 'Documents', 'Historique', 'Contacts']" :key="section" :class="{ selected: activeSection === section }" @click="selectSection(section)">{{ section }}</button></nav>
        <div class="top-actions"><button class="circle-action" aria-label="Rechercher" @click="showPanel('search')">⌕</button><button class="circle-action" aria-label="Notifications" @click="showPanel('notifications')">♧</button><button class="profile-avatar" type="button" aria-label="Voir mon profil" @click="showPanel('profile')">{{ utilisateur?.email?.charAt(0).toUpperCase() || 'A' }}</button></div>
      </header>
      <section class="dashboard-heading">
        <div><h1>Bonjour<span v-if="utilisateur?.nom">, {{ utilisateur.nom.split(' ')[0] }}</span>.</h1><p>Voici l’état de votre exploitation aujourd’hui.</p></div>
        <div class="heading-actions"><button class="date-picker" type="button" @click="showPanel('date')">▣ &nbsp; 1 – 31 octobre 2026⌄</button><button class="add-task" type="button" @click="showPanel('task')">＋ Nouvelle tâche</button></div>
      </section>
      <section class="agri-grid" @click="toast = 'Action sélectionnée.'">
        <article class="dashboard-card balance-card"><div class="card-head"><div><span>Surface cultivée</span><small>En production</small></div><button>↗</button></div><div class="field-visual"><div class="field-chip">🌾 &nbsp; Saison 2026</div><div><p>Exploitation</p><strong>136,0 <small>ha</small></strong></div><div class="field-meta"><span>12 parcelles</span><span>4 cultures</span></div></div><div class="card-foot"><span>+ 8,2 ha <em>ce mois</em></span><button type="button">Voir les parcelles →</button></div></article>
        <article class="dashboard-card chart-card"><div class="card-head"><div><span>Rendement prévisionnel</span><small>Campagne 2026</small></div><div class="chart-toggle"><button>Mensuel</button><button class="active">Annuel</button></div></div><div class="bar-chart"><div v-for="month in months" :key="month.label" class="bar-col" :class="{ current: month.current }"><span v-if="month.current" class="chart-label">+17,8%</span><i :style="{ height: `${month.value}%` }"></i><small>{{ month.label }}</small></div></div></article>
        <aside class="dashboard-card prediction-card"><div class="card-head"><div><span>Production estimée</span><small>Total de la campagne</small></div><button>↗</button></div><div class="prediction-value">32,6 <small>t</small></div><svg viewBox="0 0 320 100" class="mini-chart" aria-hidden="true"><path d="M0 77 C24 60 35 76 58 54 S92 77 116 42 S150 62 176 32 S210 54 235 25 S275 43 320 14 L320 100H0Z"/><path d="M0 77 C24 60 35 76 58 54 S92 77 116 42 S150 62 176 32 S210 54 235 25 S275 43 320 14"/></svg><div class="prediction-actions"><button class="active">Prévision</button><button>Récoltes</button></div></aside>
        <article class="dashboard-card activity-card"><div class="card-head"><div><span>Activités récentes</span><small>Dernières opérations de l’exploitation</small></div><button>↗</button></div><div class="activity-table"><div class="activity-table-head"><span>Opération</span><span>Date</span><span>Statut</span><span>Volume</span></div><div v-for="activity in activities" :key="activity.title" class="activity-row"><div class="activity-name"><i>{{ activity.icon }}</i><strong>{{ activity.title }}</strong></div><span>{{ activity.date }}</span><span class="activity-status" :class="{ done: activity.status === 'Terminée' }"><b></b>{{ activity.status }}</span><strong>{{ activity.amount }}</strong></div></div></article>
        <aside class="side-stack"><article class="dashboard-card compact-card"><div class="card-head"><div><span>Tâches à traiter</span><small>Cette semaine</small></div><button>↗</button></div><strong class="compact-number">7</strong><span class="trend-tag">+3 urgentes</span><div class="compact-rule"></div><p>Prochaine : irrigation de la parcelle A à 14:30.</p></article><article class="dashboard-card team-card"><div class="card-head"><div><span>Équipe terrain</span><small>Intervenants actifs</small></div><button>↗</button></div><div class="avatar-group"><span>ML</span><span>JD</span><span>CP</span><b>+2</b></div><p>5 personnes mobilisées aujourd’hui</p></article></aside>
      </section>
      <p v-if="toast" class="dashboard-toast" role="status">{{ toast }}</p>
      <div v-if="openPanel" class="dashboard-modal-backdrop" @click.self="closePanel">
        <section class="dashboard-modal" role="dialog" aria-modal="true" :aria-label="openPanel === 'profile' ? 'Mon profil' : 'Action du tableau de bord'">
          <button class="modal-close" type="button" aria-label="Fermer" @click="closePanel">×</button>
          <template v-if="openPanel === 'profile'">
            <p class="modal-eyebrow">Mon compte</p><h2>{{ utilisateur?.nom }}</h2>
            <dl class="profile-details"><div><dt>Adresse e-mail</dt><dd>{{ utilisateur?.email }}</dd></div><div><dt>Téléphone</dt><dd>{{ utilisateur?.telephone || 'Non renseigné' }}</dd></div><div><dt>Statut</dt><dd>Compte actif</dd></div></dl>
            <button class="modal-primary" type="button" @click="showPanel('settings')">Gérer les paramètres</button>
          </template>
          <template v-else-if="openPanel === 'task'">
            <p class="modal-eyebrow">Planification</p><h2>Nouvelle tâche</h2><label class="task-label" for="task-title">Nom de la tâche</label>
            <input id="task-title" v-model="newTaskTitle" class="task-input" placeholder="Ex. Contrôler l’irrigation" @keyup.enter="createTask">
            <div class="modal-actions"><button class="modal-secondary" type="button" @click="closePanel">Annuler</button><button class="modal-primary" type="button" :disabled="!newTaskTitle.trim()" @click="createTask">Ajouter la tâche</button></div>
          </template>
          <template v-else>
            <p class="modal-eyebrow">AgriFarm</p><h2>{{ openPanel === 'search' ? 'Recherche' : openPanel === 'notifications' ? 'Notifications' : openPanel === 'date' ? 'Période d’analyse' : 'Paramètres' }}</h2>
            <p class="modal-text">{{ openPanel === 'notifications' ? 'Aucune nouvelle notification. Votre exploitation est à jour.' : openPanel === 'date' ? 'La période affichée est du 1er au 31 octobre 2026.' : openPanel === 'search' ? 'La recherche globale sera disponible avec vos données de parcelles.' : 'Les préférences de votre espace seront disponibles ici.' }}</p><button class="modal-primary" type="button" @click="closePanel">Compris</button>
          </template>
        </section>
      </div>
    </main>
  </div>
</template>
