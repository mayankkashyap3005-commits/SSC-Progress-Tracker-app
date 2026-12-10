// Web stand-in for dart:io File (never used on web).
import 'dart:typed_data';

class File {
  final String path;
  File(this.path);
  Future<bool> exists() async => false;
  Future<Uint8List> readAsBytes() async => throw UnsupportedError('web');
  Future<File> writeAsBytes(List<int> b) async => this;
  Future<File> delete() async => this;
}
