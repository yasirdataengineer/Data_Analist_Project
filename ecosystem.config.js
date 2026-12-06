// pm2 processes for running One Hub on a Mac (see scripts/setup-mac.sh).
//   pm2 status · pm2 logs · pm2 restart all
// Each app reads .env itself (node --env-file), so editing .env + `pm2 restart <name>` is enough.
const path = require('path');

const cwd = __dirname;
const nodeArgs = '--env-file-if-exists=.env';

module.exports = {
  apps: [
    { name: 'onehub', script: 'server.js', cwd, node_args: nodeArgs, max_memory_restart: '400M', restart_delay: 2000 },
    { name: 'onehub-bot', script: 'bot.js', cwd, node_args: nodeArgs, restart_delay: 5000 },
    // HTTPS address for Telegram: cloudflared quick tunnel or your own domain (TUNNEL_MODE in .env).
    { name: 'onehub-tunnel', script: path.join('scripts', 'tunnel.sh'), cwd, interpreter: 'bash', restart_delay: 5000 },
    // Daily backup of the data folder at 02:00; also runs once when pm2 starts it.
    { name: 'onehub-backup', script: path.join('scripts', 'backup.sh'), cwd, interpreter: 'bash', autorestart: false, cron_restart: '0 2 * * *' },
  ],
};
