import 'package:field_inspection/models/defect_photo.dart';
import 'package:field_inspection/models/inspection_record.dart';
import 'package:field_inspection/models/stair_model.dart';
import 'package:field_inspection/providers/inspection_record_provider.dart';
import 'package:field_inspection/providers/stair_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'buildInspectionRecords merges defect-first and location-first photos',
    () {
      final records = buildInspectionRecords(
        defectPhotos: const [
          DefectPhoto(
            index: 1,
            category: '防火門',
            subCategory: '門扇損壞',
            building: 'A棟',
            stair: 'A梯',
            floor: '2F',
            space: '梯廳',
            filename: '01_A棟_2F_梯廳.JPG',
            uri: '/tmp/defect.jpg',
          ),
        ],
        stairPhotoMap: const {
          'A棟||A梯/2F': [
            StairPhotoRecord(
              localPath: '/tmp/stair.jpg',
              filename: 'A棟_2F.JPG',
              takenAt: '2026-03-12T09:30:00.000',
            ),
          ],
        },
      );

      expect(records, hasLength(2));

      final defect = records.firstWhere((record) => record.source == 'defect');
      expect(defect.kind, InspectionRecordKind.defect);
      expect(defect.entryFlow, InspectionEntryFlow.defectFirst);
      expect(defect.location.label, 'A棟 / A梯 / 2F / 梯廳');

      final stair = records.firstWhere((record) => record.source == 'stair');
      expect(stair.kind, InspectionRecordKind.observation);
      expect(stair.entryFlow, InspectionEntryFlow.locationFirst);
      expect(stair.location.label, 'A棟 / A梯 / 2F');
    },
  );

  test('buildInspectionDistribution summarizes categories and coverage', () {
    final records = buildInspectionRecords(
      defectPhotos: const [
        DefectPhoto(
          index: 1,
          category: '防火門',
          subCategory: '門扇損壞',
          building: 'A棟',
          floor: '2F',
          space: '梯廳',
          filename: '01_A棟_2F_梯廳.JPG',
          uri: '/tmp/defect_1.jpg',
        ),
        DefectPhoto(
          index: 2,
          category: '防火門',
          subCategory: '閉門器損壞',
          building: 'A棟',
          floor: '3F',
          space: '右側',
          filename: '02_A棟_3F_右側.JPG',
          uri: '/tmp/defect_2.jpg',
        ),
      ],
      stairPhotoMap: const {
        'A棟||A梯/2F': [
          StairPhotoRecord(
            localPath: '/tmp/stair.jpg',
            filename: 'A棟_2F.JPG',
            takenAt: '2026-03-12T09:30:00.000',
          ),
        ],
      },
    );

    final distribution = buildInspectionDistribution(
      records: records,
      stairs: const [
        Stair(
          name: 'A梯',
          building: 'A棟',
          top: 3,
          bottom: -1,
          floorsDone: {'2F': true},
        ),
      ],
    );

    expect(distribution.totalRecords, 3);
    expect(distribution.defectRecords, 2);
    expect(distribution.observationRecords, 1);
    expect(distribution.defectFirstRecords, 2);
    expect(distribution.locationFirstRecords, 1);
    expect(distribution.stairCount, 1);
    expect(distribution.stairFloorTotal, 4);
    expect(distribution.stairFloorDone, 1);

    final category = distribution.byCategory.firstWhere(
      (bucket) => bucket.label == '防火門',
    );
    expect(category.total, 2);
    expect(category.uniqueLocations, 2);

    final building = distribution.byBuilding.firstWhere(
      (bucket) => bucket.label == 'A棟',
    );
    expect(building.total, 3);

    final location = distribution.byLocation.firstWhere(
      (bucket) => bucket.label == 'A棟 / A梯 / 2F',
    );
    expect(location.observationCount, 1);
  });

  test('parseStairPhotoKey keeps legacy keys compatible', () {
    final parsed = parseStairPhotoKey('南梯/B1F');

    expect(parsed.building, '');
    expect(parsed.stairName, '南梯');
    expect(parsed.floor, 'B1F');
  });
}
