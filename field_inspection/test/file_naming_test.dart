// Phase 1 — Unit tests for file_naming.dart (CLAUDE.md §7 + defect-module-guide.md §4)
import 'package:flutter_test/flutter_test.dart';
import 'package:field_inspection/core/utils/file_naming.dart';

void main() {
  group('floorDisplay', () {
    test('地上整數 → 加 F', () {
      expect(floorDisplay('2'), '2F');
      expect(floorDisplay('1'), '1F');
      expect(floorDisplay('10'), '10F');
    });

    test('地下 B 格式 → 加 F', () {
      expect(floorDisplay('B1'), 'B1F');
      expect(floorDisplay('B2'), 'B2F');
      expect(floorDisplay('B10'), 'B10F');
    });

    test('已有 F 後綴 → 不重複加', () {
      expect(floorDisplay('2F'), '2F');
      expect(floorDisplay('B1F'), 'B1F');
    });

    test('頂樓特例 R → RF', () {
      expect(floorDisplay('R'), 'RF');
    });

    test('空字串 → 空字串', () {
      expect(floorDisplay(''), '');
    });

    test('小寫輸入 → 大寫輸出', () {
      expect(floorDisplay('b1'), 'B1F');
      expect(floorDisplay('b1f'), 'B1F');
    });
  });

  group('adjFloor', () {
    // 地上往上
    test('地上 +1', () {
      expect(adjFloor('3', 1), '4');
      expect(adjFloor('1', 1), '2');
      expect(adjFloor('9', 1), '10');
    });

    // 地上往下（穿越 0 → 地下）
    test('1F 往下 → B1', () {
      expect(adjFloor('1', -1), 'B1');
    });

    test('地上往下不穿越', () {
      expect(adjFloor('3', -1), '2');
      expect(adjFloor('2', -1), '1');
    });

    // 地下往下
    test('地下 -1', () {
      expect(adjFloor('B1', -1), 'B2');
      expect(adjFloor('B2', -1), 'B3');
    });

    // 地下往上（穿越 0 → 地上）
    test('B1F 往上 → 1', () {
      expect(adjFloor('B1', 1), '1');
    });

    test('地下往上不穿越', () {
      expect(adjFloor('B3', 1), 'B2');
      expect(adjFloor('B2', 1), 'B1');
    });

    // 帶 F 後綴的輸入
    test('帶 F 後綴也能正確計算', () {
      expect(adjFloor('2F', 1), '3');
      expect(adjFloor('B1F', -1), 'B2');
      expect(adjFloor('1F', -1), 'B1');
    });

    // 空字串
    test('空字串往上 → 1', () {
      expect(adjFloor('', 1), '1');
    });

    test('空字串往下 → B1', () {
      expect(adjFloor('', -1), 'B1');
    });
  });

  group('buildShenbFilename', () {
    test('第 1 張申報照片命名', () {
      expect(buildShenbFilename(1, '外觀', 1), 'U2_1外觀_1.JPG');
      expect(buildShenbFilename(2, '避難層出入口', 1), 'U2_2避難層出入口_1.JPG');
      expect(buildShenbFilename(13, 'EV', 1), 'U2_13EV_1.JPG');
    });
  });

  group('buildShenbMultiFilename', () {
    test('多張第 1 張（其實是 photo index 2）→ 無序號', () {
      expect(buildShenbMultiFilename('外觀', 1), '多_外觀.JPG');
    });

    test('多張後續 → 有序號', () {
      expect(buildShenbMultiFilename('外觀', 2), '多_外觀1.JPG');
      expect(buildShenbMultiFilename('外觀', 3), '多_外觀2.JPG');
    });
  });

  group('buildArFilename', () {
    test('AR 檔名', () {
      expect(buildArFilename('U91', '進出口一'), 'U91進出口一.JPG');
      expect(buildArFilename('U92', '進出口二'), 'U92進出口二.JPG');
    });
  });

  group('buildStairFilename', () {
    test('樓梯照片檔名', () {
      expect(buildStairFilename('1'), '1F.JPG');
      expect(buildStairFilename('B1'), 'B1F.JPG');
      expect(buildStairFilename('3'), '3F.JPG');
      expect(buildStairFilename('1F'), '1F.JPG');
    });
  });

  // ── buildDefectFilename（新格式：含 subCategory）────────────────
  // defect-module-guide.md §4
  group('buildDefectFilename', () {
    test('有樓層和空間', () {
      expect(buildDefectFilename(3, '門弓器損壞', '2', '西側'), '03_門弓器損壞_2F_西側.JPG');
      expect(buildDefectFilename(1, '損壞', '2', '西側'), '01_損壞_2F_西側.JPG');
      expect(
        buildDefectFilename(10, '門弓器損壞', 'B1', '入口'),
        '10_門弓器損壞_B1F_入口.JPG',
      );
      expect(
        buildDefectFilename(10, '門弓器損壞', 'B1', '入口', building: 'A棟'),
        '10_門弓器損壞_A棟_B1F_入口.JPG',
      );
    });

    test('有樓層無空間', () {
      expect(buildDefectFilename(5, '損壞', '3', null), '05_損壞_3F.JPG');
      expect(buildDefectFilename(5, '損壞', '3', ''), '05_損壞_3F.JPG');
    });

    test('無樓層有空間', () {
      expect(buildDefectFilename(2, '損壞', null, '東側'), '02_損壞_東側.JPG');
      expect(buildDefectFilename(2, '損壞', '', '東側'), '02_損壞_東側.JPG');
    });

    test('無樓層無空間（只有 subCategory）', () {
      expect(buildDefectFilename(1, '損壞', null, null), '01_損壞.JPG');
      expect(buildDefectFilename(1, '門弓器損壞', '', ''), '01_門弓器損壞.JPG');
    });

    test('序號 padding', () {
      expect(buildDefectFilename(1, '損壞', '1', ''), '01_損壞_1F.JPG');
      expect(buildDefectFilename(9, '損壞', '1', ''), '09_損壞_1F.JPG');
      expect(buildDefectFilename(10, '損壞', '1', ''), '10_損壞_1F.JPG');
    });

    test('頂樓 R → RF', () {
      expect(buildDefectFilename(1, '損壞', 'R', '入口'), '01_損壞_RF_入口.JPG');
    });
  });

  // ── buildDefectPath ────────────────────────────────────────────
  group('buildDefectPath', () {
    test('完整路徑', () {
      expect(
        buildDefectPath('防火門', 3, '門弓器損壞', '2', '西側'),
        '缺失/防火門/03_門弓器損壞_2F_西側.JPG',
      );
      expect(
        buildDefectPath('防火門', 3, '門弓器損壞', '2', '西側', building: 'B棟'),
        '缺失/防火門/03_門弓器損壞_B棟_2F_西側.JPG',
      );
    });

    test('無 floor / space', () {
      expect(
        buildDefectPath('避難層出入口', 1, '阻塞', null, null),
        '缺失/避難層出入口/01_阻塞.JPG',
      );
    });
  });

  // ── buildDefectFolderPath ──────────────────────────────────────
  group('buildDefectFolderPath', () {
    test('一般類別', () {
      expect(buildDefectFolderPath('防火門'), '缺失/防火門/');
      expect(buildDefectFolderPath('避難層出入口'), '缺失/避難層出入口/');
    });

    test('空類別名稱', () {
      expect(buildDefectFolderPath(''), '缺失/');
    });
  });
}
