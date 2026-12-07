<script setup lang="ts">
import { ref } from 'vue'
import { useAuth } from '../../auth/useAuth'

const {
  email, motDePasse, message, occupe, soumettre, changerMode,
} = useAuth()

const afficherMotDePasse = ref(false)
const champEmailTouche = ref(false)
const champMotDePasseTouche = ref(false)
const erreurEmail = ref(false)
const erreurMotDePasse = ref(false)

function basculerInscription() {
  afficherMotDePasse.value = false
  changerMode()
}

function validerChampEmail() {
  const re = /^[^\s@]+@[^\s@]+\.[^\s@]+$/
  erreurEmail.value = !re.test(email.value) && champEmailTouche.value
}

function validerChampMotDePasse() {
  erreurMotDePasse.value = motDePasse.value.length === 0 && champMotDePasseTouche.value
}
</script>

<template>
  <div class="auth-page">
    <div class="auth-left" aria-hidden="true">
      <button class="auth-back" type="button" @click="basculerInscription" aria-label="Créer un compte">
        <span>Créer un compte</span> →
      </button>

      <video class="auth-forest" autoplay muted loop playsinline preload="metadata" poster="https://images.unsplash.com/photo-1500382017468-9049fed747ef?auto=format&fit=crop&w=1200&q=85" aria-hidden="true">
        <source src="https://videos.pexels.com/video-files/8333973/8333973-uhd_4096_2160_25fps.mp4" type="video/mp4" />
      </video>
      <div class="auth-forest-overlay"></div>

      <div class="auth-content">
        <div class="auth-badge">
          <span class="badge-dot" aria-hidden="true"></span>
          Espace agriculteur
        </div>
        <h1 class="auth-title">Bienvenue chez AgriFarm</h1>
        <p class="auth-subtitle">
          Connectez-vous à votre compte pour suivre vos cultures, gérer vos tâches et piloter votre exploitation.
        </p>
      </div>
    </div>

    <div class="auth-right">
      <div class="auth-card">
        <div class="auth-header">
          <div class="auth-brand">
            <div class="brand-mark">✦</div>
            <span class="brand-name">AgriFarm</span>
          </div>
          <h2 class="auth-heading">Connexion</h2>
          <p class="auth-description">
            Saisissez vos identifiants pour accéder à votre espace d'exploitation.
          </p>
        </div>

        <form class="auth-form" @submit.prevent="soumettre">
          <div class="auth-field-group">
            <label class="auth-field-label" for="email">
              Adresse e-mail <span class="auth-required">*</span>
            </label>
            <div class="auth-input-wrapper">
              <span class="auth-input-icon">✉️</span>
              <input
                id="email"
                v-model="email"
                type="email"
                autocomplete="username"
                maxlength="190"
                placeholder="nom@exemple.com"
                :class="{ 'auth-input--error': erreurEmail, 'auth-input--touched': champEmailTouche }"
                @blur="champEmailTouche = true; validerChampEmail()"
                @input="erreurEmail = false"
                required
              />
            </div>
            <p v-if="erreurEmail" class="auth-field-error">
              Veuillez saisir une adresse e-mail valide.
            </p>
          </div>

          <div class="auth-field-group">
            <div class="auth-field-row">
              <label class="auth-field-label" for="motDePasse">
                Mot de passe <span class="auth-required">*</span>
              </label>
              <a href="#" class="auth-forgot" @click.prevent>Mot de passe oublié ?</a>
            </div>
            <div class="auth-input-wrapper">
              <span class="auth-input-icon">🔒</span>
              <input
                id="motDePasse"
                v-model="motDePasse"
                :type="afficherMotDePasse ? 'text' : 'password'"
                autocomplete="current-password"
                maxlength="128"
                placeholder="••••••••"
                :class="{ 'auth-input--error': erreurMotDePasse, 'auth-input--touched': champMotDePasseTouche }"
                @blur="champMotDePasseTouche = true; validerChampMotDePasse()"
                @input="erreurMotDePasse = false"
                required
              />
              <button
                class="auth-visibility"
                type="button"
                :aria-label="afficherMotDePasse ? 'Masquer le mot de passe' : 'Afficher le mot de passe'"
                @click="afficherMotDePasse = !afficherMotDePasse"
              >
                {{ afficherMotDePasse ? 'Masquer' : 'Afficher' }}
              </button>
            </div>
            <p v-if="erreurMotDePasse" class="auth-field-error">
              Le mot de passe est requis.
            </p>
          </div>

          <button
            type="submit"
            class="auth-btn-primary"
            :disabled="occupe"
          >
            <span v-if="occupe" class="auth-loader" aria-hidden="true"></span>
            {{ occupe ? 'Connexion en cours…' : 'Se connecter' }}
          </button>

          <p v-if="message" class="auth-message">{{ message }}</p>
        </form>

        <div class="auth-divider"><span>ou</span></div>

        <div class="auth-social">
          <button class="auth-btn-social auth-social-google" type="button">
            <span class="auth-social-icon">G</span> Continuer avec Google
          </button>
          <button class="auth-btn-social auth-social-apple" type="button">
            <span class="auth-social-icon">A</span> Continuer avec Apple
          </button>
        </div>

        <div class="auth-footer">
          <p class="auth-footer-text">
            Nouveau sur AgriFarm ?
            <a class="auth-footer-link" href="#" @click.prevent="basculerInscription">Créer un compte</a>
          </p>
          <div class="auth-trust">
            <span class="trust-icon">🔒</span>
            <span class="trust-text">Connexion sécurisée</span>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
/* LoginPage utilise les classes partagées dans auth-shared.css */
</style>
