// Phase 1 — 申報 providers
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/slots.dart';
import '../core/utils/file_naming.dart';
import '../models/case_model.dart';
import '../models/shenb_slot.dart';

/// 依案件 ID 取得申報 slot 清單
final shenbSlotsProvider =
    StateNotifierProvider.family<ShenbSlotsNotifier, List<ShenbSlot>, String>(
      (ref, caseId) => ShenbSlotsNotifier(caseId),
    );

class ShenbSlotsNotifier extends StateNotifier<List<ShenbSlot>> {
  final String caseId;
  String get _persistKey => 'shenb_slots_v1_$caseId';

  ShenbSlotsNotifier(this.caseId) : super([]) {
    _loadPersisted();
  }

  /// 依案件模式初始化 slots
  void initSlots(CaseMode mode) {
    if (state.isNotEmpty) return;
    final rawSlots = mode == CaseMode.simple ? kSlotsSimple : kSlotsPublic;
    state = rawSlots
        .map(
          (s) => ShenbSlot(index: s['index'] as int, name: s['name'] as String),
        )
        .toList();
    _persist();
  }

  /// 更新 slot 名稱
  void renameslot(int index, String newName) {
    state = [
      for (final s in state)
        if (s.index == index) s.copyWith(name: newName) else s,
    ];
    _persist();
  }

  /// 增加照片數量
  void addPhoto(int slotIndex) {
    state = [
      for (final s in state)
        if (s.index == slotIndex)
          s.copyWith(photoCount: s.photoCount + 1, done: true)
        else
          s,
    ];
    _persist();
  }

  /// 標記完成
  void markDone(int slotIndex) {
    state = [
      for (final s in state)
        if (s.index == slotIndex) s.copyWith(done: true) else s,
    ];
    _persist();
  }

  int get doneCount => state.where((s) => !s.archived && s.done).length;
  int get totalCount => state.where((s) => !s.archived).length;
  double get progress => totalCount == 0 ? 0 : doneCount / totalCount;

  /// 下一個未完成的 slot
  ShenbSlot? get nextIncomplete {
    try {
      return state.firstWhere((s) => !s.archived && !s.done);
    } catch (_) {
      return null;
    }
  }

  /// 拖拉重新排序（只改陣列顯示順序，不改 index 編號）
  void reorderSlots(int oldIndex, int newIndex) {
    final list = [...state];
    if (newIndex > oldIndex) newIndex--;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = list;
    _persist();
  }

  /// 直接覆蓋 slot 清單（用於重排/刪除後重建 index）
  void replaceSlots(List<ShenbSlot> slots) {
    state = slots;
    _persist();
  }

  void setArchived(int slotIndex, bool archived) {
    state = [
      for (final s in state)
        if (s.index == slotIndex) s.copyWith(archived: archived) else s,
    ];
    _persist();
  }

  /// 新增自訂拍攝項目（index 接在現有最大值之後）
  void addSlot(String name) {
    final nextIndex = state.isEmpty
        ? 1
        : state.map((s) => s.index).reduce((a, b) => a > b ? a : b) + 1;
    state = [...state, ShenbSlot(index: nextIndex, name: name)];
    _persist();
  }

  void setPhotoCount(int slotIndex, int photoCount) {
    state = [
      for (final s in state)
        if (s.index == slotIndex)
          s.copyWith(photoCount: photoCount, done: photoCount > 0)
        else
          s,
    ];
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(state.map((s) => s.toMap()).toList());
      await prefs.setString(_persistKey, raw);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_persistKey);
      if (raw == null || raw.isEmpty) return;
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => ShenbSlot.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (list.isNotEmpty) {
        state = list;
      }
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

class ShenbPhotoRecord {
  final String localPath;
  final String filename;
  final String takenAt;

  const ShenbPhotoRecord({
    required this.localPath,
    required this.filename,
    required this.takenAt,
  });

  Map<String, dynamic> toMap() => {
    'localPath': localPath,
    'filename': filename,
    'takenAt': takenAt,
  };

  factory ShenbPhotoRecord.fromMap(Map<String, dynamic> m) => ShenbPhotoRecord(
    localPath: m['localPath'] as String? ?? '',
    filename: m['filename'] as String? ?? '',
    takenAt: m['takenAt'] as String? ?? '',
  );
}

final shenbPhotosProvider =
    StateNotifierProvider.family<
      ShenbPhotosNotifier,
      Map<int, List<ShenbPhotoRecord>>,
      String
    >((ref, caseId) => ShenbPhotosNotifier(caseId));

class ShenbPhotosNotifier
    extends StateNotifier<Map<int, List<ShenbPhotoRecord>>> {
  final String caseId;
  String get _persistKey => 'shenb_photos_v1_$caseId';

  ShenbPhotosNotifier(this.caseId) : super({}) {
    _loadPersisted();
  }

  List<ShenbPhotoRecord> photosFor(int slotIndex) =>
      state[slotIndex] ?? const [];

  void addPhoto({
    required int slotIndex,
    required String localPath,
    required String filename,
  }) {
    final current = state[slotIndex] ?? const <ShenbPhotoRecord>[];
    final updated = [
      ...current,
      ShenbPhotoRecord(
        localPath: localPath,
        filename: filename,
        takenAt: DateTime.now().toIso8601String(),
      ),
    ];
    state = {...state, slotIndex: updated};
    _persist();
  }

  void renameSlotFilenames({
    required int slotIndex,
    required String newSlotName,
  }) {
    final current = state[slotIndex] ?? const <ShenbPhotoRecord>[];
    if (current.isEmpty) return;
    final baseFilename = buildShenbFilename(slotIndex, newSlotName);
    final rebuilt = current.asMap().entries.map((e) {
      final photoNumber = e.key + 1;
      final capturedAt = DateTime.tryParse(e.value.takenAt);
      final filename = photoNumber == 1
          ? baseFilename
          : buildShenbMultiFilename(
              baseFilename,
              newSlotName,
              photoNumber - 1,
              capturedAt: capturedAt,
            );
      return ShenbPhotoRecord(
        localPath: e.value.localPath,
        filename: filename,
        takenAt: e.value.takenAt,
      );
    }).toList();
    state = {...state, slotIndex: rebuilt};
    _persist();
  }

  void removePhotoAt({
    required int slotIndex,
    required int index,
    required String slotName,
  }) {
    final current = state[slotIndex] ?? const <ShenbPhotoRecord>[];
    if (index < 0 || index >= current.length) return;
    final updated = [...current]..removeAt(index);
    final baseFilename = buildShenbFilename(slotIndex, slotName);
    final rebuilt = updated.asMap().entries.map((e) {
      final photoNumber = e.key + 1;
      final capturedAt = DateTime.tryParse(e.value.takenAt);
      final filename = photoNumber == 1
          ? baseFilename
          : buildShenbMultiFilename(
              baseFilename,
              slotName,
              photoNumber - 1,
              capturedAt: capturedAt,
            );
      return ShenbPhotoRecord(
        localPath: e.value.localPath,
        filename: filename,
        takenAt: e.value.takenAt,
      );
    }).toList();
    if (rebuilt.isEmpty) {
      final next = {...state}..remove(slotIndex);
      state = next;
    } else {
      state = {...state, slotIndex: rebuilt};
    }
    _persist();
  }

  /// 直接覆蓋所有照片 map（用於重排/刪除後依新 index 重建）
  void replaceAll(Map<int, List<ShenbPhotoRecord>> next) {
    state = next;
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, List<Map<String, dynamic>>>{};
      state.forEach((key, value) {
        payload[key.toString()] = value.map((e) => e.toMap()).toList();
      });
      await prefs.setString(_persistKey, jsonEncode(payload));
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_persistKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final loaded = <int, List<ShenbPhotoRecord>>{};
      decoded.forEach((k, v) {
        final index = int.tryParse(k);
        if (index == null || v is! List) return;
        loaded[index] = v
            .map(
              (e) =>
                  ShenbPhotoRecord.fromMap(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
      });
      state = loaded;
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}
