// Templat PM2 untuk satu aplikasi Niniworks. Salin ke <app-dir>/ecosystem.config.js lalu ganti
// APP_NAME dan PORT. Dimuat oleh deploy.sh lewat `pm2 startOrReload ... --update-env`.
//
// Tata letak: <app-dir>/current -> releases/<rilis>, <app-dir>/shared/.env (izin 600).
// Rahasia hanya dibaca dari shared/.env; tidak ditulis di berkas ini.
const fs = require('fs')
const path = require('path')

const APP_NAME = 'APP_NAME'
const PORT = 3000
const APP_DIR = __dirname
const ENV_FILE = path.join(APP_DIR, 'shared', '.env')

// Baca KEY=value sederhana dari .env (tanpa mengeksekusi apa pun).
function loadEnv(file) {
  const out = {}
  if (!fs.existsSync(file)) return out
  for (const line of fs.readFileSync(file, 'utf8').split('\n')) {
    const m = line.match(/^([A-Za-z_][A-Za-z0-9_]*)=(.*)$/)
    if (!m) continue
    out[m[1]] = m[2].replace(/^["']|["']$/g, '')
  }
  return out
}

module.exports = {
  apps: [
    {
      name: APP_NAME,
      // cwd lewat symlink current: ganti symlink lalu reload, tanpa mengubah konfigurasi ini.
      cwd: path.join(APP_DIR, 'current'),
      script: 'node_modules/.bin/next',
      // Bind hanya 127.0.0.1; Nginx yang menghadap publik.
      args: `start -p ${PORT} -H 127.0.0.1`,
      instances: 1,
      exec_mode: 'fork',
      env: { ...loadEnv(ENV_FILE), NODE_ENV: 'production', PORT: String(PORT) },
      // Kebijakan restart
      autorestart: true,
      max_restarts: 10,
      min_uptime: '20s',
      restart_delay: 2000,
      max_memory_restart: '500M',
      kill_timeout: 8000,
      // Log: pasang rotasi sekali per server, bukan per aplikasi:
      //   pm2 install pm2-logrotate && pm2 set pm2-logrotate:max_size 10M && pm2 set pm2-logrotate:retain 14
      // Log tidak boleh memuat kode OTP, password, atau token.
      out_file: path.join(APP_DIR, 'logs', 'out.log'),
      error_file: path.join(APP_DIR, 'logs', 'error.log'),
      merge_logs: true,
      time: true,
    },
  ],
}
