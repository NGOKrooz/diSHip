import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// Dev server (npm run dev:admin). The dashboard calls the API same-origin at
// /api; Vite forwards those requests to the API in the same Codespace, so the
// API port can stay private and no CORS is needed. DEV_ACCESS_TOKEN (a
// Codespaces secret) is added to proxied requests here, on the server side:
// it is never sent to or bundled into the browser.
const apiTarget = process.env.API_PROXY_TARGET ?? 'http://localhost:4000'
const devAccessToken = process.env.DEV_ACCESS_TOKEN?.trim()

// https://vite.dev/config/
export default defineConfig({
  plugins: [react()],
  server: {
    port: 5173,
    strictPort: true,
    // Codespaces serves forwarded ports at https://<codespace>-5173.app.github.dev
    allowedHosts: ['.app.github.dev'],
    proxy: {
      '/api': {
        target: apiTarget,
        headers: devAccessToken ? { 'X-Dev-Access-Token': devAccessToken } : undefined,
      },
    },
  },
})
