// Phase 1 — AR 清單 Screen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/colors.dart';
import '../../../models/ar_slot.dart';
import '../../../providers/ar_provider.dart';
import '../../../widgets/progress_bar.dart';

class ArListScreen extends ConsumerWidget {
  final String caseId;
  const ArListScreen({super.key, required this.caseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slots = ref.watch(arSlotsProvider(caseId));
    final notifier = ref.read(arSlotsProvider(caseId).notifier);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/$caseId'),
        ),
        title: const Text('AR',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: ProgressRow(
              done: notifier.doneCount,
              total: slots.length,
              color: AppColors.purple,
              height: 6,
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              itemCount: slots.length,
              itemBuilder: (ctx, i) => _ArSlotTile(
                slot: slots[i],
                onTap: () => context.go('/case/$caseId/ar/${slots[i].id}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArSlotTile extends StatelessWidget {
  final ArSlot slot;
  final VoidCallback onTap;
  const _ArSlotTile({required this.slot, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: slot.done
                ? AppColors.greenAlpha(0.4)
                : AppColors.purpleAlpha(0.3),
            width: slot.done ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: slot.done
                    ? AppColors.greenAlpha(0.12)
                    : AppColors.purpleAlpha(0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: slot.done
                      ? AppColors.greenAlpha(0.3)
                      : AppColors.purpleAlpha(0.25),
                ),
              ),
              child: Center(
                child: Text(
                  slot.id,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'JetBrains Mono',
                    color: slot.done ? AppColors.green : AppColors.purple,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slot.label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    slot.filename,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.text3,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: slot.done
                    ? AppColors.greenAlpha(0.12)
                    : AppColors.purpleAlpha(0.12),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: slot.done
                      ? AppColors.greenAlpha(0.25)
                      : AppColors.purpleAlpha(0.25),
                ),
              ),
              child: Icon(
                slot.done ? Icons.check : Icons.camera_alt,
                size: 16,
                color: slot.done ? AppColors.green : AppColors.purple,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
