class InspectionLocation {
  final String building;
  final String stair;
  final String floor;
  final String space;

  const InspectionLocation({
    this.building = '',
    this.stair = '',
    this.floor = '',
    this.space = '',
  });

  InspectionLocation copyWith({
    String? building,
    String? stair,
    String? floor,
    String? space,
  }) => InspectionLocation(
    building: building ?? this.building,
    stair: stair ?? this.stair,
    floor: floor ?? this.floor,
    space: space ?? this.space,
  );

  Map<String, dynamic> toMap() => {
    'building': building,
    'stair': stair,
    'floor': floor,
    'space': space,
  };

  factory InspectionLocation.fromMap(Map<String, dynamic> map) =>
      InspectionLocation(
        building: map['building'] as String? ?? '',
        stair: map['stair'] as String? ?? '',
        floor: map['floor'] as String? ?? '',
        space: map['space'] as String? ?? '',
      );

  bool get hasAny =>
      building.trim().isNotEmpty ||
      stair.trim().isNotEmpty ||
      floor.trim().isNotEmpty ||
      space.trim().isNotEmpty;

  String get buildingLabel {
    final value = building.trim();
    return value.isEmpty ? '未指定棟別' : value;
  }

  String get label {
    final parts = <String>[
      if (building.trim().isNotEmpty) building.trim(),
      if (stair.trim().isNotEmpty) stair.trim(),
      if (floor.trim().isNotEmpty) floor.trim(),
      if (space.trim().isNotEmpty) space.trim(),
    ];
    if (parts.isEmpty) return '未標記位置';
    return parts.join(' / ');
  }

  String get key =>
      [building.trim(), stair.trim(), floor.trim(), space.trim()].join('||');
}

enum InspectionEntryFlow { defectFirst, locationFirst }

enum InspectionRecordKind { defect, observation }

String inspectionEntryFlowLabel(InspectionEntryFlow flow) {
  switch (flow) {
    case InspectionEntryFlow.defectFirst:
      return '先看缺失';
    case InspectionEntryFlow.locationFirst:
      return '先看位置';
  }
}

String inspectionRecordKindLabel(InspectionRecordKind kind) {
  switch (kind) {
    case InspectionRecordKind.defect:
      return '缺失';
    case InspectionRecordKind.observation:
      return '現況';
  }
}

class InspectionRecord {
  final String id;
  final InspectionRecordKind kind;
  final InspectionEntryFlow entryFlow;
  final InspectionLocation location;
  final String category;
  final String subCategory;
  final String description;
  final String filename;
  final String localPath;
  final String? uploadedUrl;
  final String source;
  final DateTime? capturedAt;

  const InspectionRecord({
    required this.id,
    required this.kind,
    required this.entryFlow,
    required this.location,
    required this.category,
    required this.subCategory,
    required this.description,
    required this.filename,
    required this.localPath,
    required this.source,
    this.uploadedUrl,
    this.capturedAt,
  });

  InspectionRecord copyWith({
    String? id,
    InspectionRecordKind? kind,
    InspectionEntryFlow? entryFlow,
    InspectionLocation? location,
    String? category,
    String? subCategory,
    String? description,
    String? filename,
    String? localPath,
    String? uploadedUrl,
    String? source,
    DateTime? capturedAt,
    bool clearUploadedUrl = false,
  }) => InspectionRecord(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    entryFlow: entryFlow ?? this.entryFlow,
    location: location ?? this.location,
    category: category ?? this.category,
    subCategory: subCategory ?? this.subCategory,
    description: description ?? this.description,
    filename: filename ?? this.filename,
    localPath: localPath ?? this.localPath,
    source: source ?? this.source,
    uploadedUrl: clearUploadedUrl ? null : (uploadedUrl ?? this.uploadedUrl),
    capturedAt: capturedAt ?? this.capturedAt,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'kind': kind.name,
    'entryFlow': entryFlow.name,
    'location': location.toMap(),
    'category': category,
    'subCategory': subCategory,
    'description': description,
    'filename': filename,
    'localPath': localPath,
    'uploadedUrl': uploadedUrl,
    'source': source,
    'capturedAt': capturedAt?.toIso8601String(),
  };

  factory InspectionRecord.fromMap(Map<String, dynamic> map) =>
      InspectionRecord(
        id: map['id'] as String? ?? '',
        kind: InspectionRecordKind.values.byName(
          map['kind'] as String? ?? InspectionRecordKind.observation.name,
        ),
        entryFlow: InspectionEntryFlow.values.byName(
          map['entryFlow'] as String? ?? InspectionEntryFlow.defectFirst.name,
        ),
        location: InspectionLocation.fromMap(
          Map<String, dynamic>.from(map['location'] as Map? ?? const {}),
        ),
        category: map['category'] as String? ?? '',
        subCategory: map['subCategory'] as String? ?? '',
        description: map['description'] as String? ?? '',
        filename: map['filename'] as String? ?? '',
        localPath: map['localPath'] as String? ?? '',
        uploadedUrl: map['uploadedUrl'] as String?,
        source: map['source'] as String? ?? '',
        capturedAt: DateTime.tryParse(map['capturedAt'] as String? ?? ''),
      );

  bool get isUploaded => uploadedUrl != null && uploadedUrl!.trim().isNotEmpty;

  String get flowLabel => inspectionEntryFlowLabel(entryFlow);

  String get kindLabel => inspectionRecordKindLabel(kind);

  String get categoryLabel {
    final trimmed = category.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return kind == InspectionRecordKind.defect ? '未分類缺失' : '未分類現況';
  }

  String get title {
    if (subCategory.trim().isNotEmpty) return subCategory.trim();
    if (category.trim().isNotEmpty) return category.trim();
    if (location.stair.trim().isNotEmpty && location.floor.trim().isNotEmpty) {
      return '${location.stair.trim()} ${location.floor.trim()}';
    }
    if (location.stair.trim().isNotEmpty) return location.stair.trim();
    return kind == InspectionRecordKind.defect ? '缺失照片' : '現況照片';
  }
}
