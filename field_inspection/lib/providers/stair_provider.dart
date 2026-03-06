// Phase 1 — 樓梯 providers
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/stair_model.dart';

final stairsProvider =
    StateNotifierProvider.family<StairsNotifier, List<Stair>, String>(
      (ref, caseId) => StairsNotifier(caseId),
    );

class StairsNotifier extends StateNotifier<List<Stair>> {
  final String caseId;
  String get _persistKey => 'stairs_v1_$caseId';

  StairsNotifier(this.caseId) : super([]) {
    _loadPersisted();
  }

  void addStair(Stair stair) {
    state = [...state, stair];
    _persist();
  }

  void removeStair(String name) {
    state = state.where((s) => s.name != name).toList();
    _persist();
  }

  void renameStair(String oldName, String newName) {
    final oldTrim = oldName.trim();
    final newTrim = newName.trim();
    if (oldTrim.isEmpty || newTrim.isEmpty || oldTrim == newTrim) return;
    if (state.any((s) => s.name == newTrim && s.name != oldTrim)) return;
    state = [
      for (final s in state)
        if (s.name == oldTrim) s.copyWith(name: newTrim) else s,
    ];
    _persist();
  }

  void updateStair(Stair updated) {
    state = [for (final s in state) s.name == updated.name ? updated : s];
    _persist();
  }

  void markFloorDone(String stairName, String floor) {
    state = [
      for (final s in state)
        if (s.name == stairName)
          s.copyWith(floorsDone: {...s.floorsDone, floor: true})
        else
          s,
    ];
    _persist();
  }

  void markFloorUndone(String stairName, String floor) {
    state = [
      for (final s in state)
        if (s.name == stairName)
          s.copyWith(floorsDone: {...s.floorsDone, floor: false})
        else
          s,
    ];
    _persist();
  }

  /// 新增自訂名稱樓層（加入 extraFloors）
  void addCustomFloor(String stairName, String floorName) {
    state = [
      for (final s in state)
        if (s.name == stairName)
          s.copyWith(extraFloors: [...s.extraFloors, floorName])
        else
          s,
    ];
    _persist();
  }

  int get totalFloors => state.fold(0, (sum, s) => sum + s.totalFloors);
  int get doneFloors => state.fold(0, (sum, s) => sum + s.doneCount);
  double get progress => totalFloors == 0 ? 0 : doneFloors / totalFloors;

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
          .map((e) => Stair.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (list.isNotEmpty) {
        state = list;
      }
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

class StairPhotoRecord {
  final String localPath;
  final String filename;
  final String takenAt;

  const StairPhotoRecord({
    required this.localPath,
    required this.filename,
    required this.takenAt,
  });

  Map<String, dynamic> toMap() => {
    'localPath': localPath,
    'filename': filename,
    'takenAt': takenAt,
  };

  factory StairPhotoRecord.fromMap(Map<String, dynamic> m) => StairPhotoRecord(
    localPath: m['localPath'] as String? ?? '',
    filename: m['filename'] as String? ?? '',
    takenAt: m['takenAt'] as String? ?? '',
  );
}

final stairPhotosProvider =
    StateNotifierProvider.family<
      StairPhotosNotifier,
      Map<String, List<StairPhotoRecord>>,
      String
    >((ref, caseId) => StairPhotosNotifier(caseId));

class StairPhotosNotifier
    extends StateNotifier<Map<String, List<StairPhotoRecord>>> {
  final String caseId;
  String get _persistKey => 'stair_photos_v1_$caseId';

  StairPhotosNotifier(this.caseId) : super({}) {
    _loadPersisted();
  }

  List<StairPhotoRecord> photosFor(String stairName, String floor) =>
      state['$stairName/$floor'] ?? const [];

  void addPhoto({
    required String stairName,
    required String floor,
    required String localPath,
    required String filename,
  }) {
    final key = '$stairName/$floor';
    final current = state[key] ?? const <StairPhotoRecord>[];
    final updated = [
      ...current,
      StairPhotoRecord(
        localPath: localPath,
        filename: filename,
        takenAt: DateTime.now().toIso8601String(),
      ),
    ];
    state = {...state, key: updated};
    _persist();
  }

  void removePhotoAt({
    required String stairName,
    required String floor,
    required int index,
    required String baseFilename,
  }) {
    final key = '$stairName/$floor';
    final current = state[key] ?? const <StairPhotoRecord>[];
    if (index < 0 || index >= current.length) return;
    final updated = [...current]..removeAt(index);
    final rebuilt = updated.asMap().entries.map((e) {
      final photoNumber = e.key + 1;
      final filename = photoNumber == 1
          ? baseFilename
          : baseFilename.replaceFirst('.JPG', '_$photoNumber.JPG');
      return StairPhotoRecord(
        localPath: e.value.localPath,
        filename: filename,
        takenAt: e.value.takenAt,
      );
    }).toList();
    if (rebuilt.isEmpty) {
      final next = {...state}..remove(key);
      state = next;
    } else {
      state = {...state, key: rebuilt};
    }
    _persist();
  }

  void renameStair(String oldName, String newName) {
    final oldTrim = oldName.trim();
    final newTrim = newName.trim();
    if (oldTrim.isEmpty || newTrim.isEmpty || oldTrim == newTrim) return;
    final next = <String, List<StairPhotoRecord>>{};
    state.forEach((key, value) {
      final slash = key.indexOf('/');
      if (slash <= 0) {
        next[key] = value;
        return;
      }
      final stair = key.substring(0, slash);
      final floor = key.substring(slash + 1);
      if (stair != oldTrim) {
        next[key] = value;
        return;
      }
      final newKey = '$newTrim/$floor';
      next[newKey] = [
        ...(next[newKey] ?? const <StairPhotoRecord>[]),
        ...value,
      ];
    });
    state = next;
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, List<Map<String, dynamic>>>{};
      state.forEach((key, value) {
        payload[key] = value.map((e) => e.toMap()).toList();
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
      final loaded = <String, List<StairPhotoRecord>>{};
      decoded.forEach((k, v) {
        if (v is! List) return;
        loaded[k] = v
            .map(
              (e) =>
                  StairPhotoRecord.fromMap(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
      });
      state = loaded;
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

/// 目前展開中的樓梯面板
final activeStairFloorProvider = StateProvider.family<String?, String>(
  (ref, caseId) => null,
);

/// 目前選取的樓梯名稱
final selectedStairProvider = StateProvider.family<String?, String>(
  (ref, caseId) => null,
);
