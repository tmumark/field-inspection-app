// Phase 1 — File naming utilities (CLAUDE.md §7 + defect-module-guide.md §4)

/// 樓層顯示格式
/// '2'  → '2F'
/// 'B1' → 'B1F'
/// 'R'  → 'RF'  (頂樓特例)
/// ''   → ''
String floorDisplay(String raw) {
  if (raw.isEmpty) return '';
  final trimmed = raw.trim().toUpperCase();
  if (trimmed == 'R') return 'RF'; // 頂樓特例
  if (trimmed.startsWith('B')) {
    // 已是地下表示，直接加 F
    if (trimmed.endsWith('F')) return trimmed;
    return '${trimmed}F';
  }
  // 地上樓層
  if (trimmed.endsWith('F')) return trimmed;
  return '${trimmed}F';
}

/// 樓層加減
/// ('3', +1) → '4'
/// ('1', -1) → 'B1'   ← 跳過 0
/// ('B1', -1) → 'B2'
/// ('B1', +1) → '1'
String adjFloor(String current, int delta) {
  if (current.isEmpty) {
    return delta > 0 ? '1' : 'B1';
  }

  final trimmed = current.trim().toUpperCase();

  if (trimmed.startsWith('B')) {
    // 地下樓層：'B1', 'B2', ...
    final numStr = trimmed.substring(1).replaceAll('F', '');
    final num = int.tryParse(numStr) ?? 1;
    final newNum = num - delta; // 地下：delta=+1 → 往地面方向（數字減小）
    if (newNum <= 0) {
      // 跨越 0 → 地上 1
      return '1';
    }
    return 'B$newNum';
  } else {
    // 地上樓層：'1', '2', ...
    final numStr = trimmed.replaceAll('F', '');
    final num = int.tryParse(numStr) ?? 1;
    final newNum = num + delta;
    if (newNum <= 0) {
      // 跨越 0 → 地下 1
      return 'B1';
    }
    return '$newNum';
  }
}

/// 申報 第1張：`U2_{index}{name}_{index}.JPG`
/// 例：index=2, name='避難層出入口' → 'U2_2避難層出入口_2.JPG'
String buildShenbFilename(int slotIndex, String slotName) {
  return 'U2_$slotIndex${slotName}_$slotIndex.JPG';
}

/// 轉成民國年：2025 -> 114, 2026 -> 115
int rocYear(DateTime time) => time.year - 1911;

String _stripJpgExtension(String filename) {
  if (filename.toUpperCase().endsWith('.JPG')) {
    return filename.substring(0, filename.length - 4);
  }
  return filename;
}

/// 多資料夾首張重複：`{民國年}多_{原主檔名}.JPG`
/// 例：base='U2_2避難層出入口_2.JPG' -> '114多_U2_2避難層出入口_2.JPG'
String buildYearPrefixedBaseFilename(
  String baseFilename, {
  DateTime? capturedAt,
}) {
  final year = rocYear(capturedAt ?? DateTime.now());
  final baseNoExt = _stripJpgExtension(baseFilename);
  return '$year多_$baseNoExt.JPG';
}

/// 多資料夾後續重複：`{民國年}多_{名稱}{序號}.JPG`（序號從 2 開始）
/// 例：name='避難層出入口', counter=2 -> '114多_避難層出入口2.JPG'
String buildYearPrefixedCounterFilename(
  String name,
  int counter, {
  DateTime? capturedAt,
}) {
  final year = rocYear(capturedAt ?? DateTime.now());
  final safeCounter = counter <= 1 ? 2 : counter;
  return '$year多_${name.trim()}$safeCounter.JPG';
}

/// 申報多張：
/// 第2拍：`{民國年}多_{主檔名}.JPG`
/// 第3拍起：`{民國年}多_{子項名稱}{2..n}.JPG`
String buildShenbMultiFilename(
  String baseFilename,
  String slotName,
  int duplicateIndex, {
  DateTime? capturedAt,
}) {
  if (duplicateIndex <= 1) {
    return buildYearPrefixedBaseFilename(baseFilename, capturedAt: capturedAt);
  }
  return buildYearPrefixedCounterFilename(
    slotName,
    duplicateIndex,
    capturedAt: capturedAt,
  );
}

/// AR 多張命名規則（同申報）
String buildArMultiFilename(
  String baseFilename,
  String label,
  int duplicateIndex, {
  DateTime? capturedAt,
}) {
  if (duplicateIndex <= 1) {
    return buildYearPrefixedBaseFilename(baseFilename, capturedAt: capturedAt);
  }
  return buildYearPrefixedCounterFilename(
    label,
    duplicateIndex,
    capturedAt: capturedAt,
  );
}

/// 樓梯多張命名規則（同申報）
String buildStairMultiFilename(
  String baseFilename,
  String floorLabel,
  int duplicateIndex, {
  DateTime? capturedAt,
}) {
  if (duplicateIndex <= 1) {
    return buildYearPrefixedBaseFilename(baseFilename, capturedAt: capturedAt);
  }
  return buildYearPrefixedCounterFilename(
    floorLabel,
    duplicateIndex,
    capturedAt: capturedAt,
  );
}

/// AR：`{slotId}_{label}.JPG`
/// 例：slotId='U91', label='進出口一' → 'U91_進出口一.JPG'
String buildArFilename(String slotId, String label) {
  return '${slotId}_$label.JPG';
}

/// 樓梯：`[{building}_]{floor}.JPG`（放在 `樓梯/{name}/` 下）
String buildStairFilename(String floorRaw, {String? building}) {
  final f = floorDisplay(floorRaw);
  if (f.isEmpty) return '.JPG';
  final b = building?.trim() ?? '';
  if (b.isNotEmpty) return '${b}_$f.JPG';
  return '$f.JPG';
}

/// 樓梯資料夾路徑：`樓梯/{name}/` 或 `樓梯/{building}_{name}/`
String buildStairFolderPath(String stairName, {String? building}) {
  final b = building?.trim() ?? '';
  if (b.isNotEmpty) return '樓梯/${b}_$stairName/';
  return '樓梯/$stairName/';
}

/// 缺失：`{padded_index}[_{building}][_{floor}][_{space}].JPG`
/// 例：buildDefectFilename(3, '門弓器損壞', '2', '西側', building: 'A棟')
///     → '03_A棟_2F_西側.JPG'
///     buildDefectFilename(2, '損壞', '1', '')
///     → '02_1F.JPG'
/// floor 傳入 raw（'2', 'B1'），此函式自動 floorDisplay
String buildDefectFilename(
  int index,
  String subCategory,
  String? floorRaw,
  String? space, {
  String? building,
}) {
  // subCategory is retained for backward-compatible callsites.
  final padded = index.toString().padLeft(2, '0');
  final parts = <String>[padded];
  final buildingStr = (building != null && building.trim().isNotEmpty)
      ? building.trim()
      : '';
  final floorStr = (floorRaw != null && floorRaw.isNotEmpty)
      ? floorDisplay(floorRaw)
      : '';
  if (buildingStr.isNotEmpty) parts.add(buildingStr);
  if (floorStr.isNotEmpty) parts.add(floorStr);
  if (space != null && space.isNotEmpty) parts.add(space);
  return '${parts.join('_')}.JPG';
}

/// 缺失完整路徑：`缺失/{category}/{filename}`
/// 例：buildDefectPath('防火門', 3, '門弓器損壞', '2', '西側')
///     → '缺失/防火門/03_門弓器損壞_2F_西側.JPG'
String buildDefectPath(
  String category,
  int index,
  String subCategory,
  String? floorRaw,
  String? space, {
  String? building,
}) {
  return '缺失/$category/${buildDefectFilename(index, subCategory, floorRaw, space, building: building)}';
}

/// 缺失資料夾路徑：`缺失/{category}/`
String buildDefectFolderPath(String category) {
  if (category.isEmpty) return '缺失/';
  return '缺失/$category/';
}
