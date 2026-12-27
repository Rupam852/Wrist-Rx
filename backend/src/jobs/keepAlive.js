const http = require('http');
const https = require('https');

const TEN_MINUTES_MS = 10 * 60 * 1000;
let keepAliveTimer = null;

/**
 * Periodically pings the external Render URL so the free-tier instance
 * stays warm alongside external cron monitors (e.g. GitHub Actions).
 */
function startKeepAlive() {
  if (keepAliveTimer) return;

  const targetUrl =
    process.env.RENDER_EXTERNAL_URL ||
    (process.env.NODE_ENV === 'production' ? 'https://wrist-rx.onrender.com' : null);

  if (!targetUrl) {
    console.log('ℹ️ Keep-alive skipped (local/non-production environment)');
    return;
  }

  const healthUrl = `${targetUrl.replace(/\/$/, '')}/health`;
  const client = healthUrl.startsWith('https') ? https : http;

  const ping = () => {
    const req = client.get(healthUrl, { timeout: 15000 }, (res) => {
      res.resume(); // Drain response so socket closes cleanly
      if (res.statusCode !== 200) {
        console.warn(`⚠️ Keep-alive ping returned HTTP ${res.statusCode}`);
      }
    });

    req.on('timeout', () => {
      req.destroy();
    });

    req.on('error', (err) => {
      console.warn(`⚠️ Keep-alive ping error: ${err.message}`);
    });
  };

  keepAliveTimer = setInterval(ping, TEN_MINUTES_MS);
  if (typeof keepAliveTimer.unref === 'function') {
    keepAliveTimer.unref();
  }
  console.log(`💓 Keep-alive enabled (every 10m -> ${healthUrl})`);
}

module.exports = { startKeepAlive };
