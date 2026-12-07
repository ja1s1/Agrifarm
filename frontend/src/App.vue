<script setup lang="ts">
import { useAuth } from './auth/useAuth';
import DashboardPage from './view/dashbordView/DashboardPage.vue';
import RegisterPage from './view/authView /RegisterPage.vue';
import LoginPage from './view/authView /LoginPage.vue';

const {
  mode, utilisateur, message, occupe, deconnecter,
} = useAuth();
</script>

<template>
  <div class="app-root">
    <!-- Dashboard quand connecté -->
    <DashboardPage v-if="utilisateur" />

    <!-- Pages d'authentification quand non connecté -->
    <main v-else class="auth-app">
      <RegisterPage v-if="mode === 'register'" />
      <LoginPage v-else />
    </main>
  </div>
</template>

<style scoped>
.app-root {
  min-height: 100vh;
  width: 100%;
  background: var(--af-cream);
}

.auth-app {
  min-height: 100vh;
  width: 100%;
  background:
    radial-gradient(circle at 12% 10%, rgb(218 188 126 / 0.26), transparent 25rem),
    radial-gradient(circle at 88% 88%, rgb(132 165 177 / 0.22), transparent 27rem),
    linear-gradient(135deg, #f5f1e8 0%, #edf1ee 48%, #e6ebed 100%);
  display: flex;
  align-items: center;
  justify-content: center;
  padding: clamp(16px, 4vw, 56px);
  box-sizing: border-box;
}

@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    transition-duration: 0.01ms !important;
  }
}
</style>
