// Phase 2 — DefectTreeNode model (Firestore defect_tree/{id})
// Flat collection assembled into tree client-side
import 'package:cloud_firestore/cloud_firestore.dart';

class DefectTreeNode {
  final String id;
  final String name;
  final String? parentId;   // null = L1 root
  final int level;          // 1, 2, or 3
  final int order;
  final bool isLeaf;
  final String createdAt;
  final List<DefectTreeNode> children; // populated client-side

  const DefectTreeNode({
    required this.id,
    required this.name,
    this.parentId,
    required this.level,
    required this.order,
    required this.isLeaf,
    required this.createdAt,
    this.children = const [],
  });

  DefectTreeNode copyWith({
    String? id,
    String? name,
    String? parentId,
    int? level,
    int? order,
    bool? isLeaf,
    String? createdAt,
    List<DefectTreeNode>? children,
  }) =>
      DefectTreeNode(
        id: id ?? this.id,
        name: name ?? this.name,
        parentId: parentId ?? this.parentId,
        level: level ?? this.level,
        order: order ?? this.order,
        isLeaf: isLeaf ?? this.isLeaf,
        createdAt: createdAt ?? this.createdAt,
        children: children ?? this.children,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'parentId': parentId,
        'level': level,
        'order': order,
        'isLeaf': isLeaf,
        'createdAt': createdAt,
      };

  factory DefectTreeNode.fromMap(String id, Map<String, dynamic> m) =>
      DefectTreeNode(
        id: id,
        name: m['name'] as String? ?? '',
        parentId: m['parentId'] as String?,
        level: m['level'] as int? ?? 1,
        order: m['order'] as int? ?? 0,
        isLeaf: m['isLeaf'] as bool? ?? true,
        createdAt:
            m['createdAt'] as String? ?? DateTime.now().toIso8601String(),
      );

  factory DefectTreeNode.fromFirestore(
          DocumentSnapshot<Map<String, dynamic>> doc) =>
      DefectTreeNode.fromMap(doc.id, doc.data() ?? {});

  /// Assemble flat list into tree (up to 3 levels).
  static List<DefectTreeNode> buildTree(List<DefectTreeNode> flat) {
    // Sort by level then order
    final sorted = [...flat]
      ..sort((a, b) {
        final lvl = a.level.compareTo(b.level);
        return lvl != 0 ? lvl : a.order.compareTo(b.order);
      });

    final Map<String, List<DefectTreeNode>> byParent = {};
    for (final n in sorted) {
      final key = n.parentId ?? '';
      byParent.putIfAbsent(key, () => []).add(n);
    }

    DefectTreeNode attachChildren(DefectTreeNode node) {
      final kids = byParent[node.id] ?? [];
      return node.copyWith(
        children: kids.map(attachChildren).toList(),
      );
    }

    return (byParent[''] ?? []).map(attachChildren).toList();
  }
}
