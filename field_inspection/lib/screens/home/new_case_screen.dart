// Phase 1 — New Case Screen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/colors.dart';
import '../../models/case_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/case_provider.dart';

class NewCaseScreen extends ConsumerStatefulWidget {
  const NewCaseScreen({super.key});

  @override
  ConsumerState<NewCaseScreen> createState() => _NewCaseScreenState();
}

class _NewCaseScreenState extends ConsumerState<NewCaseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _caseNumberCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _contactPersonCtrl = TextEditingController();
  final _contactPhoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  CaseMode _mode = CaseMode.simple;
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _caseNumberCtrl.dispose();
    _addressCtrl.dispose();
    _contactPersonCtrl.dispose();
    _contactPhoneCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final uid = ref.read(currentUidProvider)!;
      final newCase = CaseModel(
        id: '',
        caseNumber: _caseNumberCtrl.text.trim().isEmpty ? null : _caseNumberCtrl.text.trim(),
        name: _nameCtrl.text.trim(),
        address: _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
        contactPerson: _contactPersonCtrl.text.trim().isEmpty ? null : _contactPersonCtrl.text.trim(),
        contactPhone: _contactPhoneCtrl.text.trim().isEmpty ? null : _contactPhoneCtrl.text.trim(),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        mode: _mode,
        assignedTo: uid,
        status: CaseStatus.active,
        createdAt: DateTime.now().toIso8601String(),
      );
      final created = await ref.read(firestoreServiceProvider).createCase(newCase);
      if (mounted) {
        context.go('/case/${created.id}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('新增失敗：$e'), backgroundColor: AppColors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('新增案件',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Case mode selector
            const Text('案件模式',
                style: TextStyle(fontSize: 13, color: AppColors.text2)),
            const SizedBox(height: 8),
            Row(
              children: [
                _ModeChip(
                  label: '簡易（7 項）',
                  selected: _mode == CaseMode.simple,
                  onTap: () => setState(() => _mode = CaseMode.simple),
                ),
                const SizedBox(width: 10),
                _ModeChip(
                  label: '公共安全（13 項）',
                  selected: _mode == CaseMode.public,
                  onTap: () => setState(() => _mode = CaseMode.public),
                  color: AppColors.purple,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Required: case name
            TextFormField(
              controller: _nameCtrl,
              style: const TextStyle(color: AppColors.text),
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: '案件名稱 *',
                hintText: '必填',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? '案件名稱為必填' : null,
            ),
            const SizedBox(height: 14),

            // Optional fields
            TextFormField(
              controller: _caseNumberCtrl,
              style: const TextStyle(color: AppColors.text),
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: '案號（選填）'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _addressCtrl,
              style: const TextStyle(color: AppColors.text),
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: '地址（選填）'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _contactPersonCtrl,
                    style: const TextStyle(color: AppColors.text),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: '聯絡人（選填）'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _contactPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: AppColors.text),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: '聯絡電話（選填）'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notesCtrl,
              style: const TextStyle(color: AppColors.text),
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '注意事項（選填）',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 32),

            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.black,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text('建立案件',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.blue;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.withValues(alpha: 0.12) : AppColors.surface2,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? c.withValues(alpha: 0.5) : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? c : AppColors.text2,
          ),
        ),
      ),
    );
  }
}
