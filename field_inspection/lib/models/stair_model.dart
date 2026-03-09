// Phase 1 — 樓梯 model (CLAUDE.md §4)
import '../core/utils/file_naming.dart';

class Stair {
  final String name; // 外勤自由輸入，e.g. "A", "北梯"
  final String building; // 棟別（可空字串）
  final int top; // 最高層（正=地上，負=地下）
  final int bottom; // 最低層
  final Map<String, bool> floorsDone; // key = "3F" | "B1F"
  final List<String> extraFloors; // 臨時手動新增的樓層名稱（任意字串）

  const Stair({
    required this.name,
    this.building = '',
    required this.top,
    required this.bottom,
    this.floorsDone = const {},
    this.extraFloors = const [],
  });

  Stair copyWith({
    String? name,
    String? building,
    int? top,
    int? bottom,
    Map<String, bool>? floorsDone,
    List<String>? extraFloors,
  }) => Stair(
    name: name ?? this.name,
    building: building ?? this.building,
    top: top ?? this.top,
    bottom: bottom ?? this.bottom,
    floorsDone: floorsDone ?? this.floorsDone,
    extraFloors: extraFloors ?? this.extraFloors,
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'building': building,
    'top': top,
    'bottom': bottom,
    'floorsDone': floorsDone,
    'extraFloors': extraFloors,
  };

  factory Stair.fromMap(Map<String, dynamic> m) => Stair(
    name: m['name'] as String,
    building: m['building'] as String? ?? '',
    top: m['top'] as int,
    bottom: m['bottom'] as int,
    floorsDone:
        (m['floorsDone'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, v as bool),
        ) ??
        {},
    extraFloors:
        (m['extraFloors'] as List<dynamic>?)
            ?.map((e) => e as String)
            .toList() ??
        [],
  );

  /// 產生該樓梯所有樓層清單（從 top 到 bottom，跳過 0，最後接 extraFloors）
  List<String> get allFloors {
    final floors = <String>[];
    // top 正整數 = 地上; bottom 負整數 = 地下
    // 地上：從 top 往下到 1
    for (int f = top; f >= 1; f--) {
      floors.add(floorDisplay(f.toString()));
    }
    // 地下：從 B1 往下到 bottom（bottom 為負數）
    for (int f = 1; f <= -bottom; f++) {
      floors.add(floorDisplay('B$f'));
    }
    // 臨時手動新增的樓層
    floors.addAll(extraFloors);
    return floors;
  }

  int get totalFloors => allFloors.length;
  int get doneCount => floorsDone.values.where((v) => v).length;
  bool get isComplete => doneCount == totalFloors;
  String get buildingValue => building.trim();
  bool get hasBuilding => buildingValue.isNotEmpty;

  bool isFloorDone(String floor) => floorsDone[floor] == true;
}
