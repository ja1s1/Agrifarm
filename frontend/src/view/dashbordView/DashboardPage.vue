<script setup lang="ts">
import { useAuth } from '../../auth/useAuth'

const {
  utilisateur, deconnecter, occupe,
} = useAuth()

// Données simulées pour le dashboard (à remplacer par des appels API réels)
const stats = [
  { label: 'Parcelles actives', value: '12', subtitle: '+2 ce mois', icon: '🌾', variant: 'primary' },
  { label: 'Tâches en cours', value: '7', subtitle: '3 urgentes', icon: '📋', variant: 'secondary' },
  { label: 'Récoltes prévues', value: '4,2 t', subtitle: 'Octobre 2026', icon: '📦', variant: 'warning' },
  { label: 'Économies réalisées', value: '1 850 €', subtitle: 'vs mois dernier', icon: '💶', variant: 'info' },
]

const exploitations = [
  {
    nom: 'Exploitation du Val Vert',
    localisation: 'Bretagne, France',
    superficie: '45,2 ha',
    culture: 'Blé tendre',
    statut: 'active',
  },
  {
    nom: 'Domaine des Coteaux',
    localisation: 'Loire, France',
    superficie: '28,7 ha',
    culture: 'Vigne',
    statut: 'active',
  },
  {
    nom: 'Ferme du Plateau',
    localisation: 'Auvergne, France',
    superficie: '62,1 ha',
    culture: 'Maïs',
    statut: 'pending',
  },
]

const tachesRecentes = [
  { titre: 'Irrigation parcellaire A', date: 'Aujourd’hui, 14:30', statut: 'active' },
  { titre: 'Traitement phytosanitaire', date: 'Hier, 09:15', statut: 'completed' },
  { titre: 'Récolte blé - Parcelle 3', date: '15 oct. 2026', statut: 'active' },
  { titre: 'Entretien matériel', date: '12 oct. 2026', statut: 'pending' },
]

const navItems = [
  { label: 'Tableau de bord', icon: 'grid', active: true },
  { label: 'Mes parcelles', icon: 'field' },
  { label: 'Tâches', icon: 'check' },
  { label: 'Récoltes', icon: 'box' },
  { label: 'Rapports', icon: 'chart' },
]
</script>

<template>
  <div class="dashboard-layout">
    <!-- Header -->
    <header class="dashboard-header">
      <div class="dashboard-brand">
        <div class="brand-mark" aria-hidden="true"><span></span><span></span><span></span></div>
        <span class="brand-name">AgriFarm</span>
      </div>
      <div class="dashboard-user">
        <button class="header-action" type="button" aria-label="Voir les notifications">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9M10 21h4" /></svg><i></i>
        </button>
        <div class="user-info">
          <div class="user-name">{{ utilisateur?.nom }}</div>
          <div class="user-email">{{ utilisateur?.email }}</div>
        </div>
        <div class="user-avatar">
          {{ utilisateur?.email ? utilisateur?.email.charAt(0).toUpperCase() : 'A' }}
        </div>
      </div>
    </header>

    <!-- Sidebar -->
    <aside class="dashboard-sidebar">
      <nav class="dashboard-nav">
        <div class="dashboard-nav-group">
          <div class="dashboard-nav-group-title">Navigation</div>
          <button v-for="item in navItems" :key="item.label" class="dashboard-nav-item" :class="{ active: item.active }" type="button">
            <svg class="nav-icon" viewBox="0 0 24 24" aria-hidden="true">
              <path v-if="item.icon === 'grid'" d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z" />
              <path v-else-if="item.icon === 'field'" d="M4 20c4-1 7-4 8-10 3 1 6 4 8 10M4 20h16M12 10V4M12 4c2 0 4 1 5 3-2 1-4 1-5-3Z" />
              <path v-else-if="item.icon === 'check'" d="m5 12 4 4L19 6M5 5h9M5 19h9" />
              <path v-else-if="item.icon === 'box'" d="m3 7 9 5 9-5M3 7l9-4 9 4v10l-9 4-9-4V7Zm9 5v9" />
              <path v-else d="M4 19V5M8 17v-5M12 17V8M16 17v-9M20 17v-3" />
            </svg>{{ item.label }}
          </button>
        </div>
        <div class="dashboard-nav-group">
          <div class="dashboard-nav-group-title">Compte</div>
          <button class="dashboard-nav-item" type="button">
            <span class="nav-icon">◉</span> Profil
          </button>
          <button class="dashboard-nav-item" type="button">
            <span class="nav-icon">◌</span> Paramètres
          </button>
          <button class="dashboard-nav-item" type="button" @click="deconnecter">
            <span class="nav-icon">↪</span> Déconnexion
          </button>
        </div>
      </nav>
    </aside>

    <!-- Main content -->
    <main class="dashboard-main">
      <header class="section-header">
        <div>
          <p class="section-kicker">Vue d’ensemble · Octobre 2026</p>
          <h1 class="section-title">Bonjour{{ utilisateur?.nom ? `, ${utilisateur.nom.split(' ')[0]}` : '' }}.</h1>
          <p class="section-subtitle">Voici ce qui se passe sur votre exploitation aujourd’hui.</p>
        </div>
        <button class="btn-primary-sm" type="button"><span>+</span> Nouvelle tâche</button>
      </header>

      <!-- Stats -->
      <div class="stats-grid">
        <div v-for="(stat, index) in stats" :key="index" class="stat-card" :class="stat.variant">
          <div class="stat-header">
            <span class="stat-label">{{ stat.label }}</span>
            <span class="stat-icon">{{ stat.icon }}</span>
          </div>
          <div class="stat-value">{{ stat.value }}</div>
          <div class="stat-subtitle">{{ stat.subtitle }}</div>
        </div>
      </div>

      <section class="farm-section">
        <div class="section-inline-heading"><div><h2>Mes exploitations</h2><p>Vos parcelles et cultures en un coup d’œil</p></div><button class="text-button" type="button">Voir tout <span>→</span></button></div>
      <div class="card-grid">
        <!-- Mes exploitations -->
        <div class="farm-card">
          <div class="farm-card-image farm-card-image--one"><span>45,2 <small>ha</small></span></div>
          <div class="farm-card-content">
            <div class="farm-card-meta">
              <span>📍 {{ exploitations[0]?.localisation }}</span>
              <span>📐 {{ exploitations[0]?.superficie }}</span>
            </div>
            <h3 class="farm-card-title">{{ exploitations[0]?.nom }}</h3>
            <p class="auth-field-help">{{ exploitations[0]?.culture }}</p>
            <div class="farm-card-actions">
              <span class="status-badge active">Active</span>
              <button class="btn-primary-sm" type="button">Voir</button>
            </div>
          </div>
        </div>

        <div class="farm-card">
          <div class="farm-card-image farm-card-image--two"><span>28,7 <small>ha</small></span></div>
          <div class="farm-card-content">
            <div class="farm-card-meta">
              <span>📍 {{ exploitations[1]?.localisation }}</span>
              <span>📐 {{ exploitations[1]?.superficie }}</span>
            </div>
            <h3 class="farm-card-title">{{ exploitations[1]?.nom }}</h3>
            <p class="auth-field-help">{{ exploitations[1]?.culture }}</p>
            <div class="farm-card-actions">
              <span class="status-badge active">Active</span>
              <button class="btn-primary-sm" type="button">Voir</button>
            </div>
          </div>
        </div>

        <div class="farm-card">
          <div class="farm-card-image farm-card-image--three"><span>62,1 <small>ha</small></span></div>
          <div class="farm-card-content">
            <div class="farm-card-meta">
              <span>📍 {{ exploitations[2]?.localisation }}</span>
              <span>📐 {{ exploitations[2]?.superficie }}</span>
            </div>
            <h3 class="farm-card-title">{{ exploitations[2]?.nom }}</h3>
            <p class="auth-field-help">{{ exploitations[2]?.culture }}</p>
            <div class="farm-card-actions">
              <span class="status-badge pending">En attente</span>
              <button class="btn-outline-sm" type="button">Configurer</button>
            </div>
          </div>
        </div>
      </div>
      </section>

      <!-- Tâches récentes -->
      <header class="section-header" style="margin-top: var(--af-space-8);">
        <div>
          <h2 class="section-title">Tâches récentes</h2>
          <p class="section-subtitle">Suivez l’activité de votre exploitation</p>
        </div>
      </header>

      <div class="table-container">
        <table class="data-table">
          <thead>
            <tr>
              <th>Tâche</th>
              <th>Date</th>
              <th>Statut</th>
              <th>Action</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(tache, index) in tachesRecentes" :key="index">
              <td>{{ tache.titre }}</td>
              <td>{{ tache.date }}</td>
              <td>
                <span class="status-badge" :class="tache.statut">{{ tache.statut }}</span>
              </td>
              <td>
                <button class="btn-outline-sm" type="button">Détails</button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </main>
  </div>
</template>

<style scoped>
/* DashboardPage utilise les classes partagées dans dashboard-shared.css */
</style>
