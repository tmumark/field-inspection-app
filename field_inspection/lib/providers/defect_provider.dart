// Phase 1 — 缺失 providers (defect-module-guide.md §5)
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/defect_photo.dart';

final defectPhotosProvider =
    StateNotifierProvider.family<
      DefectPhotosNotifier,
      List<DefectPhoto>,
      String
    >((ref, caseId) => DefectPhotosNotifier(caseId));

class DefectPhotosNotifier extends StateNotifier<List<DefectPhoto>> {
  final String caseId;
  String get _persistKey => 'defect_photos_v1_$caseId';
  bool _skipHydrate = false;

  DefectPhotosNotifier(this.caseId) : super([]) {
    _loadPersisted();
  }

  void addPhoto(DefectPhoto photo) {
    _skipHydrate = true;
    state = [...state, photo];
    _persist();
  }

  void updatePhoto(DefectPhoto updated) {
    _skipHydrate = true;
    state = [
      for (final p in state) p.filename == updated.filename ? updated : p,
    ];
    _persist();
  }

  void markUploaded(String filename, String uploadedUrl) {
    _skipHydrate = true;
    state = [
      for (final p in state)
        if (p.filename == filename) p.copyWith(uploadedUrl: uploadedUrl) else p,
    ];
    _persist();
  }

  /// 編輯模式：同時更新 floor、space、description、filename（defect-module-guide.md §10.4）
  void updatePhotoAll(
    String oldFilename,
    String newFilename, {
    int? newIndex,
    String? newCategory,
    String? newSubCategory,
    String? newBuilding,
    String? newStair,
    String? newFloor,
    String? newSpace,
    String? newDescription,
    String? newUploadedUrl,
    bool clearUploadedUrl = false,
  }) {
    _skipHydrate = true;
    state = [
      for (final p in state)
        if (p.filename == oldFilename)
          DefectPhoto(
            index: newIndex ?? p.index,
            category: newCategory ?? p.category,
            subCategory: newSubCategory ?? p.subCategory,
            building: newBuilding,
            stair: newStair,
            floor: newFloor,
            space: newSpace,
            description: newDescription,
            filename: newFilename,
            uri: p.uri,
            uploadedUrl: clearUploadedUrl
                ? null
                : (newUploadedUrl ?? p.uploadedUrl),
            gpsLat: p.gpsLat,
            gpsLng: p.gpsLng,
          )
        else
          p,
    ];
    _persist();
  }

  /// 以 filename 為 key 刪除照片（filename 在同一案件內唯一）
  void removePhoto(String filename) {
    _skipHydrate = true;
    state = state.where((p) => p.filename != filename).toList();
    _persist();
  }

  /// 重拍：替換同一筆缺失照片的本機路徑，並清空 uploadedUrl 以觸發重傳
  void replacePhotoUri(String filename, String newUri) {
    _skipHydrate = true;
    state = [
      for (final p in state)
        if (p.filename == filename)
          DefectPhoto(
            index: p.index,
            category: p.category,
            subCategory: p.subCategory,
            building: p.building,
            stair: p.stair,
            floor: p.floor,
            space: p.space,
            description: p.description,
            filename: p.filename,
            uri: newUri,
            uploadedUrl: null,
            gpsLat: p.gpsLat,
            gpsLng: p.gpsLng,
          )
        else
          p,
    ];
    _persist();
  }

  /// 該類別下一張的流水號（defect-module-guide.md §5 nextIndex）
  int nextIndexForCategory(String category) {
    final catPhotos = state.where((p) => p.category == category).toList();
    if (catPhotos.isEmpty) return 1;
    return catPhotos.map((p) => p.index).reduce((a, b) => a > b ? a : b) + 1;
  }

  int get totalCount => state.length;
  int get uploadedCount => state.where((p) => p.isUploaded).length;
  double get progress => totalCount == 0 ? 0 : uploadedCount / totalCount;

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(state.map((p) => p.toMap()).toList());
      await prefs.setString(_persistKey, raw);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_persistKey);
      if (raw == null || raw.isEmpty || _skipHydrate) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      if (_skipHydrate) return;
      state = decoded
          .map((e) => DefectPhoto.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

/// 最近使用的空間（最多 5 個）
final recentSpacesProvider =
    StateNotifierProvider.family<RecentSpacesNotifier, List<String>, String>(
      (ref, caseId) => RecentSpacesNotifier(caseId),
    );

class RecentSpacesNotifier extends StateNotifier<List<String>> {
  final String caseId;
  String get _persistKey => 'defect_recent_spaces_v1_$caseId';
  bool _skipHydrate = false;

  RecentSpacesNotifier(this.caseId) : super([]) {
    _loadPersisted();
  }

  void addSpace(String space) {
    if (space.isEmpty) return;
    _skipHydrate = true;
    // 去重，新的排前面，上限 5 個（defect-module-guide.md §12）
    final updated = [space, ...state.where((s) => s != space)];
    state = updated.take(5).toList();
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_persistKey, state);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_skipHydrate) return;
      final loaded = prefs.getStringList(_persistKey) ?? const <String>[];
      if (_skipHydrate || loaded.isEmpty) return;
      state = loaded.take(5).toList();
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

/// 最近使用的棟別（最多 5 個）
final recentBuildingsProvider =
    StateNotifierProvider.family<RecentBuildingsNotifier, List<String>, String>(
      (ref, caseId) => RecentBuildingsNotifier(caseId),
    );

class RecentBuildingsNotifier extends StateNotifier<List<String>> {
  final String caseId;
  String get _persistKey => 'defect_recent_buildings_v1_$caseId';
  bool _skipHydrate = false;

  RecentBuildingsNotifier(this.caseId) : super([]) {
    _loadPersisted();
  }

  void addBuilding(String building) {
    final value = building.trim();
    if (value.isEmpty) return;
    _skipHydrate = true;
    final updated = [value, ...state.where((s) => s != value)];
    state = updated.take(5).toList();
    _persist();
  }

  void removeBuilding(String building) {
    final value = building.trim();
    if (value.isEmpty) return;
    _skipHydrate = true;
    state = state.where((s) => s != value).toList();
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_persistKey, state);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_skipHydrate) return;
      final loaded = prefs.getStringList(_persistKey) ?? const <String>[];
      if (_skipHydrate || loaded.isEmpty) return;
      state = loaded.take(5).toList();
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

/// 缺失 SPACE 常用 PIN（可動態新增，可手動編輯）
final pinnedSpacesProvider =
    StateNotifierProvider.family<PinnedSpacesNotifier, List<String>, String>(
      (ref, caseId) => PinnedSpacesNotifier(caseId),
    );

class PinnedSpacesNotifier extends StateNotifier<List<String>> {
  final String caseId;
  String get _persistKey => 'defect_pinned_spaces_v2_$caseId';
  bool _skipHydrate = false;

  static const _defaultPins = ['梯廳', '右側', '左側'];

  PinnedSpacesNotifier(this.caseId) : super(_defaultPins) {
    _loadPersisted();
  }

  void setPin(int index, String value) {
    if (index < 0) return;
    _skipHydrate = true;
    final updated = [...state];
    while (updated.length <= index) {
      updated.add('');
    }
    updated[index] = value.trim();
    state = updated;
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_persistKey, state);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_skipHydrate) return;
      final loaded = prefs.getStringList(_persistKey) ?? const <String>[];
      if (_skipHydrate) return;
      if (loaded.isEmpty) {
        state = [..._defaultPins];
        return;
      }
      state = [...loaded];
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

/// 目前樓層（跨 shot + 重開 app 保留）
final currentDefectFloorProvider =
    StateNotifierProvider.family<CurrentDefectFloorNotifier, String, String>(
      (ref, caseId) => CurrentDefectFloorNotifier(caseId),
    );

class CurrentDefectFloorNotifier extends StateNotifier<String> {
  final String caseId;
  String get _persistKey => 'defect_current_floor_v1_$caseId';
  bool _hasLocalWrite = false;

  CurrentDefectFloorNotifier(this.caseId) : super('1') {
    _loadPersisted();
  }

  void setFloor(String floor) {
    if (floor.isEmpty) return;
    _hasLocalWrite = true;
    state = floor;
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_persistKey, state);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasLocalWrite) return;
      final loaded = prefs.getString(_persistKey);
      if (loaded == null || loaded.isEmpty || _hasLocalWrite) return;
      state = loaded;
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

/// 目前棟別（跨 shot + 重開 app 保留）
final currentDefectBuildingProvider =
    StateNotifierProvider.family<CurrentDefectBuildingNotifier, String, String>(
      (ref, caseId) => CurrentDefectBuildingNotifier(caseId),
    );

class CurrentDefectBuildingNotifier extends StateNotifier<String> {
  final String caseId;
  String get _persistKey => 'defect_current_building_v1_$caseId';
  bool _hasLocalWrite = false;

  CurrentDefectBuildingNotifier(this.caseId) : super('') {
    _loadPersisted();
  }

  void setBuilding(String building) {
    _hasLocalWrite = true;
    state = building.trim();
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_persistKey, state);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasLocalWrite) return;
      final loaded = prefs.getString(_persistKey);
      if (loaded == null || _hasLocalWrite) return;
      state = loaded;
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

/// 缺失首頁「棟別切換列」的自訂棟別清單
final defectBuildingTabsProvider =
    StateNotifierProvider.family<
      DefectBuildingTabsNotifier,
      List<String>,
      String
    >((ref, caseId) => DefectBuildingTabsNotifier(caseId));

class DefectBuildingTabsNotifier extends StateNotifier<List<String>> {
  final String caseId;
  String get _persistKey => 'defect_building_tabs_v1_$caseId';
  bool _skipHydrate = false;

  DefectBuildingTabsNotifier(this.caseId) : super(const <String>[]) {
    _loadPersisted();
  }

  void addBuilding(String building) {
    final value = building.trim();
    if (value.isEmpty || value == '不分棟') return;
    _skipHydrate = true;
    state = [...state.where((s) => s != value), value];
    _persist();
  }

  void removeBuilding(String building) {
    final value = building.trim();
    if (value.isEmpty) return;
    _skipHydrate = true;
    state = state.where((s) => s != value).toList();
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_persistKey, state);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_skipHydrate) return;
      final loaded = prefs.getStringList(_persistKey) ?? const <String>[];
      if (_skipHydrate || loaded.isEmpty) return;
      state = loaded.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

/// 從缺失列表進入拍攝頁時，預先帶入的主類別名稱
final pendingDefectCategoryProvider = StateProvider<String?>((ref) => null);

/// 從缺失列表進入拍攝頁時，預先帶入的子類別名稱
final pendingDefectSubCategoryProvider = StateProvider<String?>((ref) => null);

class PendingDefectLocation {
  final String building;
  final String stair;
  final String floor;
  final String space;
  final String source;

  const PendingDefectLocation({
    this.building = '',
    this.stair = '',
    this.floor = '',
    this.space = '',
    this.source = '',
  });

  String get label {
    final parts = <String>[
      if (building.trim().isNotEmpty) building.trim(),
      if (stair.trim().isNotEmpty) stair.trim(),
      if (floor.trim().isNotEmpty) floor.trim(),
      if (space.trim().isNotEmpty) space.trim(),
    ];
    return parts.join(' / ');
  }
}

/// 從位置先行入口進入缺失拍攝時，預先帶入的位置 context。
final pendingDefectLocationProvider = StateProvider<PendingDefectLocation?>(
  (ref) => null,
);

/// 點縮圖進入 edit mode 時，帶入的 filename（defect-module-guide.md §10.5）
final pendingEditFilenameProvider = StateProvider<String?>((ref) => null);

/// 缺失列表目前展開的類別 id（跨頁保留，讓返回後仍顯示展開區）
final activeDefectCategoryIdProvider = StateProvider<String?>((ref) => null);

/// 從顯示格式轉回 raw input（供 LabelPanel edit mode 初始化）
/// '2F' → '2', 'B1F' → 'B1', 'RF' → 'R', '' → ''
String floorDisplayToRaw(String displayFloor) {
  if (displayFloor.isEmpty) return '';
  if (displayFloor == 'RF') return 'R';
  if (displayFloor.endsWith('F')) {
    return displayFloor.substring(0, displayFloor.length - 1);
  }
  return displayFloor;
}
