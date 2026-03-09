// Phase 1 — Slot definitions (CLAUDE.md §5)

/// 申報項目 slot 定義（簡易案件 7 項）
const List<Map<String, dynamic>> kSlotsSimple = [
  {'index': 1, 'name': '外觀'},
  {'index': 2, 'name': '避難層出入口'},
  {'index': 3, 'name': '直通樓梯'},
  {'index': 4, 'name': '直通樓梯安全梯'},
  {'index': 5, 'name': '緊急發電機'},
  {'index': 6, 'name': '避雷針'},
  {'index': 7, 'name': 'EV'},
];

/// 申報項目 slot 定義（公共安全檢查 13 項）
const List<Map<String, dynamic>> kSlotsPublic = [
  {'index': 1, 'name': '外觀防火區劃'},
  {'index': 2, 'name': '避難層出入口'},
  {'index': 3, 'name': '防火區劃防火門窗'},
  {'index': 4, 'name': '內部裝修材料分間牆'},
  {'index': 5, 'name': '直通樓梯'},
  {'index': 6, 'name': '直通樓梯安全梯'},
  {'index': 7, 'name': '走廊'},
  {'index': 8, 'name': '緊急進口'},
  {'index': 9, 'name': '避雷設備'},
  {'index': 10, 'name': '緊急供電系統'},
  {'index': 11, 'name': '特殊供電'},
  {'index': 12, 'name': '燃燒設備'},
  {'index': 13, 'name': 'EV'},
];

/// AR 固定 4 個 slot
const List<Map<String, String>> kArSlots = [
  {'id': 'U91', 'label': '進出口一'},
  {'id': 'U92', 'label': '進出口二'},
  {'id': 'U93', 'label': '現場無積水'},
  {'id': 'U94', 'label': '基本照明'},
];
