// Phase 1 — Firebase Storage service
import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  // Lazy getter — avoids crash when Firebase is not yet initialised
  FirebaseStorage get _storage => FirebaseStorage.instance;

  /// 上傳照片至 Firebase Storage
  /// 路徑：{uid}/{caseId}/{relativePath}
  /// Phase 1: if Firebase not configured, returns a local:// stub URL
  Future<String> uploadPhoto({
    required String uid,
    required String caseId,
    required String relativePath,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final ref = _storage.ref('$uid/$caseId/$relativePath');
      final task = ref.putFile(file);

      if (onProgress != null) {
        task.snapshotEvents.listen((snap) {
          if (snap.totalBytes > 0) {
            onProgress(snap.bytesTransferred / snap.totalBytes);
          }
        });
      }

      final snapshot = await task;
      return snapshot.ref.getDownloadURL();
    } catch (e) {
      // Firebase not initialised (Phase 1) — return stub URL so the upload
      // queue does not block the submit button indefinitely.
      final msg = e.toString();
      if (msg.contains('[DEFAULT]') ||
          msg.contains('no-app') ||
          msg.contains('No Firebase App')) {
        return 'local://$uid/$caseId/$relativePath';
      }
      rethrow;
    }
  }

  /// 刪除照片
  Future<void> deletePhoto(String downloadUrl) async {
    if (downloadUrl.startsWith('local://')) return; // Phase 1 stub — skip
    await _storage.refFromURL(downloadUrl).delete();
  }

  /// 列出案件下的所有檔案
  Future<List<Reference>> listCaseFiles(String uid, String caseId) async {
    final ref = _storage.ref('$uid/$caseId');
    final result = await ref.listAll();
    return result.items;
  }
}
