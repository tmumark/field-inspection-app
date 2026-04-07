// Phase 1 — 缺失照片 model (defect-module-guide.md §2)

class DefectPhoto {
  final int index; // 該類別內的流水號（1-based）
  final String category; // 主類別，e.g. '防火門'
  final String subCategory; // 子類別，e.g. '門弓器損壞'
  final String? building; // 棟別，e.g. 'A棟'
  final String? stair; // 樓梯名稱，e.g. 'A梯'
  final String? floor; // 顯示用樓層，e.g. '2F'（已經過 floorDisplay）
  final String? space; // 空間說明，e.g. '西側'
  final String? description; // 缺失文字說明
  final String filename; // 完整檔名，e.g. '03_A棟_2F_西側.JPG'
  final String uri; // 本機照片路徑
  final String? uploadedUrl; // Firebase Storage URL
  final double? gpsLat;
  final double? gpsLng;

  const DefectPhoto({
    required this.index,
    required this.category,
    required this.subCategory,
    this.building,
    this.stair,
    this.floor,
    this.space,
    this.description,
    required this.filename,
    required this.uri,
    this.uploadedUrl,
    this.gpsLat,
    this.gpsLng,
  });

  DefectPhoto copyWith({
    int? index,
    String? category,
    String? subCategory,
    String? building,
    String? stair,
    String? floor,
    String? space,
    String? description,
    String? filename,
    String? uri,
    String? uploadedUrl,
    double? gpsLat,
    double? gpsLng,
  }) => DefectPhoto(
    index: index ?? this.index,
    category: category ?? this.category,
    subCategory: subCategory ?? this.subCategory,
    building: building ?? this.building,
    stair: stair ?? this.stair,
    floor: floor ?? this.floor,
    space: space ?? this.space,
    description: description ?? this.description,
    filename: filename ?? this.filename,
    uri: uri ?? this.uri,
    uploadedUrl: uploadedUrl ?? this.uploadedUrl,
    gpsLat: gpsLat ?? this.gpsLat,
    gpsLng: gpsLng ?? this.gpsLng,
  );

  Map<String, dynamic> toMap() => {
    'index': index,
    'category': category,
    'subCategory': subCategory,
    if (building != null) 'building': building,
    if (stair != null) 'stair': stair,
    if (floor != null) 'floor': floor,
    if (space != null) 'space': space,
    if (description != null) 'description': description,
    'filename': filename,
    'uri': uri,
    if (uploadedUrl != null) 'uploadedUrl': uploadedUrl,
    if (gpsLat != null) 'gpsLat': gpsLat,
    if (gpsLng != null) 'gpsLng': gpsLng,
  };

  factory DefectPhoto.fromMap(Map<String, dynamic> m) => DefectPhoto(
    index: m['index'] as int,
    category: m['category'] as String,
    subCategory: m['subCategory'] as String,
    building: m['building'] as String?,
    stair: m['stair'] as String?,
    floor: m['floor'] as String?,
    space: m['space'] as String?,
    description: m['description'] as String?,
    filename: m['filename'] as String,
    uri: m['uri'] as String,
    uploadedUrl: m['uploadedUrl'] as String?,
    gpsLat: (m['gpsLat'] as num?)?.toDouble(),
    gpsLng: (m['gpsLng'] as num?)?.toDouble(),
  );

  bool get isUploaded => uploadedUrl != null;

  /// 資料夾路徑：缺失/{category}/
  String get folderPath => '缺失/$category/';
}
