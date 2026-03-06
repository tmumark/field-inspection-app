// Phase 2 — Admin Firestore + Auth service
// No dart:io imports (web compatible)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:uuid/uuid.dart';
import '../../models/case_model.dart';
import '../../models/defect_tree_node.dart';
import '../../models/field_user.dart';

class AdminService {
  // Lazy getters — avoids crash when Firebase not yet initialized
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;
  static const _uuid = Uuid();

  /// Returns true only when Firebase.app() is available.
  bool get _ready {
    try {
      Firebase.app();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ── Cases ────────────────────────────────────────────────────────

  Stream<List<CaseModel>> watchAllCases() {
    if (!_ready) return Stream.value([]);
    return _db.collection('cases').snapshots().map((snap) =>
        snap.docs.map((d) => CaseModel.fromFirestore(d)).toList());
  }

  Future<CaseModel> createCase(CaseModel model) async {
    final id = _uuid.v4();
    final created = model.copyWith(id: id);
    await _db.collection('cases').doc(id).set(created.toMap());
    return created;
  }

  Future<void> updateCase(CaseModel model) async {
    await _db.collection('cases').doc(model.id).update(model.toMap());
  }

  Future<void> completeCase(String caseId) async {
    await _db.collection('cases').doc(caseId).update({
      'status': CaseStatus.completed.name,
    });
  }

  /// WriteBatch import — returns count of successfully written cases.
  Future<int> batchImportCases(List<CaseModel> cases) async {
    const batchLimit = 500;
    int count = 0;
    for (int i = 0; i < cases.length; i += batchLimit) {
      final batch = _db.batch();
      final chunk = cases.sublist(
          i, i + batchLimit > cases.length ? cases.length : i + batchLimit);
      for (final c in chunk) {
        final id = _uuid.v4();
        final created = c.copyWith(id: id);
        batch.set(_db.collection('cases').doc(id), created.toMap());
        count++;
      }
      await batch.commit();
    }
    return count;
  }

  // ── Users ────────────────────────────────────────────────────────

  Stream<List<FieldUser>> watchAllUsers() {
    if (!_ready) return Stream.value([]);
    return _db.collection('users').snapshots().map((snap) =>
        snap.docs.map((d) => FieldUser.fromFirestore(d)).toList());
  }

  Future<List<FieldUser>> fetchActiveUsers() async {
    final snap = await _db
        .collection('users')
        .where('isActive', isEqualTo: true)
        .get();
    return snap.docs.map((d) => FieldUser.fromFirestore(d)).toList();
  }

  /// Create new field-staff account WITHOUT logging out the admin.
  /// Uses a secondary FirebaseApp instance so the admin stays signed in.
  Future<FieldUser> createFieldUser({
    required String displayName,
    required String email,
    required String password,
  }) async {
    FirebaseApp? secondaryApp;
    try {
      secondaryApp = await Firebase.initializeApp(
        name: 'secondary_${DateTime.now().millisecondsSinceEpoch}',
        options: Firebase.app().options,
      );
      final cred = await FirebaseAuth.instanceFor(app: secondaryApp)
          .createUserWithEmailAndPassword(email: email, password: password);
      final uid = cred.user!.uid;
      final user = FieldUser(
        uid: uid,
        displayName: displayName,
        email: email,
        isActive: true,
        isAdmin: false,
        createdAt: DateTime.now().toIso8601String(),
      );
      // Write profile via default app (admin still signed in)
      await _db.collection('users').doc(uid).set(user.toMap());
      return user;
    } finally {
      await secondaryApp?.delete();
    }
  }

  Future<void> disableUser(String uid) async {
    await _db.collection('users').doc(uid).update({'isActive': false});
  }

  Future<void> enableUser(String uid) async {
    await _db.collection('users').doc(uid).update({'isActive': true});
  }

  Future<void> updateUserProfile(FieldUser user) async {
    await _db.collection('users').doc(user.uid).update(user.toMap());
  }

  // ── Defect tree ──────────────────────────────────────────────────

  Stream<List<DefectTreeNode>> watchDefectTree() {
    if (!_ready) return Stream.value([]);
    return _db.collection('defect_tree').snapshots().map((snap) {
      final flat = snap.docs
          .map((d) => DefectTreeNode.fromFirestore(d))
          .toList();
      return DefectTreeNode.buildTree(flat);
    });
  }

  Future<void> addDefectNode({
    required String name,
    String? parentId,
    required int order,
  }) async {
    final level = parentId == null ? 1 : await _getChildLevel(parentId);
    final id = _uuid.v4();
    await _db.collection('defect_tree').doc(id).set({
      'name': name,
      'parentId': parentId,
      'level': level,
      'order': order,
      'isLeaf': level >= 3,
      'createdAt': DateTime.now().toIso8601String(),
    });
    // If parent was a leaf, promote it to non-leaf
    if (parentId != null) {
      await _db
          .collection('defect_tree')
          .doc(parentId)
          .update({'isLeaf': false});
    }
  }

  Future<void> renameDefectNode({
    required String nodeId,
    required String newName,
  }) async {
    await _db.collection('defect_tree').doc(nodeId).update({'name': newName});
  }

  /// Recursive delete: removes node and all descendants in a batch.
  Future<void> deleteDefectNode(String nodeId) async {
    final allIds = <String>[nodeId];
    await _collectDescendants(nodeId, allIds);

    const batchLimit = 500;
    for (int i = 0; i < allIds.length; i += batchLimit) {
      final batch = _db.batch();
      final chunk = allIds.sublist(
          i,
          i + batchLimit > allIds.length ? allIds.length : i + batchLimit);
      for (final id in chunk) {
        batch.delete(_db.collection('defect_tree').doc(id));
      }
      await batch.commit();
    }
  }

  /// Seeds the defect tree from CLAUDE.md §6 if collection is empty.
  Future<void> seedDefectTreeIfEmpty() async {
    final snap = await _db.collection('defect_tree').limit(1).get();
    if (snap.docs.isNotEmpty) return;

    final batch = _db.batch();

    void add(String id, String name, String? parentId, int level, int order,
        bool isLeaf) {
      batch.set(_db.collection('defect_tree').doc(id), {
        'name': name,
        'parentId': parentId,
        'level': level,
        'order': order,
        'isLeaf': isLeaf,
        'createdAt': DateTime.now().toIso8601String(),
      });
    }

    // L1
    add('l1_1', '與竣工圖不相符', null, 1, 1, true);
    add('l1_2', '避難層出入口', null, 1, 2, false);
    add('l1_3', '直通樓梯', null, 1, 3, false);
    add('l1_4', '安全梯', null, 1, 4, false);

    // 避難層出入口 L2
    add('l2_2_1', '尺寸不符', 'l1_2', 2, 1, true);
    add('l2_2_2', '阻塞', 'l1_2', 2, 2, true);
    add('l2_2_3', '應設而未設防火門', 'l1_2', 2, 3, true);
    add('l2_2_4', '應外開而未外開', 'l1_2', 2, 4, true);

    // 直通樓梯 L2
    add('l2_3_1', '尺寸不符', 'l1_3', 2, 1, true);
    add('l2_3_2', '阻塞', 'l1_3', 2, 2, true);
    add('l2_3_3', '私設門扇與樓梯迴轉半徑相交', 'l1_3', 2, 3, true);
    add('l2_3_4', '拆除或封閉', 'l1_3', 2, 4, true);

    // 安全梯 L2
    add('l2_4_1', '防火門', 'l1_4', 2, 1, false);
    add('l2_4_2', '防火區劃破壞', 'l1_4', 2, 2, true);
    add('l2_4_3', '裝修材料不符', 'l1_4', 2, 3, true);
    add('l2_4_4', '戶外安全梯開口封閉', 'l1_4', 2, 4, true);
    add('l2_4_5', '開口距離其他開口距離不足', 'l1_4', 2, 5, true);

    // 安全梯/防火門 L3
    add('l3_4_1_1', '損壞', 'l2_4_1', 3, 1, true);
    add('l3_4_1_2', '遭拆除', 'l2_4_1', 3, 2, true);
    add('l3_4_1_3', '門弓器損壞', 'l2_4_1', 3, 3, true);
    add('l3_4_1_4', '未安裝門弓器', 'l2_4_1', 3, 4, true);
    add('l3_4_1_5', '設門檻', 'l2_4_1', 3, 5, true);

    await batch.commit();
  }

  // ── Private helpers ──────────────────────────────────────────────

  Future<int> _getChildLevel(String parentId) async {
    final doc = await _db.collection('defect_tree').doc(parentId).get();
    final parentLevel = (doc.data()?['level'] as int?) ?? 1;
    return parentLevel + 1;
  }

  Future<void> _collectDescendants(
      String nodeId, List<String> ids) async {
    final snap = await _db
        .collection('defect_tree')
        .where('parentId', isEqualTo: nodeId)
        .get();
    for (final doc in snap.docs) {
      ids.add(doc.id);
      await _collectDescendants(doc.id, ids);
    }
  }

  // ── Auth helpers ─────────────────────────────────────────────────

  User? get currentUser => _auth.currentUser;

  Future<void> signOut() => _auth.signOut();
}
