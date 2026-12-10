import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import 'images.dart';
import 'store.dart';

enum SyncState { local, offline, syncing, synced }

/// Mirrors the local Store to Firestore at users/{uid}/{collection}/{id}
/// and merges remote changes back (last write wins on `_u`).
class SyncService extends ChangeNotifier {
  SyncService._();
  static final SyncService i = SyncService._();

  bool ready = false; // Firebase initialised
  User? user;
  SyncState state = SyncState.local;
  String? error;
  final List<StreamSubscription> _subs = [];
  bool _fromCache = false, _pending = false;

  bool get configured => firebaseConfigured;
  bool _gsInit = false;
  static const _webClientId = '916101320813-aptgqo4rpl9c1i03k73oaj33t9v1pob3.apps.googleusercontent.com';

  Future<void> init() async {
    if (!configured) return;
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
      ready = true;
      notifyListeners();
      FirebaseAuth.instance.authStateChanges().listen((u) {
        user = u;
        if (u != null) {
          _start(u.uid);
        } else {
          _stop();
          state = SyncState.local;
        }
        notifyListeners();
      });
    } catch (e) {
      error = '$e';
      ready = false;
    }
  }

  Future<String?> signIn() async {
    if (!ready) return 'Firebase abhi set nahi hai';
    try {
      if (kIsWeb) {
        await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
        return null;
      }
      // Android: native Google account picker, then hand the ID token to Firebase.
      final gs = GoogleSignIn.instance;
      if (!_gsInit) {
        await gs.initialize(serverClientId: _webClientId);
        _gsInit = true;
      }
      final acc = await gs.authenticate();
      final idToken = acc.authentication.idToken;
      if (idToken == null) return 'Login nahi hua: Google se token nahi mila';
      await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return 'Login cancel ho gaya';
      return 'Login nahi hua: ${e.description ?? e.code.name}';
    } catch (e) {
      return 'Login nahi hua: $e';
    }
  }

  Future<void> signOut() async {
    if (!ready) return;
    await FirebaseAuth.instance.signOut();
    if (!kIsWeb && _gsInit) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
  }

  CollectionReference<Map<String, dynamic>> _col(String uid, String c) =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection(c);

  Future<void> _start(String uid) async {
    _stop();
    state = SyncState.syncing;
    notifyListeners();
    // 1. upload everything we have locally (server keeps the newest by _u via merge below)
    try {
      final raw = store.raw();
      // read remote, merge into local (newest wins), then push the merged result
      for (final c in kCollections) {
        final snap = await _col(uid, c).get();
        for (final d in snap.docs) {
          store.mergeRemote(c, d.id, d.data());
        }
      }
      // push merged result
      var b = FirebaseFirestore.instance.batch();
      var n = 0;
      for (final c in kCollections) {
        for (final e in raw[c]!.entries) {
          b.set(_col(uid, c).doc(e.key), e.value);
          if (++n % 400 == 0) {
            await b.commit();
            b = FirebaseFirestore.instance.batch();
          }
        }
      }
      await b.commit();
    } catch (e) {
      error = '$e';
    }
    images.flushPending();
    // 2. live listeners
    for (final c in kCollections) {
      _subs.add(_col(uid, c).snapshots(includeMetadataChanges: true).listen((snap) {
        for (final ch in snap.docChanges) {
          final d = ch.doc.data();
          if (d != null) store.mergeRemote(c, ch.doc.id, d);
        }
        if (c == 'settings') {
          _fromCache = snap.metadata.isFromCache;
          _pending = snap.metadata.hasPendingWrites;
          _updateState();
        }
      }, onError: (e) {
        error = '$e';
      }));
    }
    // 3. push local edits
    store.onLocalChange = (c, id, doc) {
      final u = user;
      if (u == null) return;
      _pending = true;
      _updateState();
      _col(u.uid, c).doc(id).set(doc).then((_) {
        _pending = false;
        _updateState();
      }).catchError((e) {
        error = '$e';
      });
    };
    _updateState();
  }

  void _updateState() {
    final s = _fromCache ? SyncState.offline : (_pending ? SyncState.syncing : SyncState.synced);
    if (s != state) {
      state = s;
      notifyListeners();
    }
  }

  void _stop() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    store.onLocalChange = null;
  }
}

final sync = SyncService.i;
