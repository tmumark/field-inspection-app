// Phase 1 — 樓梯設定 Screen
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/colors.dart';
import '../../../models/stair_model.dart';
import '../../../providers/stair_provider.dart';

class StairSetupScreen extends ConsumerStatefulWidget {
  final String caseId;
  const StairSetupScreen({super.key, required this.caseId});

  @override
  ConsumerState<StairSetupScreen> createState() => _StairSetupScreenState();
}

class _StairSetupScreenState extends ConsumerState<StairSetupScreen> {
  final _nameCtrl = TextEditingController();
  final _topCtrl = TextEditingController(text: '8');
  final _bottomCtrl = TextEditingController(text: '1');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _topCtrl.dispose();
    _bottomCtrl.dispose();
    super.dispose();
  }

  int get _basementCount {
    final parsed = int.tryParse(_bottomCtrl.text.trim());
    if (parsed == null || parsed < 0) return 0;
    return parsed;
  }

  void _setBasementCount(int value) {
    final normalized = value < 0 ? 0 : value;
    _bottomCtrl.text = '$normalized';
  }

  void _adjustBasementCount(int delta) {
    _setBasementCount(_basementCount + delta);
    setState(() {});
  }

  void _addStair() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請輸入樓梯名稱')));
      return;
    }
    final stairs = ref.read(stairsProvider(widget.caseId));
    if (stairs.any((s) => s.name == name)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱已存在，請改用其他名稱')));
      return;
    }
    final top = int.tryParse(_topCtrl.text.trim());
    if (top == null || top < 1) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('最高樓層請輸入 1 以上整數')));
      return;
    }
    final basementCount = int.tryParse(_bottomCtrl.text.trim());
    if (basementCount == null || basementCount < 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('地下層數請輸入 0 以上整數')));
      return;
    }
    final bottomFloors = -basementCount;

    ref
        .read(stairsProvider(widget.caseId).notifier)
        .addStair(Stair(name: name, top: top, bottom: bottomFloors));
    _nameCtrl.clear();
  }

  Future<String?> _promptStairName({
    required String title,
    required String initialValue,
    required String hintText,
    required String confirmText,
  }) {
    var value = initialValue;
    return showDialog<String>(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: TextFormField(
          initialValue: initialValue,
          autofocus: true,
          style: const TextStyle(color: AppColors.text),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: AppColors.text3),
          ),
          onChanged: (v) => value = v,
          onFieldSubmitted: (_) => Navigator.pop(ctx, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消', style: TextStyle(color: AppColors.text3)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: Text(
              confirmText,
              style: const TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _renameStair(Stair stair) async {
    final newName = await _promptStairName(
      title: '更改樓梯名稱',
      initialValue: stair.name,
      hintText: '輸入新的樓梯名稱',
      confirmText: '儲存',
    );
    if (!mounted || newName == null) return;
    if (newName.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱不可為空')));
      return;
    }
    if (newName == stair.name) return;

    final stairs = ref.read(stairsProvider(widget.caseId));
    final duplicated = stairs.any(
      (s) => s.name == newName && s.name != stair.name,
    );
    if (duplicated) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱已存在，請改用其他名稱')));
      return;
    }

    ref
        .read(stairsProvider(widget.caseId).notifier)
        .renameStair(stair.name, newName);
    ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .renameStair(stair.name, newName);
    final selected = ref.read(selectedStairProvider(widget.caseId));
    if (selected == stair.name) {
      ref.read(selectedStairProvider(widget.caseId).notifier).state = newName;
    }
  }

  String _suggestDuplicateName(String baseName, List<Stair> stairs) {
    final names = stairs.map((s) => s.name).toSet();
    var number = 2;
    var candidate = '${baseName}_$number';
    while (names.contains(candidate)) {
      number++;
      candidate = '${baseName}_$number';
    }
    return candidate;
  }

  Future<void> _duplicateStair(Stair stair) async {
    final stairs = ref.read(stairsProvider(widget.caseId));
    final newName = await _promptStairName(
      title: '複製樓梯結構',
      initialValue: _suggestDuplicateName(stair.name, stairs),
      hintText: '新樓梯名稱',
      confirmText: '建立',
    );
    if (!mounted || newName == null) return;
    if (newName.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱不可為空')));
      return;
    }
    if (stairs.any((s) => s.name == newName)) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱已存在，請改用其他名稱')));
      return;
    }
    ref
        .read(stairsProvider(widget.caseId).notifier)
        .addStair(
          Stair(
            name: newName,
            top: stair.top,
            bottom: stair.bottom,
            extraFloors: [...stair.extraFloors],
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final stairs = ref.watch(stairsProvider(widget.caseId));

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/${widget.caseId}'),
        ),
        title: const Text(
          '樓梯設定',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        actions: [
          if (stairs.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(selectedStairProvider(widget.caseId).notifier).state =
                    null;
                context.go('/case/${widget.caseId}/stair-check');
              },
              child: const Text(
                '開始拍攝 →',
                style: TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Add stair form
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '新增樓梯',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  '樓梯名稱',
                  style: TextStyle(fontSize: 11, color: AppColors.text3),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _nameCtrl,
                  style: const TextStyle(color: AppColors.text),
                  decoration: const InputDecoration(hintText: '如：A、北梯'),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '地上層數',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.text3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '預設 8 層開始',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.text3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _topCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: const TextStyle(color: AppColors.text),
                            decoration: const InputDecoration(hintText: '最小 1'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '地下層數',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.text3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '預設 1 層，最小 0',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.text3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _CountStepper(
                            value: _basementCount,
                            onDecrease: () => _adjustBasementCount(-1),
                            onIncrease: () => _adjustBasementCount(1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _addStair,
                    child: const Text(
                      '新增樓梯',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Stair list
          if (stairs.isNotEmpty) ...[
            const Text(
              '已設定的樓梯',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.text3,
                fontFamily: 'JetBrains Mono',
              ),
            ),
            const SizedBox(height: 8),
            ...stairs.map(
              (s) => _StairTile(
                stair: s,
                onOpen: () {
                  ref
                          .read(selectedStairProvider(widget.caseId).notifier)
                          .state =
                      s.name;
                  context.go('/case/${widget.caseId}/stair-check');
                },
                onDuplicate: () => _duplicateStair(s),
                onRename: () => _renameStair(s),
                onDelete: () => ref
                    .read(stairsProvider(widget.caseId).notifier)
                    .removeStair(s.name),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CountStepper extends StatelessWidget {
  final int value;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  const _CountStepper({
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _StepperButton(symbol: '−', onTap: onDecrease),
          Container(width: 1, height: 26, color: AppColors.border),
          Expanded(
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.accent,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ),
          Container(width: 1, height: 26, color: AppColors.border),
          _StepperButton(symbol: '+', onTap: onIncrease),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final String symbol;
  final VoidCallback onTap;

  const _StepperButton({required this.symbol, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 44,
        height: double.infinity,
        child: Center(
          child: Text(
            symbol,
            style: const TextStyle(
              color: AppColors.text2,
              fontSize: 22,
              fontWeight: FontWeight.w300,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _StairTile extends StatelessWidget {
  final Stair stair;
  final VoidCallback onOpen;
  final VoidCallback onDuplicate;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  const _StairTile({
    required this.stair,
    required this.onOpen,
    required this.onDuplicate,
    required this.onRename,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onOpen,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.accentAlpha(0.3)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.accentAlpha(0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accentAlpha(0.3)),
              ),
              child: const Center(
                child: Icon(Icons.stairs, color: AppColors.accent, size: 20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '樓梯 ${stair.name}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.text,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              stair.bottom < 0
                                  ? 'B${-stair.bottom}F ～ ${stair.top}F（共 ${stair.totalFloors} 層）'
                                  : '1F ～ ${stair.top}F（共 ${stair.totalFloors} 層）',
                              style: const TextStyle(
                                fontSize: 11,
                                fontFamily: 'JetBrains Mono',
                                color: AppColors.text3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.open_in_new_rounded,
                        size: 14,
                        color: AppColors.text3,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _TileActionButton(
                          icon: Icons.copy_all_rounded,
                          label: '複製',
                          onPressed: onDuplicate,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TileActionButton(
                          icon: Icons.edit_outlined,
                          label: '改名',
                          onPressed: onRename,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TileActionButton(
                          icon: Icons.delete_outline,
                          label: '刪除',
                          onPressed: onDelete,
                          isDanger: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TileActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool isDanger;

  const _TileActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDanger ? AppColors.red : AppColors.text2;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(
          color: isDanger
              ? AppColors.red.withValues(alpha: 0.45)
              : AppColors.border,
        ),
        backgroundColor: isDanger
            ? AppColors.red.withValues(alpha: 0.06)
            : AppColors.surface2,
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
