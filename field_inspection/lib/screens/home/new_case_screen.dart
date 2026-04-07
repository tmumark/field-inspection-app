import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../models/case_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/case_provider.dart';
import '../../widgets/app_theme_toggle_button.dart';
import '../../widgets/ledger_section.dart';
import '../../widgets/line_filter_chip.dart';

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
        caseNumber: _caseNumberCtrl.text.trim().isEmpty
            ? null
            : _caseNumberCtrl.text.trim(),
        name: _nameCtrl.text.trim(),
        address: _addressCtrl.text.trim().isEmpty
            ? null
            : _addressCtrl.text.trim(),
        contactPerson: _contactPersonCtrl.text.trim().isEmpty
            ? null
            : _contactPersonCtrl.text.trim(),
        contactPhone: _contactPhoneCtrl.text.trim().isEmpty
            ? null
            : _contactPhoneCtrl.text.trim(),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        mode: _mode,
        assignedTo: uid,
        status: CaseStatus.active,
        createdAt: DateTime.now().toIso8601String(),
      );
      final created = await ref
          .read(firestoreServiceProvider)
          .createCase(newCase);
      if (mounted) context.go('/case/${created.id}');
    } catch (e) {
      if (mounted) {
        final tokens = context.appTheme;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('新增失敗：$e'), backgroundColor: tokens.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: const Text('新增案件'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
        actions: const [AppThemeToggleButton()],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LedgerSection(
              title: '案件模式',
              subtitle: '先決定案件使用簡易版或公共安全版，後續拍攝項目會依模式自動初始化。',
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  LineFilterChip(
                    label: '簡易（7 項）',
                    selected: _mode == CaseMode.simple,
                    onTap: () => setState(() => _mode = CaseMode.simple),
                  ),
                  LineFilterChip(
                    label: '公共安全（13 項）',
                    selected: _mode == CaseMode.public,
                    onTap: () => setState(() => _mode = CaseMode.public),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            LedgerSection(
              title: '基本資料',
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: '案件名稱 *',
                      hintText: '必填',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? '案件名稱為必填' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _caseNumberCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: '案號（選填）'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _addressCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: '地址（選填）'),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _contactPersonCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: '聯絡人（選填）',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _contactPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: '聯絡電話（選填）',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: '注意事項（選填）',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: tokens.onAccent,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
                        '建立案件',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
