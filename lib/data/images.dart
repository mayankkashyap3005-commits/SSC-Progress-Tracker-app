import 'dart:convert';
import 'dart:io' if (dart.library.js_interop) 'io_stub.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'store.dart';
import 'sync.dart';

/// Photos of questions. Kept outside the main store (they are big):
/// phone -> app files folder, web -> browser storage; cloud -> users/{uid}/images/{id} as base64.
class Images {
  Images._();
  static final Images i = Images._();
  final Map<String, Uint8List> _mem = {};
  static const _pendingKey = 'img_pending';

  /// Opens camera or gallery, compresses, saves. Returns the image id or null.
  Future<String?> pick({required bool camera}) async {
    final x = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1100,
      maxHeight: 1600,
      imageQuality: 55,
    );
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    final id = store.newId();
    await _saveLocal(id, bytes);
    _mem[id] = bytes;
    await _upload(id, bytes);
    return id;
  }

  /// Saves any bytes (e.g. a voice note) the same way as a photo. Returns its id.
  Future<String> saveBytes(Uint8List bytes) async {
    final id = store.newId();
    await _saveLocal(id, bytes);
    _mem[id] = bytes;
    await _upload(id, bytes);
    return id;
  }

  Future<void> _saveLocal(String id, Uint8List bytes) async {
    try {
      if (kIsWeb) {
        final p = await SharedPreferences.getInstance();
        await p.setString('img_$id', base64Encode(bytes));
      } else {
        final dir = await getApplicationDocumentsDirectory();
        final f = File('${dir.path}/img_$id.jpg');
        await f.writeAsBytes(bytes);
      }
    } catch (e) {
      debugPrint('image local save failed: $e');
    }
  }

  Future<Uint8List?> _readLocal(String id) async {
    try {
      if (kIsWeb) {
        final p = await SharedPreferences.getInstance();
        final s = p.getString('img_$id');
        return s == null ? null : base64Decode(s);
      }
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/img_$id.jpg');
      if (await f.exists()) return await f.readAsBytes();
    } catch (_) {}
    return null;
  }

  CollectionReference<Map<String, dynamic>>? _col() {
    final u = sync.user;
    if (u == null || !sync.ready) return null;
    return FirebaseFirestore.instance.collection('users').doc(u.uid).collection('images');
  }

  Future<void> _upload(String id, Uint8List bytes) async {
    final c = _col();
    if (c == null) {
      final p = await SharedPreferences.getInstance();
      final l = p.getStringList(_pendingKey) ?? [];
      await p.setStringList(_pendingKey, [...l, id]);
      return;
    }
    c.doc(id).set({'b64': base64Encode(bytes), '_u': DateTime.now().millisecondsSinceEpoch}).catchError((e) => debugPrint('img upload: $e'));
  }

  /// Called after login: upload photos taken while logged out.
  Future<void> flushPending() async {
    final p = await SharedPreferences.getInstance();
    final l = p.getStringList(_pendingKey) ?? [];
    if (l.isEmpty || _col() == null) return;
    await p.setStringList(_pendingKey, []);
    for (final id in l) {
      final b = await _readLocal(id);
      if (b != null) await _upload(id, b);
    }
  }

  Future<Uint8List?> load(String id) async {
    final m = _mem[id];
    if (m != null) return m;
    var b = await _readLocal(id);
    if (b == null) {
      final c = _col();
      if (c != null) {
        try {
          final d = await c.doc(id).get();
          final s = d.data()?['b64'];
          if (s is String) {
            b = base64Decode(s);
            await _saveLocal(id, b);
          }
        } catch (_) {}
      }
    }
    if (b != null) _mem[id] = b;
    return b;
  }

  Future<void> delete(String id) async {
    _mem.remove(id);
    try {
      if (kIsWeb) {
        (await SharedPreferences.getInstance()).remove('img_$id');
      } else {
        final dir = await getApplicationDocumentsDirectory();
        final f = File('${dir.path}/img_$id.jpg');
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
    _col()?.doc(id).delete().catchError((_) {});
  }
}

final images = Images.i;
