importScripts('https://www.gstatic.com/firebasejs/9.0.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/9.0.0/firebase-messaging-compat.js');

// Initialize the Firebase app in the service worker
firebase.initializeApp({
    apiKey: "AIzaSyBjB0ycEszGoi67u09fndQ6Rxvx__bNS8c",
    authDomain: "path2-5a856.firebaseapp.com",
    projectId: "path2-5a856",
    storageBucket: "path2-5a856.firebasestorage.app",
    messagingSenderId: "87700072871",
    appId: "1:87700072871:web:2938f436b96b557a07ee82",
    measurementId: "G-VXQKQY92RR"
});

const messaging = firebase.messaging();