<script setup lang="ts">
import { useAuth } from './auth/useAuth';

const {
  mode, utilisateur, nom, email, telephone, motDePasse, confirmation,
  message, occupe, changerMode, soumettre, deconnecter,
} = useAuth();
</script>

<template>
  <main>
    <section v-if="utilisateur">
      <h1>Bienvenue, {{ utilisateur.nom }}</h1>
      <p>{{ utilisateur.email }}</p>
      <button :disabled="occupe" @click="deconnecter">Se déconnecter</button>
    </section>

    <section v-else>
      <h1>{{ mode === 'register' ? 'Créer un compte AgriFarm' : 'Connexion AgriFarm' }}</h1>

      <form @submit.prevent="soumettre">
        <p v-if="mode === 'register'">
          <label>Nom
            <input v-model="nom" autocomplete="name" maxlength="150" required />
          </label>
        </p>

        <p>
          <label>Email
            <input v-model="email" type="email" autocomplete="username"
                   maxlength="190" required />
          </label>
        </p>

        <p v-if="mode === 'register'">
          <label>Téléphone (facultatif)
            <input v-model="telephone" type="tel" autocomplete="tel" maxlength="30" />
          </label>
        </p>

        <p>
          <label>Mot de passe
            <input v-model="motDePasse" type="password" required maxlength="128"
                   :minlength="mode === 'register' ? 5 : 1"
                   :autocomplete="mode === 'register' ? 'new-password' : 'current-password'" />
          </label>
          <small v-if="mode === 'register'">5 caractères minimum.</small>
        </p>

        <p v-if="mode === 'register'">
          <label>Confirmer le mot de passe
            <input v-model="confirmation" type="password"
                   autocomplete="new-password" required />
          </label>
        </p>

        <button type="submit" :disabled="occupe">
          {{ mode === 'register' ? 'Créer mon compte' : 'Me connecter' }}
        </button>
      </form>

      <button type="button" :disabled="occupe" @click="changerMode">
        {{ mode === 'login' ? 'Créer un compte' : 'J’ai déjà un compte' }}
      </button>
    </section>

    <p aria-live="polite">{{ message }}</p>
  </main>
</template>