// Phase 1 — 申報項目 slot model (CLAUDE.md §4)

class ShenbSlot {
  final int index;
  final String name;
  final int photoCount;
  final bool done;
  final bool archived;

  const ShenbSlot({
    required this.index,
    required this.name,
    this.photoCount = 0,
    this.done = false,
    this.archived = false,
  });

  ShenbSlot copyWith({
    int? index,
    String? name,
    int? photoCount,
    bool? done,
    bool? archived,
  }) => ShenbSlot(
    index: index ?? this.index,
    name: name ?? this.name,
    photoCount: photoCount ?? this.photoCount,
    done: done ?? this.done,
    archived: archived ?? this.archived,
  );

  Map<String, dynamic> toMap() => {
    'index': index,
    'name': name,
    'photoCount': photoCount,
    'done': done,
    'archived': archived,
  };

  factory ShenbSlot.fromMap(Map<String, dynamic> m) => ShenbSlot(
    index: m['index'] as int,
    name: m['name'] as String,
    photoCount: m['photoCount'] as int? ?? 0,
    done: m['done'] as bool? ?? false,
    archived: m['archived'] as bool? ?? false,
  );

  /// 第1張申報照片的檔名
  String get primaryFilename => 'U2_$index${name}_$index.JPG';

  /// 是否有多張（放入「多」資料夾）
  bool get hasMultiple => photoCount > 1;
}
