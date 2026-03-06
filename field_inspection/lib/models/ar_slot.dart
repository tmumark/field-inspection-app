// Phase 1 — AR slot model (CLAUDE.md §4)

class ArSlot {
  final String id; // 'U91' | 'U92' | 'U93' | 'U94'
  final String label;
  final bool done;
  final int photoCount;

  const ArSlot({
    required this.id,
    required this.label,
    this.done = false,
    this.photoCount = 0,
  });

  ArSlot copyWith({
    String? id,
    String? label,
    bool? done,
    int? photoCount,
  }) =>
      ArSlot(
        id: id ?? this.id,
        label: label ?? this.label,
        done: done ?? this.done,
        photoCount: photoCount ?? this.photoCount,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'label': label,
        'done': done,
        'photoCount': photoCount,
      };

  factory ArSlot.fromMap(Map<String, dynamic> m) => ArSlot(
        id: m['id'] as String,
        label: m['label'] as String,
        done: m['done'] as bool? ?? false,
        photoCount: m['photoCount'] as int? ?? 0,
      );

  String get filename => '$id$label.JPG';
}
