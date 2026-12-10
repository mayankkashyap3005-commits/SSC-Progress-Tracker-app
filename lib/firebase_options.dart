// Firebase config. Filled in from the project's Firebase console
// (google-services.json for Android, firebaseConfig for web).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Set to true once real values are filled in below.
const firebaseConfigured = true;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    return web;
  }

  static const web = FirebaseOptions(
    apiKey: 'AIzaSyB8Gd7VAViSiEJwN1R8Q7rwCoWmmRFbRSw',
    appId: '1:916101320813:web:1c928bd5a1611b48686f64',
    messagingSenderId: '916101320813',
    projectId: 'ssc-tracker-6f569',
    authDomain: 'ssc-tracker-6f569.firebaseapp.com',
    storageBucket: 'ssc-tracker-6f569.firebasestorage.app',
  );

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyDs3JmSQAig7wcXaTX3oCElsAg2nJk8RgY',
    appId: '1:916101320813:android:1770addca5623b67686f64',
    messagingSenderId: '916101320813',
    projectId: 'ssc-tracker-6f569',
    storageBucket: 'ssc-tracker-6f569.firebasestorage.app',
  );
}
