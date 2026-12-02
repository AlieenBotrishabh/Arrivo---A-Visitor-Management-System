import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

// In development, send /api calls to the FastAPI server on port 8000.
export default defineConfig({
  plugins: [react()],
  server: {
    port: 5173,
    host: true, // also reachable from phones on the same Wi-Fi (links in visitor emails)
    proxy: {
      "/api": "http://127.0.0.1:8000",
    },
  },
});
