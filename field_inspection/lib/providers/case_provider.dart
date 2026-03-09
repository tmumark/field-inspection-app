// Phase 1 — Case providers
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/firestore_service.dart';
import '../models/case_model.dart';
import 'auth_provider.dart';

final firestoreServiceProvider = Provider<FirestoreService>(
  (ref) => FirestoreService(),
);

/// 當前使用者的所有案件（即時串流）
final casesProvider = StreamProvider<List<CaseModel>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(firestoreServiceProvider).watchCasesForUser(uid);
});

/// Active 案件（進行中）
final activeCasesProvider = Provider<List<CaseModel>>((ref) {
  final cases = ref.watch(casesProvider).valueOrNull ?? [];
  return cases.where((c) => c.status == CaseStatus.active).toList()
    ..sort((a, b) {
      final dateCmp = _resolveCaseDate(b).compareTo(_resolveCaseDate(a));
      if (dateCmp != 0) return dateCmp;
      return (a.order ?? 0).compareTo(b.order ?? 0);
    });
});

/// Submitted 案件（兩個月內）
final submittedCasesProvider = Provider<List<CaseModel>>((ref) {
  final cases = ref.watch(casesProvider).valueOrNull ?? [];
  return cases
      .where((c) => c.status == CaseStatus.submitted && c.canReopen)
      .toList()
    ..sort((a, b) => (b.submittedAt ?? '').compareTo(a.submittedAt ?? ''));
});

/// 已完成案件（submitted + completed），用於完成清單頁。
final completedCasesProvider = Provider<List<CaseModel>>((ref) {
  final cases = ref.watch(casesProvider).valueOrNull ?? [];
  return cases.where((c) => c.status != CaseStatus.active).toList()
    ..sort((a, b) {
      final dateCmp = _resolveCaseDate(
        b,
        preferSubmittedAt: true,
      ).compareTo(_resolveCaseDate(a, preferSubmittedAt: true));
      if (dateCmp != 0) return dateCmp;
      return (a.order ?? 0).compareTo(b.order ?? 0);
    });
});

DateTime _resolveCaseDate(CaseModel c, {bool preferSubmittedAt = false}) {
  final raw = preferSubmittedAt
      ? (c.submittedAt ?? c.inspectionDate ?? c.createdAt)
      : (c.inspectionDate ?? c.createdAt);
  return DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0);
}

/// 選取中的案件 ID（多選模式）
class SelectedCasesNotifier extends StateNotifier<Set<String>> {
  SelectedCasesNotifier() : super({});

  void toggle(String caseId) {
    if (state.contains(caseId)) {
      state = {...state}..remove(caseId);
    } else {
      state = {...state, caseId};
    }
  }

  void selectAll(List<String> ids) => state = Set.from(ids);
  void clearAll() => state = {};
  bool isSelected(String caseId) => state.contains(caseId);
}

final selectedCasesProvider =
    StateNotifierProvider<SelectedCasesNotifier, Set<String>>(
      (ref) => SelectedCasesNotifier(),
    );

/// 多選模式開關
final multiSelectModeProvider = StateProvider<bool>((ref) => false);
