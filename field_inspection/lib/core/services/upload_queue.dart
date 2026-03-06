// Phase 1 — 離線上傳排隊 + retry ×3 (CLAUDE.md §10.6)
import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'storage_service.dart';

const _maxRetries = 3;

// ── Upload task ────────────────────────────────────────────────────

class UploadTask {
  final String id;
  final String uid;
  final String caseId;
  final String relativePath;
  final String localFilePath;
  bool isUploading;
  String? uploadedUrl;
  String? error;
  int retryCount;
  bool permanentlyFailed;
  double progress;

  UploadTask({
    required this.id,
    required this.uid,
    required this.caseId,
    required this.relativePath,
    required this.localFilePath,
    this.isUploading = false,
    this.uploadedUrl,
    this.error,
    this.retryCount = 0,
    this.permanentlyFailed = false,
    this.progress = 0,
  });

  /// Serialise for SharedPreferences (pipe-delimited)
  String encode() =>
      '$id|$uid|$caseId|$relativePath|$localFilePath|$retryCount|$progress';

  factory UploadTask.decode(String line) {
    final p = line.split('|');
    if (p.length < 6) throw const FormatException('bad task line');
    return UploadTask(
      id: p[0],
      uid: p[1],
      caseId: p[2],
      relativePath: p[3],
      localFilePath: p[4],
      retryCount: int.tryParse(p[5]) ?? 0,
      progress: p.length > 6 ? (double.tryParse(p[6]) ?? 0) : 0,
    );
  }
}

// ── Upload queue singleton ─────────────────────────────────────────

class UploadQueue {
  UploadQueue._();
  static final UploadQueue instance = UploadQueue._();

  final StorageService _storage = StorageService();
  final List<UploadTask> _queue = [];

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isProcessing = false;

  // Broadcasts the full queue snapshot on every state change
  final _stateController = StreamController<List<UploadTask>>.broadcast();
  Stream<List<UploadTask>> get stateStream => _stateController.stream;
  final _completedController = StreamController<UploadTask>.broadcast();
  Stream<UploadTask> get completedStream => _completedController.stream;

  List<UploadTask> get queue => List.unmodifiable(_queue);

  // ── Lifecycle ──────────────────────────────────────────────────

  void init() {
    _connectivitySub =
        Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) {
        _processQueue();
      }
    });
    _loadPersistedQueue();
  }

  void dispose() {
    _connectivitySub?.cancel();
    if (!_stateController.isClosed) _stateController.close();
    if (!_completedController.isClosed) _completedController.close();
  }

  // ── Public API ─────────────────────────────────────────────────

  /// Add a task and immediately attempt upload if online.
  Future<void> enqueue(UploadTask task) async {
    _queue.add(task);
    _notify();
    await _persist();
    _tryProcess();
  }

  /// Reset permanently-failed tasks for a case and retry.
  void retryFailed(String caseId) {
    for (final t in _queue) {
      if (t.caseId == caseId && t.permanentlyFailed) {
        t.permanentlyFailed = false;
        t.retryCount = 0;
        t.error = null;
      }
    }
    _notify();
    _tryProcess();
  }

  /// Remove pending (not uploading yet) tasks for a local file path.
  /// Returns number of removed tasks.
  Future<int> removePendingByLocalPath({
    required String caseId,
    required String localFilePath,
  }) async {
    final before = _queue.length;
    _queue.removeWhere((t) =>
        t.caseId == caseId &&
        t.localFilePath == localFilePath &&
        !t.isUploading &&
        t.uploadedUrl == null);
    final removed = before - _queue.length;
    if (removed > 0) {
      _notify();
      await _persist();
    }
    return removed;
  }

  bool isUploadingByLocalPath({
    required String caseId,
    required String localFilePath,
  }) {
    return _queue.any((t) =>
        t.caseId == caseId &&
        t.localFilePath == localFilePath &&
        t.isUploading);
  }

  // ── Per-case query helpers ─────────────────────────────────────

  bool get hasPendingUploads =>
      _queue.any((t) => t.uploadedUrl == null && !t.permanentlyFailed);

  int pendingCountForCase(String caseId) => _queue
      .where((t) => t.caseId == caseId && !t.permanentlyFailed)
      .length;

  bool hasPendingForCase(String caseId) =>
      _queue.any((t) => t.caseId == caseId && !t.permanentlyFailed);

  int failedCountForCase(String caseId) =>
      _queue.where((t) => t.caseId == caseId && t.permanentlyFailed).length;

  // ── Local-cleared flag (SharedPreferences) ────────────────────

  static Future<void> markLocalCleared(String caseId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('local_cleared_$caseId', true);
  }

  static Future<bool> isLocalCleared(String caseId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('local_cleared_$caseId') ?? false;
  }

  // ── Private ────────────────────────────────────────────────────

  void _notify() {
    if (!_stateController.isClosed) {
      _stateController.add(List<UploadTask>.from(_queue));
    }
  }

  void _tryProcess() async {
    final result = await Connectivity().checkConnectivity();
    if (result.any((r) => r != ConnectivityResult.none)) {
      _processQueue();
    }
  }

  Future<void> _processQueue() async {
    if (_isProcessing) return;
    _isProcessing = true;

    for (final task in List<UploadTask>.from(_queue)) {
      if (task.uploadedUrl != null) {
        _queue.remove(task); // clean up stale entries
        continue;
      }
      if (task.isUploading) continue;
      if (task.permanentlyFailed) continue;

      task.isUploading = true;
      task.progress = 0;
      _notify();

      try {
        final file = File(task.localFilePath);
        if (!file.existsSync()) {
          // Local file gone — permanently failed
          task.isUploading = false;
          task.permanentlyFailed = true;
          task.error = '本機檔案不存在';
          _notify();
          await _persist();
          continue;
        }

        final url = await _storage.uploadPhoto(
          uid: task.uid,
          caseId: task.caseId,
          relativePath: task.relativePath,
          file: file,
          onProgress: (p) {
            task.progress = p;
            _notify();
          },
        );

        task.uploadedUrl = url;
        task.isUploading = false;
        task.progress = 1;
        task.error = null;
        _notify();
        if (!_completedController.isClosed) {
          _completedController.add(task);
        }
        _queue.remove(task);
        await _persist();
      } catch (e) {
        task.isUploading = false;
        task.progress = 0;
        task.retryCount++;
        task.error = e.toString();
        if (task.retryCount >= _maxRetries) {
          task.permanentlyFailed = true;
        }
        _notify();
        await _persist();
      }
    }

    _isProcessing = false;
  }

  // ── Persistence ────────────────────────────────────────────────

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'upload_queue_v1',
        _queue.map((t) => t.encode()).toList(),
      );
    } catch (_) {
      // persistence failure is non-fatal
    }
  }

  Future<void> _loadPersistedQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lines = prefs.getStringList('upload_queue_v1') ?? [];
      for (final line in lines) {
        try {
          _queue.add(UploadTask.decode(line));
        } catch (_) {
          // skip corrupt entries
        }
      }
      _notify();
      _tryProcess();
    } catch (_) {
      // start with empty queue on any error
    }
  }
}
