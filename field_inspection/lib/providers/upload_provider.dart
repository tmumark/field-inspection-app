// Phase 1 — Upload queue providers (reactive via stateStream)
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/upload_queue.dart';

/// The singleton queue instance exposed to Riverpod
final uploadQueueProvider = Provider<UploadQueue>((ref) {
  final queue = UploadQueue.instance;
  ref.onDispose(queue.dispose);
  return queue;
});

/// Reactive snapshot of the queue — rebuilds on every queue change
final uploadQueueStreamProvider = StreamProvider<List<UploadTask>>((ref) {
  return ref.watch(uploadQueueProvider).stateStream;
});

/// 全域：是否有待上傳任務
final hasPendingUploadsProvider = Provider<bool>((ref) {
  ref.watch(uploadQueueStreamProvider); // subscribe for reactivity
  return ref.watch(uploadQueueProvider).hasPendingUploads;
});

/// 指定案件的待上傳張數
final pendingUploadsForCaseProvider =
    Provider.family<int, String>((ref, caseId) {
  ref.watch(uploadQueueStreamProvider);
  return ref.watch(uploadQueueProvider).pendingCountForCase(caseId);
});

/// 指定案件是否有任何待上傳任務
final hasPendingForCaseProvider =
    Provider.family<bool, String>((ref, caseId) {
  ref.watch(uploadQueueStreamProvider);
  return ref.watch(uploadQueueProvider).hasPendingForCase(caseId);
});

/// 指定案件永久失敗的張數
final failedUploadsForCaseProvider =
    Provider.family<int, String>((ref, caseId) {
  ref.watch(uploadQueueStreamProvider);
  return ref.watch(uploadQueueProvider).failedCountForCase(caseId);
});

/// 指定案件是否已清除本機照片
final localPhotosClearedProvider =
    FutureProvider.family<bool, String>((ref, caseId) async {
  return UploadQueue.isLocalCleared(caseId);
});
