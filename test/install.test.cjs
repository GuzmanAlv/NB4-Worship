const test = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const vm = require('node:vm');
const source = readFileSync('web/descargar/install.js', 'utf8');

function landing(userAgent, standalone = false) {
  const events = {};
  const listeners = {addEventListener(type, fn) { events[type] = fn; }};
  const fields = {a: {}, span: {}, strong: {}};
  const elements = {
    install: {...listeners, hidden: true, setAttribute() {}},
    status: {},
    help: {hidden: true, querySelector: key => fields[key], scrollIntoView() {}},
  };
  const location = {replace(path) { this.path = path; }};
  const serviceWorker = {register(path) { this.path = path; return Promise.resolve(); }};
  vm.runInNewContext(source, {
    window: listeners, location, navigator: {userAgent, standalone, serviceWorker},
    matchMedia: () => ({matches: false}), document: {getElementById: key => elements[key]},
  });
  return {events, fields, location, serviceWorker, ...elements};
}

test('La instalación abre el cancionero y reutiliza el servicio de avisos', () => {
  const manifest = JSON.parse(readFileSync('web/manifest.json', 'utf8'));
  assert.equal(manifest.start_url, '/');
  assert.equal(manifest.scope, '/');
  assert.equal(manifest.display, 'standalone');
  assert.equal(landing('Android').serviceWorker.path, '/offline.js');
  assert.equal(landing('iPhone', true).location.path, '/');
});

test('Solo pide instalar al pulsar y consume cada permiso una vez', async () => {
  const {events, install, status} = landing('Android');
  let calls = 0;
  const offer = outcome => events.beforeinstallprompt({
    preventDefault() {}, prompt() { calls++; }, userChoice: Promise.resolve({outcome}),
  });
  offer('dismissed');
  assert.equal(calls, 0);
  await events.click();
  assert.match(status.textContent, /cancelada/);
  await events.click();
  assert.equal(calls, 1);
  offer('accepted');
  await events.click();
  assert.equal(calls, 2);
  assert.equal(install.hidden, true);
});

test('Sin aviso nativo muestra las instrucciones de la plataforma', async () => {
  for (const [ua, match] of [['iPhone', /Safari/], ['Android', /Chrome/], ['Desktop', /Edge/]]) {
    const {events, help, fields} = landing(ua);
    await events.click();
    assert.equal(help.hidden, false);
    assert.match(fields.span.textContent, match);
  }
});
