// Phase 2 — Admin Riverpod providers
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/case_model.dart';
import '../../models/defect_tree_node.dart';
import '../../models/field_user.dart';
import '../services/admin_service.dart';

// ── Service ──────────────────────────────────────────────────────────

final adminServiceProvider = Provider<AdminService>((ref) => AdminService());

// ── Cases ─────────────────────────────────────────────────────────────

final allCasesAdminProvider = StreamProvider<List<CaseModel>>((ref) {
  return ref.watch(adminServiceProvider).watchAllCases();
});

class AdminStats {
  final int active;
  final int completed;
  final int unassigned;
  final int total;

  const AdminStats({
    required this.active,
    required this.completed,
    required this.unassigned,
    required this.total,
  });
}

final adminStatsProvider = Provider<AdminStats>((ref) {
  final cases = ref.watch(allCasesAdminProvider).valueOrNull ?? [];
  return AdminStats(
    active: cases.where((c) => c.status == CaseStatus.active).length,
    completed: cases.where((c) => c.status == CaseStatus.completed).length,
    unassigned:
        cases.where((c) => c.assignedTo.isEmpty).length,
    total: cases.length,
  );
});

// ── Case filters ──────────────────────────────────────────────────────

final caseSearchQueryProvider = StateProvider<String>((ref) => '');
final caseStatusFilterProvider = StateProvider<String?>((ref) => null);
final caseAssigneeFilterProvider = StateProvider<String?>((ref) => null);

final filteredCasesProvider = Provider<List<CaseModel>>((ref) {
  final cases = ref.watch(allCasesAdminProvider).valueOrNull ?? [];
  final query = ref.watch(caseSearchQueryProvider).toLowerCase();
  final status = ref.watch(caseStatusFilterProvider);
  final assignee = ref.watch(caseAssigneeFilterProvider);

  return cases.where((c) {
    if (query.isNotEmpty) {
      final matchName = c.name.toLowerCase().contains(query);
      final matchNum =
          (c.caseNumber ?? '').toLowerCase().contains(query);
      if (!matchName && !matchNum) return false;
    }
    if (status != null && c.status.name != status) return false;
    if (assignee != null && c.assignedTo != assignee) return false;
    return true;
  }).toList()
    ..sort((a, b) {
      final da = a.inspectionDate ?? a.createdAt;
      final db2 = b.inspectionDate ?? b.createdAt;
      return db2.compareTo(da);
    });
});

// ── Detail panel ──────────────────────────────────────────────────────

final selectedCaseIdProvider = StateProvider<String?>((ref) => null);

final selectedCaseProvider = Provider<CaseModel?>((ref) {
  final id = ref.watch(selectedCaseIdProvider);
  if (id == null) return null;
  final cases = ref.watch(allCasesAdminProvider).valueOrNull ?? [];
  try {
    return cases.firstWhere((c) => c.id == id);
  } catch (_) {
    return null;
  }
});

// ── Users ─────────────────────────────────────────────────────────────

final allUsersProvider = StreamProvider<List<FieldUser>>((ref) {
  return ref.watch(adminServiceProvider).watchAllUsers();
});

final activeUsersProvider = Provider<List<FieldUser>>((ref) {
  final users = ref.watch(allUsersProvider).valueOrNull ?? [];
  return users.where((u) => u.isActive).toList()
    ..sort((a, b) => a.displayName.compareTo(b.displayName));
});

// ── Defect tree ───────────────────────────────────────────────────────

final defectTreeProvider = StreamProvider<List<DefectTreeNode>>((ref) {
  return ref.watch(adminServiceProvider).watchDefectTree();
});

// ── Excel import ──────────────────────────────────────────────────────

class ImportRow {
  final String? date;
  final int? order;
  final String name;
  final String? address;
  final double? gpsLng;
  final double? gpsLat;
  final String? contactPerson;
  final String? contactPhone;
  final String? error;

  const ImportRow({
    this.date,
    this.order,
    required this.name,
    this.address,
    this.gpsLng,
    this.gpsLat,
    this.contactPerson,
    this.contactPhone,
    this.error,
  });

  bool get hasError => error != null;
}

class ImportPreviewState {
  final List<ImportRow> rows;
  final String? fileName;
  final bool isParsing;

  const ImportPreviewState({
    this.rows = const [],
    this.fileName,
    this.isParsing = false,
  });

  ImportPreviewState copyWith({
    List<ImportRow>? rows,
    String? fileName,
    bool? isParsing,
  }) =>
      ImportPreviewState(
        rows: rows ?? this.rows,
        fileName: fileName ?? this.fileName,
        isParsing: isParsing ?? this.isParsing,
      );
}

class ImportPreviewNotifier extends StateNotifier<ImportPreviewState> {
  ImportPreviewNotifier() : super(const ImportPreviewState());

  void setParsing(bool v) => state = state.copyWith(isParsing: v);

  void setPreview(List<ImportRow> rows, String fileName) {
    state = ImportPreviewState(rows: rows, fileName: fileName, isParsing: false);
  }

  void clear() => state = const ImportPreviewState();
}

final importPreviewProvider =
    StateNotifierProvider.autoDispose<ImportPreviewNotifier, ImportPreviewState>(
        (ref) => ImportPreviewNotifier());
