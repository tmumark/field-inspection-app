// Phase 1 — Case data model (CLAUDE.md §4)
import 'package:cloud_firestore/cloud_firestore.dart';

enum CaseMode { simple, public }

enum CaseStatus { active, submitted, completed }

enum SiteResult { qualified, unqualified }

enum FilingRecommendation { qualified, unqualified, qualifiedWithImprovement }

enum AirDefenseStatus { none, unlisted, requiresInspection }

enum ChecklistStatus { newCheck, revise, unchanged }

enum FilingDrawingStatus { issueDrawing, scanFiling, unchanged }

const _caseUnset = Object();

class GpsCoord {
  final double lat;
  final double lng;

  const GpsCoord({required this.lat, required this.lng});

  Map<String, dynamic> toMap() => {'lat': lat, 'lng': lng};

  factory GpsCoord.fromMap(Map<String, dynamic> m) => GpsCoord(
    lat: (m['lat'] as num).toDouble(),
    lng: (m['lng'] as num).toDouble(),
  );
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
  final SiteResult? siteResult;
  final FilingRecommendation? filingRecommendation;
  final AirDefenseStatus? airDefenseStatus;
  final int? airDefenseCapacity;
  final ChecklistStatus? checklistStatus;
  final FilingDrawingStatus? filingDrawingStatus;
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
    this.siteResult,
    this.filingRecommendation,
    this.airDefenseStatus,
    this.airDefenseCapacity,
    this.checklistStatus,
    this.filingDrawingStatus,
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
    Object? notes = _caseUnset,
    Object? siteResult = _caseUnset,
    Object? filingRecommendation = _caseUnset,
    Object? airDefenseStatus = _caseUnset,
    Object? airDefenseCapacity = _caseUnset,
    Object? checklistStatus = _caseUnset,
    Object? filingDrawingStatus = _caseUnset,
    CaseMode? mode,
    String? assignedTo,
    CaseStatus? status,
    String? createdAt,
    String? submittedAt,
    int? order,
  }) => CaseModel(
    id: id ?? this.id,
    caseNumber: caseNumber ?? this.caseNumber,
    name: name ?? this.name,
    address: address ?? this.address,
    gps: gps ?? this.gps,
    contactPerson: contactPerson ?? this.contactPerson,
    contactPhone: contactPhone ?? this.contactPhone,
    inspectionDate: inspectionDate ?? this.inspectionDate,
    inspectionTime: inspectionTime ?? this.inspectionTime,
    notes: identical(notes, _caseUnset) ? this.notes : notes as String?,
    siteResult: identical(siteResult, _caseUnset)
        ? this.siteResult
        : siteResult as SiteResult?,
    filingRecommendation: identical(filingRecommendation, _caseUnset)
        ? this.filingRecommendation
        : filingRecommendation as FilingRecommendation?,
    airDefenseStatus: identical(airDefenseStatus, _caseUnset)
        ? this.airDefenseStatus
        : airDefenseStatus as AirDefenseStatus?,
    airDefenseCapacity: identical(airDefenseCapacity, _caseUnset)
        ? this.airDefenseCapacity
        : airDefenseCapacity as int?,
    checklistStatus: identical(checklistStatus, _caseUnset)
        ? this.checklistStatus
        : checklistStatus as ChecklistStatus?,
    filingDrawingStatus: identical(filingDrawingStatus, _caseUnset)
        ? this.filingDrawingStatus
        : filingDrawingStatus as FilingDrawingStatus?,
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
    if (siteResult != null) 'siteResult': siteResult!.name,
    if (filingRecommendation != null)
      'filingRecommendation': filingRecommendation!.name,
    if (airDefenseStatus != null) 'airDefenseStatus': airDefenseStatus!.name,
    if (airDefenseCapacity != null) 'airDefenseCapacity': airDefenseCapacity,
    if (checklistStatus != null) 'checklistStatus': checklistStatus!.name,
    if (filingDrawingStatus != null)
      'filingDrawingStatus': filingDrawingStatus!.name,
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
    gps: m['gps'] != null
        ? GpsCoord.fromMap(m['gps'] as Map<String, dynamic>)
        : null,
    contactPerson: m['contactPerson'] as String?,
    contactPhone: m['contactPhone'] as String?,
    inspectionDate: m['inspectionDate'] as String?,
    inspectionTime: m['inspectionTime'] as String?,
    notes: m['notes'] as String?,
    siteResult: _siteResultFromName(m['siteResult'] as String?),
    filingRecommendation: _filingRecommendationFromName(
      m['filingRecommendation'] as String?,
    ),
    airDefenseStatus: _airDefenseStatusFromName(
      m['airDefenseStatus'] as String?,
    ),
    airDefenseCapacity: (m['airDefenseCapacity'] as num?)?.toInt(),
    checklistStatus: _checklistStatusFromName(m['checklistStatus'] as String?),
    filingDrawingStatus: _filingDrawingStatusFromName(
      m['filingDrawingStatus'] as String?,
    ),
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

SiteResult? _siteResultFromName(String? value) {
  if (value == null || value.isEmpty) return null;
  return SiteResult.values.firstWhere(
    (e) => e.name == value,
    orElse: () => SiteResult.qualified,
  );
}

FilingRecommendation? _filingRecommendationFromName(String? value) {
  if (value == null || value.isEmpty) return null;
  return FilingRecommendation.values.firstWhere(
    (e) => e.name == value,
    orElse: () => FilingRecommendation.qualified,
  );
}

AirDefenseStatus? _airDefenseStatusFromName(String? value) {
  if (value == null || value.isEmpty) return null;
  return AirDefenseStatus.values.firstWhere(
    (e) => e.name == value,
    orElse: () => AirDefenseStatus.none,
  );
}

ChecklistStatus? _checklistStatusFromName(String? value) {
  if (value == null || value.isEmpty) return null;
  return ChecklistStatus.values.firstWhere(
    (e) => e.name == value,
    orElse: () => ChecklistStatus.unchanged,
  );
}

FilingDrawingStatus? _filingDrawingStatusFromName(String? value) {
  if (value == null || value.isEmpty) return null;
  return FilingDrawingStatus.values.firstWhere(
    (e) => e.name == value,
    orElse: () => FilingDrawingStatus.unchanged,
  );
}

extension SiteResultLabel on SiteResult {
  String get label => this == SiteResult.qualified ? '合格' : '不合格';
}

extension FilingRecommendationLabel on FilingRecommendation {
  String get label {
    switch (this) {
      case FilingRecommendation.qualified:
        return '合格';
      case FilingRecommendation.unqualified:
        return '不合格';
      case FilingRecommendation.qualifiedWithImprovement:
        return '合格追改善';
    }
  }
}

extension AirDefenseStatusLabel on AirDefenseStatus {
  String get label {
    switch (this) {
      case AirDefenseStatus.none:
        return '無';
      case AirDefenseStatus.unlisted:
        return '未列管';
      case AirDefenseStatus.requiresInspection:
        return '需檢查';
    }
  }
}

extension ChecklistStatusLabel on ChecklistStatus {
  String get label {
    switch (this) {
      case ChecklistStatus.newCheck:
        return '新勾';
      case ChecklistStatus.revise:
        return '修';
      case ChecklistStatus.unchanged:
        return '照舊';
    }
  }
}

extension FilingDrawingStatusLabel on FilingDrawingStatus {
  String get label {
    switch (this) {
      case FilingDrawingStatus.issueDrawing:
        return '需發圖';
      case FilingDrawingStatus.scanFiling:
        return '掃描申報';
      case FilingDrawingStatus.unchanged:
        return '照舊';
    }
  }
}
