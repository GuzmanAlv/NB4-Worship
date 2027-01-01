(() => {
  const button = document.getElementById('install');
  const help = document.getElementById('help');
  const status = document.getElementById('status');
  const ua = navigator.userAgent;
  const ios = /iPhone|iPad|iPod/i.test(ua) ||
    (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  const android = /Android/i.test(ua);
  const embedded = /Instagram|FBAN|FBAV|; wv\)/i.test(ua);
  let pending;
  let installed = false;

  if (navigator.standalone || matchMedia('(display-mode: standalone)').matches) {
    location.replace('/');
    return;
  }

  function showHelp(visible) {
    help.hidden = !visible;
    button.setAttribute('aria-expanded', String(visible));
    if (visible) help.scrollIntoView({block: 'nearest'});
  }

  function installedApp() {
    installed = true;
    pending = null;
    showHelp(false);
    button.hidden = true;
    status.textContent = 'Instalación iniciada. Busca NB4 Worship en tus aplicaciones y ábrela con conexión la primera vez.';
  }

  window.addEventListener('beforeinstallprompt', event => {
    event.preventDefault();
    if (installed) return;
    pending = event;
    if (!help.hidden) {
      showHelp(false);
      status.textContent = 'Ya puedes pulsar «Instalar aplicación».';
    }
  });
  window.addEventListener('appinstalled', installedApp);

  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.register('/offline.js', {scope: '/', updateViaCache: 'none'})
      .catch(error => console.warn('Registro de NB4 Worship', error));
  }

  const [title, instructions] = embedded
    ? ['Abre este enlace en ' + (ios ? 'Safari' : 'Chrome'),
       'Usa el menú del navegador de esta ventana para abrir el enlace fuera de la aplicación. Luego toca «Instalar aplicación».']
    : ios
    ? ['En iPhone o iPad',
       'En Safari, abre NB4 Worship con el botón de abajo. Toca Compartir → Añadir a pantalla de inicio. Si aparece «Abrir como app web», actívalo y pulsa Añadir.']
    : android
    ? ['En Android',
       'Abre la versión web en Chrome. En el menú ⋮, elige Añadir a pantalla de inicio → Instalar. Si ya está instalada, busca NB4 Worship en tus aplicaciones.']
    : ['En computadora',
       'Abre la versión web en Chrome o Edge. Pulsa el icono de instalación en la barra de direcciones o busca «Instalar» en el menú del navegador. Si ya la instalaste, busca NB4 Worship en tus aplicaciones.'];
  help.querySelector('strong').textContent = title;
  help.querySelector('span').textContent = instructions;
  help.querySelector('a').hidden = embedded;
  button.hidden = false;
  button.addEventListener('click', async () => {
    status.textContent = '';
    if (!pending) {
      showHelp(help.hidden);
      return;
    }
    const prompt = pending;
    pending = null;
    button.disabled = true;
    try {
      await prompt.prompt();
      const choice = await prompt.userChoice;
      if (choice.outcome === 'accepted') installedApp();
      else if (!installed) status.textContent = 'Instalación cancelada. Puedes seguir usando la versión web.';
    } catch {
      if (!installed) showHelp(true);
    } finally {
      button.disabled = false;
    }
  });
})();
