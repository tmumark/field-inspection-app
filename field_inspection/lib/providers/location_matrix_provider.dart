import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final locationMatrixStatusProvider =
    StateNotifierProvider.family<
      LocationMatrixStatusNotifier,
      Map<String, bool>,
      String
    >((ref, caseId) => LocationMatrixStatusNotifier(caseId));

class LocationMatrixStatusNotifier extends StateNotifier<Map<String, bool>> {
  final String caseId;
  String get _persistKey => 'location_matrix_status_v1_$caseId';
  bool _skipHydrate = false;

  LocationMatrixStatusNotifier(this.caseId) : super(const {}) {
    _loadPersisted();
  }

  static String cellKey({
    required String building,
    required String stair,
    required String floor,
    required String space,
  }) {
    return '${building.trim()}||${stair.trim()}||${floor.trim()}||${space.trim()}';
  }

  bool isDone({
    required String building,
    required String stair,
    required String floor,
    required String space,
  }) {
    return state[cellKey(
          building: building,
          stair: stair,
          floor: floor,
          space: space,
        )] ==
        true;
  }

  void markDone({
    required String building,
    required String stair,
    required String floor,
    required String space,
  }) {
    _skipHydrate = true;
    state = {
      ...state,
      cellKey(
        building: building,
        stair: stair,
        floor: floor,
        space: space,
      ): true,
    };
    _persist();
  }

  void markUndone({
    required String building,
    required String stair,
    required String floor,
    required String space,
  }) {
    _skipHydrate = true;
    final next = {...state}
      ..remove(
        cellKey(
          building: building,
          stair: stair,
          floor: floor,
          space: space,
        ),
      );
    state = next;
    _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_persistKey, jsonEncode(state));
    } catch (_) {
      // non-fatal
    }
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_skipHydrate) return;
      final raw = prefs.getString(_persistKey);
      if (raw == null || raw.isEmpty || _skipHydrate) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      state = decoded.map(
        (key, value) => MapEntry(key as String, value == true),
      );
    } catch (_) {
      // ignore corrupted payloads
    }
  }
}
