<script setup lang="ts">
import { ref } from 'vue'
import { useAuth } from '../../auth/useAuth'

const {
  mode, nom, email, telephone, motDePasse, confirmation,
  message, occupe, soumettre,
} = useAuth()

const afficherMotDePasse = ref(false)
const afficherConfirmation = ref(false)
const champNomTouche = ref(false)
const champEmailTouche = ref(false)
const champMotDePasseTouche = ref(false)
const champConfirmationTouche = ref(false)
const erreurNom = ref(false)
const erreurEmail = ref(false)
const erreurMotDePasse = ref(false)
const erreurConfirmation = ref(false)
const accepteCGU = ref(false)

const reEmail = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

function basculerConnexion() {
  afficherMotDePasse.value = false
  afficherConfirmation.value = false
  mode.value = 'login'
}

function validerNom() {
  erreurNom.value = nom.value.trim().length === 0 && champNomTouche.value
}

function validerEmail() {
  erreurEmail.value = (!reEmail.test(email.value) || email.value.trim().length === 0) && champEmailTouche.value
}

function validerMotDePasse() {
  erreurMotDePasse.value = motDePasse.value.length < 5 && champMotDePasseTouche.value
}

function validerConfirmation() {
  erreurConfirmation.value = confirmation.value !== motDePasse.value && champConfirmationTouche.value
}
</script>

<template>
  <div class="auth-page">
    <div class="auth-left" aria-hidden="true">
      <button class="auth-back" type="button" @click="basculerConnexion" aria-label="Retour à la connexion">
        ← Retour à la connexion
      </button>

      <video class="auth-forest" autoplay muted loop playsinline preload="metadata" poster="https://images.unsplash.com/photo-1500382017468-9049fed747ef?auto=format&fit=crop&w=1200&q=85" aria-hidden="true">
        <source src="https://videos.pexels.com/video-files/8333973/8333973-uhd_4096_2160_25fps.mp4" type="video/mp4" />
      </video>
      <div class="auth-forest-overlay"></div>

      <div class="auth-content">
        <div class="auth-badge">
          <span class="badge-dot" aria-hidden="true"></span>
          Nouveau compte
        </div>
        <h1 class="auth-title">Cultivez votre avenir.</h1>
        <p class="auth-subtitle">
          Créez votre compte AgriFarm pour suivre vos cultures, gérer vos tâches et piloter votre exploitation.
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
          <h2 class="auth-heading">Créer un compte</h2>
          <p class="auth-description">
            Rejoignez la communauté d'agriculteurs connectés. Votre espace d'exploitation vous attend.
          </p>
        </div>

        <form class="auth-form" @submit.prevent="soumettre">
          <div class="auth-field-group">
            <label class="auth-field-label" for="nom">
              Nom complet <span class="auth-required">*</span>
            </label>
            <div class="auth-input-wrapper">
              <span class="auth-input-icon">👤</span>
              <input
                id="nom"
                v-model="nom"
                type="text"
                autocomplete="name"
                maxlength="150"
                placeholder="Votre nom"
                :class="{ 'auth-input--error': erreurNom, 'auth-input--touched': champNomTouche }"
                @blur="champNomTouche = true; validerNom()"
                @input="erreurNom = false"
                required
              />
            </div>
            <p v-if="erreurNom" class="auth-field-error">
              Votre nom est requis.
            </p>
          </div>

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
                autocomplete="email"
                maxlength="190"
                placeholder="nom@exemple.com"
                :class="{ 'auth-input--error': erreurEmail, 'auth-input--touched': champEmailTouche }"
                @blur="champEmailTouche = true; validerEmail()"
                @input="erreurEmail = false"
                required
              />
            </div>
            <p v-if="erreurEmail" class="auth-field-error">
              Veuillez saisir une adresse e-mail valide.
            </p>
          </div>

          <div class="auth-field-group">
            <label class="auth-field-label" for="telephone">
              Téléphone <span class="auth-optional">facultatif</span>
            </label>
            <div class="auth-input-wrapper">
              <span class="auth-input-icon">📞</span>
              <input
                id="telephone"
                v-model="telephone"
                type="tel"
                autocomplete="tel"
                maxlength="30"
                placeholder="+33 6 00 00 00 00"
              />
            </div>
          </div>

          <div class="auth-field-group">
            <label class="auth-field-label" for="motDePasse">
              Mot de passe <span class="auth-required">*</span>
            </label>
            <div class="auth-input-wrapper auth-password">
              <span class="auth-input-icon">🔒</span>
              <input
                id="motDePasse"
                v-model="motDePasse"
                :type="afficherMotDePasse ? 'text' : 'password'"
                autocomplete="new-password"
                maxlength="128"
                minlength="5"
                placeholder="••••••••"
                :class="{ 'auth-input--error': erreurMotDePasse, 'auth-input--touched': champMotDePasseTouche }"
                @blur="champMotDePasseTouche = true; validerMotDePasse()"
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
              5 caractères minimum requis.
            </p>
            <p class="auth-field-help">
              Utilisez un mot de passe fort avec majuscules, chiffres et symboles.
            </p>
          </div>

          <div class="auth-field-group">
            <label class="auth-field-label" for="confirmation">
              Confirmer le mot de passe <span class="auth-required">*</span>
            </label>
            <div class="auth-input-wrapper auth-password">
              <span class="auth-input-icon">🔒</span>
              <input
                id="confirmation"
                v-model="confirmation"
                :type="afficherConfirmation ? 'text' : 'password'"
                autocomplete="new-password"
                placeholder="••••••••"
                :class="{ 'auth-input--error': erreurConfirmation, 'auth-input--touched': champConfirmationTouche }"
                @blur="champConfirmationTouche = true; validerConfirmation()"
                @input="erreurConfirmation = false"
                required
              />
              <button
                class="auth-visibility"
                type="button"
                :aria-label="afficherConfirmation ? 'Masquer le mot de passe' : 'Afficher le mot de passe'"
                @click="afficherConfirmation = !afficherConfirmation"
              >
                {{ afficherConfirmation ? 'Masquer' : 'Afficher' }}
              </button>
            </div>
            <p v-if="erreurConfirmation" class="auth-field-error">
              Les mots de passe ne correspondent pas.
            </p>
          </div>

          <div class="auth-field-group auth-field-checkbox">
            <input
              id="cgu"
              type="checkbox"
              v-model="accepteCGU"
              required
            />
            <label for="cgu" class="auth-field-label">
              J'ai lu et j'accepte les
              <a class="auth-footer-link" href="#">conditions générales d'utilisation</a>
              et la
              <a class="auth-footer-link" href="#">politique de confidentialité</a>.
            </label>
          </div>

          <button
            type="submit"
            class="auth-btn-primary"
            :disabled="occupe || !accepteCGU"
          >
            <span v-if="occupe" class="auth-loader" aria-hidden="true"></span>
            {{ occupe ? 'Création en cours…' : 'Créer mon compte' }}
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
            Déjà un compte ?
            <a class="auth-footer-link" href="#" @click.prevent="basculerConnexion">Se connecter</a>
          </p>
          <div class="auth-trust">
            <span class="trust-icon">🔒</span>
            <span class="trust-text">Compte sécurisé</span>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
/* RegisterPage utilise les classes partagées dans auth-shared.css */
</style>
