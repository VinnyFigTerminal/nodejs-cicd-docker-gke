const { once } = require('node:events');
const app = require('./server');

let server;
let baseUrl;

beforeAll(async () => {
  server = app.listen(0, '127.0.0.1');
  await once(server, 'listening');
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

afterAll(async () => {
  if (server?.listening) {
    server.close();
    await once(server, 'close');
  }
});

test('entrega a página da aplicação', async () => {
  const response = await fetch(baseUrl);
  expect(response.status).toBe(200);
  expect(response.headers.get('content-type')).toMatch(/text\/html/);
  expect(await response.text()).toContain('<h1>App 1.0</h1>');
});

test('retorna sucesso na verificação de saúde', async () => {
  const response = await fetch(`${baseUrl}/healthz`);
  expect(response.status).toBe(200);
  await expect(response.json()).resolves.toEqual({ status: 'ok' });
});

test('retorna 404 para rota desconhecida', async () => {
  const response = await fetch(`${baseUrl}/nao-existe`);
  expect(response.status).toBe(404);
  await response.body.cancel();
});
