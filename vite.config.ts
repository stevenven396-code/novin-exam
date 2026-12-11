import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { VitePWA } from 'vite-plugin-pwa';

export default defineConfig({
  base: '/novin-exam/',
  plugins: [
    react(),
    VitePWA({
      // 'prompt': a new deploy never reloads a student mid-exam; it applies once the app is reopened.
      registerType: 'prompt',
      includeAssets: ['favicon.svg', 'apple-touch-icon.png'],
      manifest: {
        name: 'Novin Exam - Online Assessment Platform',
        short_name: 'Novin Exam',
        description: 'Secure online examination system for Novin Language Institute',
        theme_color: '#111827',
        background_color: '#f5f6f8',
        display: 'standalone',
        orientation: 'any',
        start_url: '/novin-exam/',
        scope: '/novin-exam/',
        icons: [
          { src: '/novin-exam/icons/icon-192.png', sizes: '192x192', type: 'image/png', purpose: 'any' },
          { src: '/novin-exam/icons/icon-512.png', sizes: '512x512', type: 'image/png', purpose: 'any' },
          { src: '/novin-exam/icons/icon-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' }
        ]
      },
      // App shell only. Supabase/API responses are intentionally NOT cached (exam data must be fresh and per-user).
      workbox: { globPatterns: ['**/*.{js,css,html,ico,png,svg,woff,woff2}'], navigateFallbackDenylist: [/^\/auth\//, /^\/rest\//] },
      devOptions: { enabled: false }
    })
  ],
  build: { sourcemap: false, rollupOptions: { output: { manualChunks: { 'react-vendor': ['react', 'react-dom'], 'supabase-vendor': ['@supabase/supabase-js'] } } } }
});
