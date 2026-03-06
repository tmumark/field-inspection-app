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
/// 例：index=1, name='外觀' → 'U2_1外觀_1.JPG'
String buildShenbFilename(int slotIndex, String slotName, int photoNumber) {
  return 'U2_$slotIndex${slotName}_$photoNumber.JPG';
}

/// 申報 多張（第2張起）：`多_{name}.JPG`
/// 若同一名稱有多張，呼叫端需自行加序號（如 '多_外觀1.JPG'）
String buildShenbMultiFilename(String slotName, int multiIndex) {
  if (multiIndex <= 1) {
    return '多_$slotName.JPG';
  }
  return '多_$slotName${multiIndex - 1}.JPG';
}

/// AR：`{slotId}{label}.JPG`
/// 例：slotId='U91', label='進出口一' → 'U91進出口一.JPG'
String buildArFilename(String slotId, String label) {
  return '$slotId$label.JPG';
}

/// 樓梯：`{floor}.JPG`（放在 `樓梯/{name}/` 下）
String buildStairFilename(String floorRaw) {
  final f = floorDisplay(floorRaw);
  if (f.isEmpty) return '.JPG';
  return '$f.JPG';
}

/// 樓梯資料夾路徑：`樓梯/{name}/`
String buildStairFolderPath(String stairName) {
  return '樓梯/$stairName/';
}

/// 缺失：`{padded_index}_{subCategory}[_{building}][_{floor}][_{space}].JPG`
/// 例：buildDefectFilename(3, '門弓器損壞', '2', '西側') → '03_門弓器損壞_2F_西側.JPG'
///     buildDefectFilename(1, '損壞', null, null)        → '01_損壞.JPG'
///     buildDefectFilename(2, '損壞', '1', '')           → '02_損壞_1F.JPG'
/// floor 傳入 raw（'2', 'B1'），此函式自動 floorDisplay
String buildDefectFilename(
  int index,
  String subCategory,
  String? floorRaw,
  String? space, {
  String? building,
}) {
  final padded = index.toString().padLeft(2, '0');
  final parts = <String>[padded, subCategory];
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
