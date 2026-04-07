import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/defect_photo.dart';
import '../models/inspection_record.dart';
import '../models/stair_model.dart';
import 'defect_provider.dart';
import 'stair_provider.dart';

class StairPhotoRef {
  final String building;
  final String stairName;
  final String floor;

  const StairPhotoRef({
    required this.building,
    required this.stairName,
    required this.floor,
  });
}

class InspectionBucket {
  final String label;
  final int total;
  final int defectCount;
  final int observationCount;
  final int uniqueLocations;

  const InspectionBucket({
    required this.label,
    required this.total,
    required this.defectCount,
    required this.observationCount,
    required this.uniqueLocations,
  });
}

class InspectionDistribution {
  final int totalRecords;
  final int defectRecords;
  final int observationRecords;
  final int defectFirstRecords;
  final int locationFirstRecords;
  final int stairCount;
  final int stairFloorTotal;
  final int stairFloorDone;
  final List<InspectionBucket> byCategory;
  final List<InspectionBucket> byBuilding;
  final List<InspectionBucket> byLocation;

  const InspectionDistribution({
    required this.totalRecords,
    required this.defectRecords,
    required this.observationRecords,
    required this.defectFirstRecords,
    required this.locationFirstRecords,
    required this.stairCount,
    required this.stairFloorTotal,
    required this.stairFloorDone,
    required this.byCategory,
    required this.byBuilding,
    required this.byLocation,
  });

  bool get hasAnyData => totalRecords > 0 || stairFloorTotal > 0;
}

final inspectionRecordsProvider =
    Provider.family<List<InspectionRecord>, String>((ref, caseId) {
      final defectPhotos = ref.watch(defectPhotosProvider(caseId));
      final stairPhotoMap = ref.watch(stairPhotosProvider(caseId));
      return buildInspectionRecords(
        defectPhotos: defectPhotos,
        stairPhotoMap: stairPhotoMap,
      );
    });

final inspectionDistributionProvider =
    Provider.family<InspectionDistribution, String>((ref, caseId) {
      final records = ref.watch(inspectionRecordsProvider(caseId));
      final stairs = ref.watch(stairsProvider(caseId));
      return buildInspectionDistribution(records: records, stairs: stairs);
    });

List<InspectionRecord> buildInspectionRecords({
  required List<DefectPhoto> defectPhotos,
  required Map<String, List<StairPhotoRecord>> stairPhotoMap,
}) {
  final records = <InspectionRecord>[
    for (final photo in defectPhotos) inspectionRecordFromDefectPhoto(photo),
  ];

  stairPhotoMap.forEach((key, photos) {
    final ref = parseStairPhotoKey(key);
    for (final entry in photos.asMap().entries) {
      records.add(
        inspectionRecordFromStairPhoto(
          photoRef: ref,
          photo: entry.value,
          order: entry.key,
        ),
      );
    }
  });

  records.sort((a, b) {
    final aTime = a.capturedAt;
    final bTime = b.capturedAt;
    if (aTime != null && bTime != null) {
      return bTime.compareTo(aTime);
    }
    if (aTime != null) return -1;
    if (bTime != null) return 1;
    return a.filename.compareTo(b.filename);
  });
  return records;
}

InspectionRecord inspectionRecordFromDefectPhoto(DefectPhoto photo) {
  return InspectionRecord(
    id: 'defect:${photo.filename}',
    kind: InspectionRecordKind.defect,
    entryFlow: InspectionEntryFlow.defectFirst,
    location: InspectionLocation(
      building: photo.building ?? '',
      stair: photo.stair ?? '',
      floor: photo.floor ?? '',
      space: photo.space ?? '',
    ),
    category: photo.category,
    subCategory: photo.subCategory,
    description: photo.description ?? '',
    filename: photo.filename,
    localPath: photo.uri,
    uploadedUrl: photo.uploadedUrl,
    source: 'defect',
  );
}

InspectionRecord inspectionRecordFromStairPhoto({
  required StairPhotoRef photoRef,
  required StairPhotoRecord photo,
  required int order,
}) {
  return InspectionRecord(
    id: 'stair:${photoRef.building}||${photoRef.stairName}||${photoRef.floor}||${photo.filename}||$order',
    kind: InspectionRecordKind.observation,
    entryFlow: InspectionEntryFlow.locationFirst,
    location: InspectionLocation(
      building: photoRef.building,
      stair: photoRef.stairName,
      floor: photoRef.floor,
    ),
    category: '',
    subCategory: '',
    description: '',
    filename: photo.filename,
    localPath: photo.localPath,
    source: 'stair',
    capturedAt: DateTime.tryParse(photo.takenAt),
  );
}

StairPhotoRef parseStairPhotoKey(String key) {
  final separator = key.indexOf('||');
  if (separator >= 0) {
    final building = key.substring(0, separator).trim();
    final tail = key.substring(separator + 2);
    final slash = tail.indexOf('/');
    if (slash <= 0) {
      return StairPhotoRef(building: building, stairName: tail, floor: '');
    }
    return StairPhotoRef(
      building: building,
      stairName: tail.substring(0, slash),
      floor: tail.substring(slash + 1),
    );
  }

  final slash = key.indexOf('/');
  if (slash <= 0) {
    return StairPhotoRef(building: '', stairName: key, floor: '');
  }
  return StairPhotoRef(
    building: '',
    stairName: key.substring(0, slash),
    floor: key.substring(slash + 1),
  );
}

InspectionDistribution buildInspectionDistribution({
  required List<InspectionRecord> records,
  required List<Stair> stairs,
}) {
  final totalRecords = records.length;
  final defectRecords = records
      .where((record) => record.kind == InspectionRecordKind.defect)
      .length;
  final observationRecords = totalRecords - defectRecords;
  final defectFirstRecords = records
      .where((record) => record.entryFlow == InspectionEntryFlow.defectFirst)
      .length;
  final locationFirstRecords = totalRecords - defectFirstRecords;

  final categoryBuckets = _buildBuckets(
    records,
    (record) => record.categoryLabel,
  );
  final buildingBuckets = _buildBuckets(
    records,
    (record) => record.location.buildingLabel,
  );
  final locationBuckets = _buildBuckets(
    records,
    (record) => record.location.label,
  );

  return InspectionDistribution(
    totalRecords: totalRecords,
    defectRecords: defectRecords,
    observationRecords: observationRecords,
    defectFirstRecords: defectFirstRecords,
    locationFirstRecords: locationFirstRecords,
    stairCount: stairs.length,
    stairFloorTotal: stairs.fold<int>(
      0,
      (sum, stair) => sum + stair.totalFloors,
    ),
    stairFloorDone: stairs.fold<int>(0, (sum, stair) => sum + stair.doneCount),
    byCategory: categoryBuckets,
    byBuilding: buildingBuckets,
    byLocation: locationBuckets,
  );
}

List<InspectionBucket> _buildBuckets(
  List<InspectionRecord> records,
  String Function(InspectionRecord record) labelOf,
) {
  final grouped = <String, List<InspectionRecord>>{};
  for (final record in records) {
    grouped
        .putIfAbsent(labelOf(record), () => <InspectionRecord>[])
        .add(record);
  }

  final buckets = grouped.entries.map((entry) {
    final items = entry.value;
    final defectCount = items
        .where((record) => record.kind == InspectionRecordKind.defect)
        .length;
    final locations = items.map((record) => record.location.key).toSet();
    return InspectionBucket(
      label: entry.key,
      total: items.length,
      defectCount: defectCount,
      observationCount: items.length - defectCount,
      uniqueLocations: locations.length,
    );
  }).toList();

  buckets.sort((a, b) {
    final byTotal = b.total.compareTo(a.total);
    if (byTotal != 0) return byTotal;
    return a.label.compareTo(b.label);
  });
  return buckets;
}
