// Phase 1 — Firestore service
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/case_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Cases ─────────────────────────────────────────────────

  CollectionReference<Map<String, dynamic>> get _cases => _db.collection('cases');

  Stream<List<CaseModel>> watchCasesForUser(String uid) {
    return _cases
        .where('assignedTo', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => CaseModel.fromFirestore(d)).toList());
  }

  Stream<List<CaseModel>> watchAllCases() {
    return _cases
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => CaseModel.fromFirestore(d)).toList());
  }

  Future<CaseModel> createCase(CaseModel model) async {
    final ref = _cases.doc();
    final withId = model.copyWith(id: ref.id);
    await ref.set(withId.toMap());
    return withId;
  }

  Future<void> updateCase(CaseModel model) async {
    await _cases.doc(model.id).update(model.toMap());
  }

  Future<void> submitCase(String caseId) async {
    await _cases.doc(caseId).update({
      'status': 'submitted',
      'submittedAt': DateTime.now().toIso8601String(),
    });
  }
}
