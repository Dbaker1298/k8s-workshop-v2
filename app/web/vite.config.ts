import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// `npm run dev` forwards /api to the compose stack that `task up` runs on this
// machine, through the Web container, which forwards it on to API.
export default defineConfig({
  plugins: [react()],
  server: {
    proxy: {
      '/api': 'http://localhost:8000',
    },
  },
})
