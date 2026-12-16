// Templat PM2 untuk satu aplikasi Niniworks. Salin apa adanya ke <app-dir>/ecosystem.config.js; tidak ada
// yang perlu diganti. Dimuat oleh deploy.sh lewat `pm2 startOrReload ... --update-env`.
//
// Satu nama: nama PM2 = nama folder <app-dir> (mis. /srv/apps/nini-kasir -> nini-kasir), sama dengan
// PM2_APP bawaan deploy.sh dan rollback.sh. Mau nama lain: ganti nama foldernya, bukan berkas ini.
//
// Tata letak: <app-dir>/current -> releases/<rilis>, <app-dir>/shared/.env (izin 600).
// Rahasia ada di shared/.env dan tidak ditulis di berkas ini.
const fs = require('fs')
const path = require('path')

const APP_DIR = __dirname
const APP_NAME = path.basename(APP_DIR)
const ENV_FILE = path.join(APP_DIR, 'shared', '.env')

// PORT punya satu sumber: shared/.env (atau process.env). Tidak ada bawaan, supaya PM2, Nginx, dan
// health check tidak pernah beda port. Hanya PORT yang dibaca; rahasia lain tidak masuk env PM2
// karena Next membaca .env sendiri lewat symlink current/.env.
function readPort(file) {
  if (fs.existsSync(file)) {
    for (const line of fs.readFileSync(file, 'utf8').split('\n')) {
      const m = line.match(/^PORT=(.*)$/)
      if (m) return m[1].replace(/^["']|["']$/g, '').trim()
    }
  }
  return process.env.PORT
}
const PORT = readPort(ENV_FILE)
if (!PORT || !/^[0-9]+$/.test(PORT)) {
  throw new Error('PORT tidak ada atau bukan angka di ' + ENV_FILE + ' (isi PORT=<angka>)')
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
      env: { NODE_ENV: 'production', PORT: String(PORT) },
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
