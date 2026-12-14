const express = require('express');
const path = require('node:path');

const app = express();
app.disable('x-powered-by');

app.get('/', (_request, response) => {
  response.sendFile(path.join(__dirname, 'index.html'));
});

app.get('/healthz', (_request, response) => {
  response.json({ status: 'ok' });
});

if (require.main === module) {
  const server = app.listen(3000, '0.0.0.0', () => {
    console.log('Aplicação disponível na porta 3000');
  });

  process.once('SIGTERM', () => server.close());
}

module.exports = app;
