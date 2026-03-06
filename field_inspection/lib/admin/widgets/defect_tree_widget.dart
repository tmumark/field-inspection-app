// Phase 2 — Recursive 3-level defect tree widget
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/colors.dart';
import '../../models/defect_tree_node.dart';
import '../providers/admin_providers.dart';

class DefectTreeWidget extends ConsumerWidget {
  const DefectTreeWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncTree = ref.watch(defectTreeProvider);

    return asyncTree.when(
      loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.webAccent)),
      error: (e, _) => Center(child: Text('錯誤：$e')),
      data: (roots) {
        if (roots.isEmpty) {
          return const Center(
            child: Text('尚無資料', style: TextStyle(color: AppColors.webText3)),
          );
        }
        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: roots.length,
          itemBuilder: (_, i) => _L1Tile(node: roots[i]),
        );
      },
    );
  }
}

// ── L1 tile ───────────────────────────────────────────────────────────

class _L1Tile extends ConsumerStatefulWidget {
  final DefectTreeNode node;
  const _L1Tile({required this.node});

  @override
  ConsumerState<_L1Tile> createState() => _L1TileState();
}

class _L1TileState extends ConsumerState<_L1Tile> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // L1 header
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.webBorder)),
            ),
            child: Row(
              children: [
                AnimatedRotation(
                  turns: _expanded ? 0.25 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.chevron_right,
                      size: 18, color: AppColors.webText3),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _EditableLabel(
                    node: widget.node,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.webText,
                    ),
                  ),
                ),
                _NodeActions(
                  node: widget.node,
                  canAddChild: widget.node.level < 3,
                ),
              ],
            ),
          ),
        ),

        // Children
        if (_expanded && widget.node.children.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 24),
            child: Column(
              children: widget.node.children
                  .map((child) => child.children.isNotEmpty
                      ? _L2Tile(node: child)
                      : _LeafTile(node: child))
                  .toList(),
            ),
          ),
      ],
    );
  }
}

// ── L2 tile ───────────────────────────────────────────────────────────

class _L2Tile extends ConsumerStatefulWidget {
  final DefectTreeNode node;
  const _L2Tile({required this.node});

  @override
  ConsumerState<_L2Tile> createState() => _L2TileState();
}

class _L2TileState extends ConsumerState<_L2Tile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: AppColors.webBorder)),
            ),
            child: Row(
              children: [
                AnimatedRotation(
                  turns: _expanded ? 0.25 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.chevron_right,
                      size: 16, color: AppColors.webText3),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _EditableLabel(
                    node: widget.node,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.webText),
                  ),
                ),
                _NodeActions(
                  node: widget.node,
                  canAddChild: widget.node.level < 3,
                ),
              ],
            ),
          ),
        ),
        if (_expanded && widget.node.children.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 24),
            child: Column(
              children: widget.node.children
                  .map((c) => _LeafTile(node: c))
                  .toList(),
            ),
          ),
      ],
    );
  }
}

// ── Leaf tile ─────────────────────────────────────────────────────────

class _LeafTile extends StatelessWidget {
  final DefectTreeNode node;
  const _LeafTile({required this.node});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.webBorder)),
      ),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 6, color: AppColors.webText3),
          const SizedBox(width: 10),
          Expanded(
            child: _EditableLabel(
              node: node,
              style: const TextStyle(fontSize: 13, color: AppColors.webText2),
            ),
          ),
          _NodeActions(node: node, canAddChild: false),
        ],
      ),
    );
  }
}

// ── Editable label ────────────────────────────────────────────────────

class _EditableLabel extends ConsumerStatefulWidget {
  final DefectTreeNode node;
  final TextStyle style;
  const _EditableLabel({required this.node, required this.style});

  @override
  ConsumerState<_EditableLabel> createState() => _EditableLabelState();
}

class _EditableLabelState extends ConsumerState<_EditableLabel> {
  bool _editing = false;
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.node.name);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_editing) {
      return GestureDetector(
        onDoubleTap: () => setState(() => _editing = true),
        child: Text(widget.node.name, style: widget.style),
      );
    }
    return SizedBox(
      height: 30,
      child: TextField(
        controller: _ctrl,
        autofocus: true,
        style: widget.style,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 4, horizontal: 6),
          border: OutlineInputBorder(),
        ),
        onSubmitted: (v) async {
          if (v.trim().isNotEmpty && v.trim() != widget.node.name) {
            await ref.read(adminServiceProvider).renameDefectNode(
                nodeId: widget.node.id, newName: v.trim());
          }
          setState(() => _editing = false);
        },
        onEditingComplete: () => setState(() => _editing = false),
      ),
    );
  }
}

// ── Node action buttons ───────────────────────────────────────────────

class _NodeActions extends ConsumerWidget {
  final DefectTreeNode node;
  final bool canAddChild;
  const _NodeActions({required this.node, required this.canAddChild});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (canAddChild)
          _IconBtn(
            icon: Icons.add,
            tooltip: '新增子節點',
            onTap: () => _showAddChildDialog(context, ref),
          ),
        _IconBtn(
          icon: Icons.delete_outline,
          tooltip: '刪除',
          color: AppColors.webRed,
          onTap: () => _confirmDelete(context, ref),
        ),
      ],
    );
  }

  void _showAddChildDialog(BuildContext context, WidgetRef ref) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('新增子項目（在「${node.name}」下）'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: '項目名稱'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              final children = node.children;
              final order =
                  children.isEmpty ? 1 : children.last.order + 1;
              await ref.read(adminServiceProvider).addDefectNode(
                    name: name,
                    parentId: node.id,
                    order: order,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('新增'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('確認刪除'),
        content: Text(
            '確定要刪除「${node.name}」及其所有子項目嗎？此操作無法復原。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.webRed,
                foregroundColor: Colors.white),
            onPressed: () async {
              await ref
                  .read(adminServiceProvider)
                  .deleteDefectNode(node.id);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('刪除'),
          ),
        ],
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;
  const _IconBtn({
    required this.icon,
    required this.tooltip,
    this.color = AppColors.webText3,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }
}
