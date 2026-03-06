// Phase 1 — 缺失選單定義 (defect-module-guide.md §3 + CLAUDE.md §6)

// ── 行動端拍攝用：2 層平坦結構 ──────────────────────────────────────

/// 缺失主類別（行動端拍攝選單用）
class DefectCategory {
  final String id;
  final String name;
  final String icon;
  final List<String> subCategories;

  const DefectCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.subCategories,
  });
}

/// 行動端拍攝選單（2 層）— 對應 CLAUDE.md §6 H2 類缺失
const List<DefectCategory> kDefectCategories = [
  DefectCategory(
    id: 'plan',
    name: '與竣工圖不相符',
    icon: '📐',
    subCategories: ['不符', '缺漏', '變更'],
  ),
  DefectCategory(
    id: 'exit',
    name: '避難層出入口',
    icon: '🚶',
    subCategories: ['尺寸不符', '阻塞', '應設而未設防火門', '應外開而未外開'],
  ),
  DefectCategory(
    id: 'stair',
    name: '直通樓梯',
    icon: '🪜',
    subCategories: ['尺寸不符', '阻塞', '私設門扇', '拆除或封閉'],
  ),
  DefectCategory(
    id: 'fire_door',
    name: '防火門',
    icon: '🚪',
    subCategories: ['損壞', '遭拆除', '門弓器損壞', '未安裝門弓器', '設門檻'],
  ),
  DefectCategory(
    id: 'safe_stair',
    name: '安全梯',
    icon: '🔥',
    subCategories: [
      '防火區劃破壞',
      '裝修材料不符',
      '戶外安全梯開口封閉',
      '開口距離不足',
    ],
  ),
];

// ── 後台 Firestore 初始資料：三層樹狀結構（供 admin seedDefectTreeIfEmpty 使用）

/// 缺失選單樹節點（後台 Firestore 種子資料用）
class DefectNode {
  final String name;
  final List<DefectNode> children;

  const DefectNode(this.name, [this.children = const []]);

  bool get isLeaf => children.isEmpty;
}

/// 缺失選單初始資料（H2 類，三層）
const List<DefectNode> kDefectsInitial = [
  DefectNode('與竣工圖不相符'),
  DefectNode('避難層出入口', [
    DefectNode('尺寸不符'),
    DefectNode('阻塞'),
    DefectNode('應設而未設防火門'),
    DefectNode('應外開而未外開'),
  ]),
  DefectNode('直通樓梯', [
    DefectNode('尺寸不符'),
    DefectNode('阻塞'),
    DefectNode('私設門扇與樓梯迴轉半徑相交'),
    DefectNode('拆除或封閉'),
  ]),
  DefectNode('安全梯', [
    DefectNode('防火門', [
      DefectNode('損壞'),
      DefectNode('遭拆除'),
      DefectNode('門弓器損壞'),
      DefectNode('未安裝門弓器'),
      DefectNode('設門檻'),
    ]),
    DefectNode('防火區劃破壞'),
    DefectNode('裝修材料不符'),
    DefectNode('戶外安全梯開口封閉'),
    DefectNode('開口距離其他開口距離不足'),
  ]),
];

/// 取得所有葉節點路徑列表（後台 admin tree widget 用）
List<List<String>> flattenDefectPaths(
    List<DefectNode> nodes, [List<String> prefix = const []]) {
  final result = <List<String>>[];
  for (final node in nodes) {
    final path = [...prefix, node.name];
    if (node.isLeaf) {
      result.add(path);
    } else {
      result.addAll(flattenDefectPaths(node.children, path));
    }
  }
  return result;
}
