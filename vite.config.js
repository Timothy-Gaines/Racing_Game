import {defineConfig} from 'vite'
export default defineConfig({
  // Only ship the procedural maps imported by the browser prototype.
  publicDir:false,
  server:{watch:{ignored:['**/output/**','**/native/**','**/build/**']}},
  build:{rollupOptions:{output:{manualChunks:{three:['three']}}}}
})
