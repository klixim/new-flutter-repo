/* Keep this version aligned with firebase_core_web's supported JS SDK. */
const sdk = 'https://www.gstatic.com/firebasejs/12.19.0/';
importScripts(
  sdk + 'firebase-app-compat.js',
  sdk + 'firebase-messaging-compat.js',
  sdk + 'firebase-auth-compat.js',
);

const options = Object.fromEntries(new URL(self.location.href).searchParams);
const app = firebase.initializeApp(options);
const messaging = app.messaging();
let authReady;
let timer;
let timerRun = 0;

self.addEventListener('install', (event) => event.waitUntil(self.skipWaiting()));

function getAuth() {
  if (!authReady) {
    const auth = app.auth();
    authReady = new Promise((resolve, reject) => {
      const unsubscribe = auth.onAuthStateChanged(() => {
        unsubscribe();
        resolve(auth);
      }, reject);
    });
  }
  return authReady;
}

async function writeTimestamp(field, expectedUid) {
  const user = (await getAuth()).currentUser;
  if (!user || (expectedUid && user.uid !== expectedUid)) {
    if (expectedUid) throw new Error('Войдите в Firebase и повторите проверку.');
    return;
  }
  const url = new URL(
    '/web_push_diagnostics/' + encodeURIComponent(user.uid) + '/' + field + '.json',
    options.databaseURL,
  );
  url.searchParams.set('auth', await user.getIdToken());
  const response = await fetch(url, {
    method: 'PUT',
    body: JSON.stringify({ '.sv': 'timestamp' }),
    headers: { 'Content-Type': 'application/json' },
    signal: AbortSignal.timeout(8000),
  });
  if (!response.ok) throw new Error('Realtime Database: HTTP ' + response.status);
}

// FCM displays the notification from a console test message. Returning this
// promise keeps the background push event alive for the diagnostic write.
messaging.onBackgroundMessage(async () => {
  try {
    await writeTimestamp('lastBackgroundPushAt');
  } catch (error) {
    console.warn('Background push diagnostics:', error.message);
  }
});

self.addEventListener('message', (event) => {
  const { type, uid } = event.data ?? {};
  const port = event.ports[0];
  if (type !== 'start-push-diagnostics' || typeof uid !== 'string' || !port) return;

  const run = ++timerRun;
  clearInterval(timer);
  event.waitUntil((async () => {
    try {
      await writeTimestamp('lastIntervalAt', uid);
      if (run === timerRun) {
        const deadline = Date.now() + 60_000;
        let pending = false;
        timer = setInterval(async () => {
          if (run !== timerRun) return;
          if (Date.now() >= deadline) {
            clearInterval(timer);
            return;
          }
          if (pending) return;
          pending = true;
          try {
            await writeTimestamp('lastIntervalAt', uid);
          } catch (error) {
            if (run === timerRun) clearInterval(timer);
            console.warn('Push timer diagnostics:', error.message);
          } finally {
            pending = false;
          }
        }, 5000);
      }
      port.postMessage('ok');
    } catch (error) {
      port.postMessage(error.message);
    }
  })());
});
