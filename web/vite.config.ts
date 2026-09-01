import path from 'node:path'
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'

export default defineConfig({
  plugins: [react(), tailwindcss()],
  resolve: {
    alias: { '@': path.resolve(__dirname, './src') },
  },
  server: {
    port: 5180,
    strictPort: true,
    proxy: {
      // Proxy API calls to the Rails backend during dev so we don't need CORS.
      '/api': {
        target: 'http://127.0.0.1:3030',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api/, ''),
      },
      // Same trick for the WebSocket: keeping the socket same-origin means
      // Action Cable's origin check and CORS both stay out of the way in dev.
      '/cable': {
        target: 'ws://127.0.0.1:3030',
        ws: true,
        changeOrigin: true,
      },
    },
  },
})
