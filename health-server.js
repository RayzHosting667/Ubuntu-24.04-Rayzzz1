// RayzHost HTTP health endpoint for Railway.
'use strict';

const http = require('http');
const os = require('os');
const port = Number.parseInt(process.env.PORT || '8080', 10);

const server = http.createServer((req, res) => {
  if (req.url === '/health' || req.url === '/') {
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({
      status: 'ok',
      service: 'RayzHost',
      hostname: os.hostname(),
      sshPort: 22,
      timestamp: new Date().toISOString()
    }));
    return;
  }

  res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
  res.end('not found');
});

server.listen(port, '0.0.0.0', () => {
  console.log(`[RayzHost] HTTP health listening on :${port}`);
});

server.on('error', (error) => {
  console.error('[RayzHost] HTTP health server error:', error);
  process.exit(1);
});
