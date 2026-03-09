// Phase 1 — AR providers
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/slots.dart';
import '../core/utils/file_naming.dart';
import '../models/ar_slot.dart';

final arSlotsProvider =
    StateNotifierProvider.family<ArSlotsNotifier, List<ArSlot>, String>(
      (ref, caseId) => ArSlotsNotifier(caseId),
    );

class ArSlotsNotifier extends StateNotifier<List<ArSlot>> {
  final String caseId;
  String get _persistKey => 'ar_slots_v1_$caseId';

  ArSlotsNotifier(this.caseId)
    : super(
        kArSlots.map((s) => ArSlot(id: s['id']!, label: s['label']!)).toList(),
      ) {
    _loadPersisted();
  }

  void addPhoto(String slotId) {
    state = [
      for (final s in state)
        if (s.id == slotId)
          s.copyWith(photoCount: s.photoCount + 1, done: true)
        else
          s,
    ];
    _persist();
  }

  void markDone(String slotId) {
    state = [
      for (final s in state)
        if (s.id == slotId) s.copyWith(done: true) else s,
    ];
    _persist();
  }

  void setPhotoCount(String slotId, int photoCount) {
    state = [
      for (final s in state)
        if (s.id == slotId)
          s.copyWith(photoCount: photoCount, done: photoCount > 0)
        else
          s,
    ];
    _persist();
  }

  int get doneCount => state.where((s) => s.done).length;
  double get progress => state.isEmpty ? 0 : doneCount / state.length;

  ArSlot? get nextIncomplete {
    try {
      return state.firstWhere((s) => !s.done);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(state.map((s) => s.toMap()).toList());
      await prefs.setString(_persistKey, raw);
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_persistKey);
      if (raw == null || raw.isEmpty) return;
      final loaded = (jsonDecode(raw) as List<dynamic>)
          .map((e) => ArSlot.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (loaded.isNotEmpty) {
        final loadedById = {for (final slot in loaded) slot.id: slot};
        final normalized = kArSlots.map((rawSlot) {
          final id = rawSlot['id']!;
          final persisted = loadedById[id];
          return ArSlot(
            id: id,
            label: rawSlot['label']!,
            done: persisted?.done ?? false,
            photoCount: persisted?.photoCount ?? 0,
          );
        }).toList();
        state = normalized;
        final needsRewrite =
            loaded.length != normalized.length ||
            loaded.asMap().entries.any((entry) {
              final i = entry.key;
              final a = entry.value;
              final b = normalized[i];
              return a.id != b.id ||
                  a.label != b.label ||
                  a.done != b.done ||
                  a.photoCount != b.photoCount;
            });
        if (needsRewrite) {
          _persist();
        }
      }
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}

class ArPhotoRecord {
  final String localPath;
  final String filename;
  final String takenAt;

  const ArPhotoRecord({
    required this.localPath,
    required this.filename,
    required this.takenAt,
  });

  Map<String, dynamic> toMap() => {
    'localPath': localPath,
    'filename': filename,
    'takenAt': takenAt,
  };

  factory ArPhotoRecord.fromMap(Map<String, dynamic> m) => ArPhotoRecord(
    localPath: m['localPath'] as String? ?? '',
    filename: m['filename'] as String? ?? '',
    takenAt: m['takenAt'] as String? ?? '',
  );
}

final arPhotosProvider =
    StateNotifierProvider.family<
      ArPhotosNotifier,
      Map<String, List<ArPhotoRecord>>,
      String
    >((ref, caseId) => ArPhotosNotifier(caseId));

class ArPhotosNotifier extends StateNotifier<Map<String, List<ArPhotoRecord>>> {
  final String caseId;
  String get _persistKey => 'ar_photos_v1_$caseId';

  ArPhotosNotifier(this.caseId) : super({}) {
    _loadPersisted();
  }

  List<ArPhotoRecord> photosFor(String slotId) => state[slotId] ?? const [];

  void addPhoto({
    required String slotId,
    required String localPath,
    required String filename,
  }) {
    final current = state[slotId] ?? const <ArPhotoRecord>[];
    final updated = [
      ...current,
      ArPhotoRecord(
        localPath: localPath,
        filename: filename,
        takenAt: DateTime.now().toIso8601String(),
      ),
    ];
    state = {...state, slotId: updated};
    _persist();
  }

  void removePhotoAt({
    required String slotId,
    required int index,
    required String baseFilename,
    required String slotLabel,
  }) {
    final current = state[slotId] ?? const <ArPhotoRecord>[];
    if (index < 0 || index >= current.length) return;
    final updated = [...current]..removeAt(index);
    final rebuilt = updated.asMap().entries.map((e) {
      final photoNumber = e.key + 1;
      final capturedAt = DateTime.tryParse(e.value.takenAt);
      final filename = photoNumber == 1
          ? baseFilename
          : buildArMultiFilename(
              baseFilename,
              slotLabel,
              photoNumber - 1,
              capturedAt: capturedAt,
            );
      return ArPhotoRecord(
        localPath: e.value.localPath,
        filename: filename,
        takenAt: e.value.takenAt,
      );
    }).toList();
    if (rebuilt.isEmpty) {
      final next = {...state}..remove(slotId);
      state = next;
    } else {
      state = {...state, slotId: rebuilt};
    }
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, List<Map<String, dynamic>>>{};
      state.forEach((key, value) {
        payload[key] = value.map((e) => e.toMap()).toList();
      });
      await prefs.setString(_persistKey, jsonEncode(payload));
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_persistKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final loaded = <String, List<ArPhotoRecord>>{};
      decoded.forEach((k, v) {
        if (v is! List) return;
        loaded[k] = v
            .map(
              (e) => ArPhotoRecord.fromMap(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
      });
      state = loaded;
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}
