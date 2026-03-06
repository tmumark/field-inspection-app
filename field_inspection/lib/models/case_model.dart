// Phase 1 — Case data model (CLAUDE.md §4)
import 'package:cloud_firestore/cloud_firestore.dart';

enum CaseMode { simple, public }

enum CaseStatus { active, submitted, completed }

class GpsCoord {
  final double lat;
  final double lng;

  const GpsCoord({required this.lat, required this.lng});

  Map<String, dynamic> toMap() => {'lat': lat, 'lng': lng};

  factory GpsCoord.fromMap(Map<String, dynamic> m) =>
      GpsCoord(lat: (m['lat'] as num).toDouble(), lng: (m['lng'] as num).toDouble());
}

class CaseModel {
  final String id;
  final String? caseNumber;
  final String name;
  final String? address;
  final GpsCoord? gps;
  final String? contactPerson;
  final String? contactPhone;
  final String? inspectionDate;
  final String? inspectionTime;
  final String? notes;
  final CaseMode mode;
  final String assignedTo;
  final CaseStatus status;
  final String createdAt;
  final String? submittedAt;
  final int? order;

  const CaseModel({
    required this.id,
    this.caseNumber,
    required this.name,
    this.address,
    this.gps,
    this.contactPerson,
    this.contactPhone,
    this.inspectionDate,
    this.inspectionTime,
    this.notes,
    required this.mode,
    required this.assignedTo,
    required this.status,
    required this.createdAt,
    this.submittedAt,
    this.order,
  });

  CaseModel copyWith({
    String? id,
    String? caseNumber,
    String? name,
    String? address,
    GpsCoord? gps,
    String? contactPerson,
    String? contactPhone,
    String? inspectionDate,
    String? inspectionTime,
    String? notes,
    CaseMode? mode,
    String? assignedTo,
    CaseStatus? status,
    String? createdAt,
    String? submittedAt,
    int? order,
  }) =>
      CaseModel(
        id: id ?? this.id,
        caseNumber: caseNumber ?? this.caseNumber,
        name: name ?? this.name,
        address: address ?? this.address,
        gps: gps ?? this.gps,
        contactPerson: contactPerson ?? this.contactPerson,
        contactPhone: contactPhone ?? this.contactPhone,
        inspectionDate: inspectionDate ?? this.inspectionDate,
        inspectionTime: inspectionTime ?? this.inspectionTime,
        notes: notes ?? this.notes,
        mode: mode ?? this.mode,
        assignedTo: assignedTo ?? this.assignedTo,
        status: status ?? this.status,
        createdAt: createdAt ?? this.createdAt,
        submittedAt: submittedAt ?? this.submittedAt,
        order: order ?? this.order,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        if (caseNumber != null) 'caseNumber': caseNumber,
        'name': name,
        if (address != null) 'address': address,
        if (gps != null) 'gps': gps!.toMap(),
        if (contactPerson != null) 'contactPerson': contactPerson,
        if (contactPhone != null) 'contactPhone': contactPhone,
        if (inspectionDate != null) 'inspectionDate': inspectionDate,
        if (inspectionTime != null) 'inspectionTime': inspectionTime,
        if (notes != null) 'notes': notes,
        'mode': mode.name,
        'assignedTo': assignedTo,
        'status': status.name,
        'createdAt': createdAt,
        if (submittedAt != null) 'submittedAt': submittedAt,
        if (order != null) 'order': order,
      };

  factory CaseModel.fromMap(Map<String, dynamic> m) => CaseModel(
        id: m['id'] as String? ?? '',
        caseNumber: m['caseNumber'] as String?,
        name: m['name'] as String? ?? '',
        address: m['address'] as String?,
        gps: m['gps'] != null ? GpsCoord.fromMap(m['gps'] as Map<String, dynamic>) : null,
        contactPerson: m['contactPerson'] as String?,
        contactPhone: m['contactPhone'] as String?,
        inspectionDate: m['inspectionDate'] as String?,
        inspectionTime: m['inspectionTime'] as String?,
        notes: m['notes'] as String?,
        mode: CaseMode.values.firstWhere(
          (e) => e.name == m['mode'],
          orElse: () => CaseMode.simple,
        ),
        assignedTo: m['assignedTo'] as String? ?? '',
        status: CaseStatus.values.firstWhere(
          (e) => e.name == m['status'],
          orElse: () => CaseStatus.active,
        ),
        createdAt: m['createdAt'] as String? ?? DateTime.now().toIso8601String(),
        submittedAt: m['submittedAt'] as String?,
        order: m['order'] as int?,
      );

  factory CaseModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return CaseModel.fromMap({...data, 'id': doc.id});
  }

  /// 繳交後兩個月內可回去補拍
  bool get canReopen {
    if (submittedAt == null) return false;
    final submitted = DateTime.tryParse(submittedAt!);
    if (submitted == null) return false;
    return DateTime.now().difference(submitted).inDays <= 60;
  }

  String get modeLabel => mode == CaseMode.simple ? '簡易' : '公共安全';
}
