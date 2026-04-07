// Phase 1 — 樓梯 providers
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/utils/file_naming.dart';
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

  bool _isMatch(Stair stair, String name, String building) {
    return stair.name == name && stair.buildingValue == building.trim();
  }

  void addStair(Stair stair) {
    state = [...state, stair];
    _persist();
  }

  void removeStair(String name, {String building = ''}) {
    state = state.where((s) => !_isMatch(s, name, building)).toList();
    _persist();
  }

  void renameStair(String oldName, String newName, {String building = ''}) {
    final oldTrim = oldName.trim();
    final newTrim = newName.trim();
    final buildingTrim = building.trim();
    if (oldTrim.isEmpty || newTrim.isEmpty || oldTrim == newTrim) return;
    if (state.any(
      (s) => s.name == newTrim && s.buildingValue == buildingTrim,
    )) {
      return;
    }
    state = [
      for (final s in state)
        if (_isMatch(s, oldTrim, buildingTrim))
          s.copyWith(name: newTrim)
        else
          s,
    ];
    _persist();
  }

  void updateStair(Stair updated) {
    state = [
      for (final s in state)
        if (_isMatch(s, updated.name, updated.buildingValue)) updated else s,
    ];
    _persist();
  }

  void editStair({
    required String oldName,
    String oldBuilding = '',
    required Stair updated,
  }) {
    final oldTrim = oldName.trim();
    final oldBuildingTrim = oldBuilding.trim();
    if (oldTrim.isEmpty) return;
    final idx = state.indexWhere((s) => _isMatch(s, oldTrim, oldBuildingTrim));
    if (idx < 0) return;
    final duplicated = state.any(
      (s) =>
          s.name == updated.name &&
          s.buildingValue == updated.buildingValue &&
          !(s.name == oldTrim && s.buildingValue == oldBuildingTrim),
    );
    if (duplicated) return;
    final next = [...state];
    next[idx] = updated;
    state = next;
    _persist();
  }

  void markFloorDone(String stairName, String floor, {String building = ''}) {
    state = [
      for (final s in state)
        if (_isMatch(s, stairName, building))
          s.copyWith(floorsDone: {...s.floorsDone, floor: true})
        else
          s,
    ];
    _persist();
  }

  void markFloorUndone(String stairName, String floor, {String building = ''}) {
    state = [
      for (final s in state)
        if (_isMatch(s, stairName, building))
          s.copyWith(floorsDone: {...s.floorsDone, floor: false})
        else
          s,
    ];
    _persist();
  }

  /// 新增自訂名稱樓層（加入 extraFloors）
  void addCustomFloor(
    String stairName,
    String floorName, {
    String building = '',
  }) {
    state = [
      for (final s in state)
        if (_isMatch(s, stairName, building))
          s.copyWith(extraFloors: [...s.extraFloors, floorName])
        else
          s,
    ];
    _persist();
  }

  void duplicateBuildingStructure({
    required String sourceBuilding,
    required String targetBuilding,
  }) {
    final src = sourceBuilding.trim();
    final dst = targetBuilding.trim();
    if (src.isEmpty || dst.isEmpty || src == dst) return;
    final sourceStairs = state.where((s) => s.buildingValue == src).toList();
    if (sourceStairs.isEmpty) return;

    final existingNames = state
        .where((s) => s.buildingValue == dst)
        .map((s) => s.name)
        .toSet();
    final generated = <Stair>[];

    for (final stair in sourceStairs) {
      var name = stair.name;
      if (existingNames.contains(name)) {
        var n = 2;
        var candidate = '${name}_$n';
        while (existingNames.contains(candidate)) {
          n++;
          candidate = '${name}_$n';
        }
        name = candidate;
      }
      existingNames.add(name);
      generated.add(
        Stair(
          name: name,
          building: dst,
          top: stair.top,
          bottom: stair.bottom,
          extraFloors: [...stair.extraFloors],
          floorsDone: const {},
        ),
      );
    }

    state = [...state, ...generated];
    _persist();
  }

  void replaceAll(List<Stair> stairs) {
    state = [...stairs];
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

  String _photoKey(String stairName, String floor, {String building = ''}) =>
      '${building.trim()}||$stairName/$floor';

  List<StairPhotoRecord> photosFor(
    String stairName,
    String floor, {
    String building = '',
  }) {
    final key = _photoKey(stairName, floor, building: building);
    final records = state[key];
    if (records != null) return records;
    if (building.trim().isEmpty) {
      // Backward compatibility with legacy keys (no building prefix)
      return state['$stairName/$floor'] ?? const [];
    }
    return const [];
  }

  void addPhoto({
    required String stairName,
    required String floor,
    String building = '',
    required String localPath,
    required String filename,
  }) {
    final key = _photoKey(stairName, floor, building: building);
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
    String building = '',
    required int index,
    required String baseFilename,
  }) {
    final key = _photoKey(stairName, floor, building: building);
    final current = photosFor(stairName, floor, building: building);
    if (index < 0 || index >= current.length) return;
    final updated = [...current]..removeAt(index);
    final rebuilt = updated.asMap().entries.map((e) {
      final photoNumber = e.key + 1;
      final capturedAt = DateTime.tryParse(e.value.takenAt);
      final filename = photoNumber == 1
          ? baseFilename
          : buildStairMultiFilename(
              baseFilename,
              floorDisplay(floor),
              photoNumber - 1,
              capturedAt: capturedAt,
            );
      return StairPhotoRecord(
        localPath: e.value.localPath,
        filename: filename,
        takenAt: e.value.takenAt,
      );
    }).toList();
    if (rebuilt.isEmpty) {
      final next = {...state}..remove(key);
      if (building.trim().isEmpty) {
        next.remove('$stairName/$floor');
      }
      state = next;
    } else {
      state = {...state, key: rebuilt};
    }
    _persist();
  }

  void renameStair(String oldName, String newName, {String building = ''}) {
    moveStair(
      oldName: oldName,
      newName: newName,
      oldBuilding: building,
      newBuilding: building,
    );
  }

  void moveStair({
    required String oldName,
    required String newName,
    String oldBuilding = '',
    String? newBuilding,
  }) {
    final oldTrim = oldName.trim();
    final newTrim = newName.trim();
    final oldBuildingTrim = oldBuilding.trim();
    final newBuildingTrim = (newBuilding ?? oldBuilding).trim();
    if (oldTrim.isEmpty || newTrim.isEmpty) return;

    final next = <String, List<StairPhotoRecord>>{};
    state.forEach((key, value) {
      final sep = key.indexOf('||');
      if (sep < 0) {
        // Legacy key: "{stair}/{floor}" => only belongs to empty-building stair.
        final slash = key.indexOf('/');
        if (oldBuildingTrim.isNotEmpty || slash <= 0) {
          next[key] = value;
          return;
        }
        final stair = key.substring(0, slash);
        final floor = key.substring(slash + 1);
        if (stair != oldTrim) {
          next[key] = value;
          return;
        }
        final newKey = _photoKey(newTrim, floor, building: newBuildingTrim);
        next[newKey] = [
          ...(next[newKey] ?? const <StairPhotoRecord>[]),
          ...value,
        ];
        return;
      }

      final buildingPart = key.substring(0, sep);
      final tail = key.substring(sep + 2);
      final slash = tail.indexOf('/');
      if (slash <= 0) {
        next[key] = value;
        return;
      }
      final stair = tail.substring(0, slash);
      final floor = tail.substring(slash + 1);
      if (buildingPart != oldBuildingTrim || stair != oldTrim) {
        next[key] = value;
        return;
      }
      final newKey = _photoKey(newTrim, floor, building: newBuildingTrim);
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

/// 目前選取的樓梯（格式："building||name"）
final selectedStairProvider = StateProvider.family<String?, String>(
  (ref, caseId) => null,
);

/// 臨時切換到樓梯拍攝時，希望直接打開的樓層（display format，例如 "2F"）
final pendingStairFloorProvider = StateProvider.family<String?, String>(
  (ref, caseId) => null,
);

/// 樓梯目前切換中的棟別（空字串 = 不分棟）
final currentStairBuildingProvider =
    StateNotifierProvider.family<CurrentStairBuildingNotifier, String, String>(
      (ref, caseId) => CurrentStairBuildingNotifier(caseId),
    );

class CurrentStairBuildingNotifier extends StateNotifier<String> {
  final String caseId;
  String get _persistKey => 'stair_current_building_v1_$caseId';
  bool _skipHydrate = false;

  CurrentStairBuildingNotifier(this.caseId) : super('') {
    _loadPersisted();
  }

  void setBuilding(String building) {
    _skipHydrate = true;
    state = building.trim();
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_persistKey, state);
    } catch (_) {}
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_skipHydrate) return;
      state = prefs.getString(_persistKey) ?? '';
    } catch (_) {}
  }
}

/// 樓梯棟別切換列（僅儲存自訂棟別）
final stairBuildingTabsProvider =
    StateNotifierProvider.family<
      StairBuildingTabsNotifier,
      List<String>,
      String
    >((ref, caseId) => StairBuildingTabsNotifier(caseId));

class StairBuildingTabsNotifier extends StateNotifier<List<String>> {
  final String caseId;
  String get _persistKey => 'stair_building_tabs_v1_$caseId';
  bool _skipHydrate = false;

  StairBuildingTabsNotifier(this.caseId) : super([]) {
    _loadPersisted();
  }

  void addBuilding(String building) {
    final value = building.trim();
    if (value.isEmpty || value == '不分棟') return;
    _skipHydrate = true;
    if (!state.contains(value)) {
      state = [...state, value];
      _persist();
    }
  }

  void removeBuilding(String building) {
    final value = building.trim();
    if (value.isEmpty) return;
    _skipHydrate = true;
    state = state.where((b) => b != value).toList();
    _persist();
  }

  void setBuildings(List<String> buildings) {
    _skipHydrate = true;
    final next = <String>[];
    for (final raw in buildings) {
      final value = raw.trim();
      if (value.isEmpty || value == '不分棟' || next.contains(value)) continue;
      next.add(value);
    }
    state = next;
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_persistKey, state);
    } catch (_) {}
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_skipHydrate) return;
      state = prefs.getStringList(_persistKey) ?? const [];
    } catch (_) {}
  }
}
