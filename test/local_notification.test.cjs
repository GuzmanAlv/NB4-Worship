const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const script = fs.readFileSync(require.resolve('../web/ministry.js'), 'utf8');

function browser(permission) {
  const calls = [];
  const registration = {
    async showNotification(title, options) { calls.push({ title, options }); },
    get pushManager() { assert.fail('La prueba no debe consultar suscripciones'); }
  };
  const context = {
    navigator: { serviceWorker: { ready: Promise.resolve(registration) } },
    Notification: { permission, requestPermission: async () => permission },
    fetch: () => assert.fail('La prueba no debe llamar al servidor')
  };
  context.window = context;
  vm.runInNewContext(script, context);
  return { calls, run: context.nb4TestNotification };
}

test('Solo el navegador que pulsa el botón recibe un aviso', async () => {
  const a = browser('granted');
  const b = browser('granted');
  assert.equal(await a.run(), 'ok');
  assert.equal(a.calls.length, 1);
  assert.equal(a.calls[0].options.tag, 'nb4-test');
  assert.equal(b.calls.length, 0);
});

test('Con permiso denegado se explica el problema sin enviar nada', async () => {
  const device = browser('denied');
  assert.match(await device.run(), /Permite/);
  assert.equal(device.calls.length, 0);
});
