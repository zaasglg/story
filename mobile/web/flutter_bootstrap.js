{{flutter_js}}
{{flutter_build_config}}

(async () => {
  const local = ['localhost', '127.0.0.1', '[::1]'].includes(location.hostname);
  try {
  if (local && 'serviceWorker' in navigator) {
    // Local builds must pick up API/config changes without an offline bundle
    // silently serving an older release. Leave the Firebase worker untouched.
    const controlledByFlutter = navigator.serviceWorker.controller?.scriptURL
      .includes('/flutter_service_worker.js');
    const registrations = await navigator.serviceWorker.getRegistrations();
    await Promise.all(registrations.filter(registration =>
      [registration.active, registration.waiting, registration.installing]
        .some(worker => worker?.scriptURL.includes('/flutter_service_worker.js'))
    ).map(registration => registration.unregister()));
    if ('caches' in window) {
      await Promise.all(['flutter-app-cache', 'flutter-temp-cache', 'flutter-app-manifest']
        .map(name => caches.delete(name)));
    }
    if (controlledByFlutter && !sessionStorage.getItem('alash-local-worker-reset')) {
      sessionStorage.setItem('alash-local-worker-reset', '1');
      location.reload();
      return;
    }
    if (!controlledByFlutter) sessionStorage.removeItem('alash-local-worker-reset');
  }
  } catch (error) {
    // Restricted browser storage must not prevent the login page from loading.
    console.warn('Local cache cleanup skipped.', error);
  }
  _flutter.loader.load(local ? {} : {
    serviceWorkerSettings: {
      serviceWorkerVersion: {{flutter_service_worker_version}},
    },
  });
})();
