/* Generic background notifications only. Configuration is generated at build time. */
importScripts('firebase-config.js');
if (self.ALASH_FIREBASE_CONFIG) {
  importScripts('https://www.gstatic.com/firebasejs/12.19.0/firebase-app-compat.js');
  importScripts('https://www.gstatic.com/firebasejs/12.19.0/firebase-messaging-compat.js');
  firebase.initializeApp(self.ALASH_FIREBASE_CONFIG);
  firebase.messaging(); // Notification payloads are displayed by the Firebase SDK.
}
