# 缺失模組實作指南
> 給新 AI 照抄用。本文描述「現場紀錄 App」缺失（Defect）功能的完整架構與實作細節。

---

## 1. 模組定位

缺失模組讓檢查人員在現場拍下問題照片，並立即為每張照片標記「空間說明」與「樓層」，最終產生命名正確的 ZIP 資料夾。

**核心 UX 規則（不可妥協）：**
1. 拍完照片後，LabelPanel **自動從下方滑入**，不需手動觸發。
2. 樓層值在連續拍攝間**持續保留**（跨 shot）；空間欄每次**清空**。
3. 點縮圖可**重新開啟 Panel 編輯**已存照片（edit mode）。
4. 檔名格式：`空間在右、樓層在左`（`03_門弓器_2F_西側.jpg`）。

---

## 2. 資料模型

```typescript
// src/store/defectStore.ts
export interface DefectPhoto {
  index: number;        // 該類別內的流水號（1-based）
  category: string;     // 主類別，e.g. '防火門'
  subCategory: string;  // 子類別，e.g. '門弓器'
  floor?: string;       // 顯示用樓層，e.g. '2F'、'B1F'（由 floorDisplay 組出）
  space?: string;       // 空間說明，e.g. '西側'
  filename: string;     // 最終組合的完整檔名
  uri: string;          // 本機照片路徑
  takenAt: string;      // ISO timestamp
}
```

---

## 3. 常數定義

```typescript
// src/constants/slots.ts — DEFECT_CATEGORIES
export const DEFECT_CATEGORIES = [
  { id: 'defect_plan', name: '竣工圖不相符', icon: '📐', subCategories: ['不符', '缺漏', '變更'] },
  { id: 'defect_exit', name: '避難層出入口', icon: '🚶', subCategories: ['堵塞', '損壞', '設鎖'] },
  { id: 'defect_deco', name: '裝修不符',     icon: '🎨', subCategories: ['材料不符', '施工不良'] },
  { id: 'defect_door', name: '防火門',       icon: '🚪', subCategories: ['門弓器', '損壞', '拆除', '設鎖'] },
] as const;
```

---

## 4. 檔案命名規則

```typescript
// src/utils/fileNaming.ts

// 規則：padded(2碼)_subCategory[_floor][_space].jpg
// 注意：ZIP 內檔名 floor 在前、space 在後（UI 擺放相反，那是輸入框位置）
buildDefectFilename(3, '門弓器', '2F', '西側') → '03_門弓器_2F_西側.jpg'
buildDefectFilename(1, '損壞')                 → '01_損壞.jpg'
buildDefectFilename(2, '損壞', '1F', '')       → '02_損壞_1F.jpg'

// ZIP 內完整路徑：
buildDefectPath('防火門', 3, '門弓器', '2F', '西側')
  → '缺失/防火門/03_門弓器_2F_西側.jpg'
```

### 樓層相關工具函式（均在 `src/utils/fileNaming.ts`）

```typescript
// 輸入原始字串，輸出帶 F 的顯示字串
floorDisplay('2')   → '2F'
floorDisplay('B1')  → 'B1F'
floorDisplay('RF')  → 'RF'   // 頂樓特例，不加 F
floorDisplay('')    → ''

// 加減樓層，自動跳過 0
adjFloor('1',  -1)  → 'B1'
adjFloor('B1', -1)  → 'B2'
adjFloor('B1',  1)  → '1'
adjFloor('3',   1)  → '4'
```

---

## 5. Zustand Store

```typescript
// src/store/defectStore.ts（關鍵 state 欄位說明）

interface DefectState {
  photos: Record<string, DefectPhoto[]>;   // 鍵：caseId
  currentCategory: string | null;          // 目前正在拍的主類別
  currentSubCategory: string | null;       // 目前正在拍的子類別
  lastFloor: string;           // 跨 shot 保留的最後樓層（raw input，e.g. '2'）
  recentSpaces: string[];      // 最近用過的空間詞（上限5個）
  pendingEditFilename: string | null; // 列表頁點縮圖時設定，拍攝頁讀取後清空，用來開啟 edit mode
}

// 關鍵 actions
addPhoto(caseId, photo)           // 新增照片 + DB 寫入
removePhoto(caseId, filename)     // 刪除照片 + DB 刪除
updatePhotoAll(caseId, oldFilename, { floor, space, filename })  // 編輯時同時更新標籤與檔名
setCurrentContext(category, subCategory)  // 切換目前拍攝類別
setLastFloor(floor)               // 更新持續樓層值
addRecentSpace(space)             // 更新最近空間 chips（去重，保留5個）
setPendingEditFilename(filename)  // 列表頁 → 拍攝頁的 edit mode 觸發器
nextIndex(caseId, category)       // 該類別下一張的流水號
hydrateAll()                      // 從 SQLite 還原所有資料（App 啟動時呼叫）
```

---

## 6. SQLite（Phase 2 持久化）

```sql
-- src/db/defectDb.ts 對應的 table schema
CREATE TABLE IF NOT EXISTS defect_photos (
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  case_id      TEXT NOT NULL,
  photo_index  INTEGER NOT NULL,
  category     TEXT NOT NULL,
  sub_category TEXT NOT NULL,
  floor        TEXT,               -- nullable
  space        TEXT,               -- nullable
  filename     TEXT NOT NULL,
  uri          TEXT NOT NULL,
  taken_at     TEXT NOT NULL,
  UNIQUE (case_id, filename)       -- filename 在同一案件內唯一
);
```

```typescript
// src/db/defectDb.ts 提供的函式
saveDefectPhoto(caseId, photo)                         // INSERT OR REPLACE（依 filename）
deleteDefectPhoto(caseId, filename)                    // DELETE
updateDefectPhoto(caseId, oldFilename, { floor, space, filename })  // UPDATE
loadAllDefectPhotos() → Promise<Record<string, DefectPhoto[]>>      // 全案件載入
```

**注意：** `updateDefectPhoto` 需同時更新 `filename`（可能因樓層/空間改變而變），以及 `floor`、`space`。

---

## 7. 導航路由

```
app/case/[id]/defect/index.tsx   → DefectListScreen
app/case/[id]/defect/shoot.tsx   → DefectShootScreen
```

從 DefectListScreen 進入 DefectShootScreen 的方法有三種：

| 入口 | 操作 | 效果 |
|------|------|------|
| 右上角「📷 拍」按鈕 | `router.push(…/defect/shoot)` | 拍新照（使用 `currentCategory/SubCategory`） |
| 點主類別 card | `setCurrentContext(cat, firstSub)` + push | 切換類別後進拍攝 |
| 點子類別 chip | `setCurrentContext(cat, sub)` + push | 指定子類別後進拍攝 |
| 點照片縮圖 | `setCurrentContext` + `setPendingEditFilename(filename)` + push | 進入 edit mode |

---

## 8. DefectListScreen 結構

```
SafeAreaView
├── 狀態列
├── 導覽列（← 標題 📷拍 按鈕）
└── ScrollView
    ├── catGrid — 4 個類別 card（2欄 flexWrap）
    │   每卡顯示：icon / 類別名 / 已拍張數
    │   active card：紅框 + 淡紅底
    ├── [active category 展開區]
    │   ├── subChips — 子類別 chips（有照片者變紅色）
    │   └── photoGrid — 已拍照片縮圖（3欄 30%）
    │       每格：照片縮圖 / ✏️ 小圖示 / 底部檔名
    │       最後一格：虛線框 📷 新增按鈕
    └── [empty state 文字]
```

---

## 9. DefectShootScreen 結構

```
SafeAreaView
├── 狀態列
├── 導覽列（← 類別/子類別 完成 按鈕）
├── ctxBar — 目前缺失類別/子類別徽章 + 換› 按鈕
├── qsRow — 子類別 horizontal chips（快速切換用）
├── stripWrap — 已拍縮圖橫排 + 📷 新增格
├── shootArea — 空白佔位（顯示提示文字）
├── shootBottom — 📷 拍攝 大按鈕
├── [overlayDim] — panel 開啟時，遮住底層（點可 skip）
└── [LabelPanel] — Animated.View，position: absolute，bottom: 0
```

---

## 10. LabelPanel 實作細節（最複雜部分）

### 10.1 動畫

```typescript
// 使用 react-native-reanimated v3
const panelY = useSharedValue(600);      // 初始在畫面外（translateY 600）
const keyboardOffset = useSharedValue(0); // 鍵盤高度偏移

// 開啟：translateY 600 → 0，duration 280ms，cubic-bezier(0.25,0.8,0.25,1)
// 關閉：translateY 0 → 600，same easing

// 鍵盤浮起：監聽 keyboardWillShow/Hide，動態調整 bottom 值
const panelAnimStyle = useAnimatedStyle(() => ({
  transform: [{ translateY: panelY.value }],
  bottom: keyboardOffset.value,
}));

// 關閉動畫完成（280ms）後才清空 pendingUri、spaceInput、editingPhoto
// 避免 panel 收起過程中畫面內容消失
```

### 10.2 自動 focus

```typescript
// 開啟 panel 後 focus 空間輸入框
// 使用 InteractionManager.runAfterInteractions 而非 setTimeout
// 確保所有動畫互動完畢後再 focus
InteractionManager.runAfterInteractions(() => {
  spaceInputRef.current?.focus();
});
```

### 10.3 pointerEvents 處理

```tsx
// panel 關閉時設 pointerEvents="none"
// 否則 translateY 把 panel 推出畫面外，但 RN 的 touch area 不跟著縮小
// 會導致底層按鈕無法點擊
<Animated.View
  style={[styles.labelPanel, panelAnimStyle]}
  pointerEvents={panelOpen ? 'auto' : 'none'}
>
```

### 10.4 兩種模式：新照片 vs 編輯

| 狀態變數 | 新照片 mode | Edit mode |
|---------|------------|-----------|
| `pendingUri` | 剛拍的照片 URI | 已存照片的 URI（預覽用） |
| `editingPhoto` | `null` | `DefectPhoto` 物件 |
| panel 標題 | 「標記這張照片」 | 「✏️ 編輯標記」 |
| 跳過按鈕文字 | 「跳過」 | 「取消」 |
| 刪除按鈕 | 不顯示 | 顯示 🗑 |

**handleConfirm 邏輯：**
```typescript
if (editingPhoto) {
  // edit mode：只更新 floor、space、filename，不新增
  const newFilename = buildDefectFilename(editingPhoto.index, editingPhoto.subCategory, floorLabel, spaceInput)
  updatePhotoAll(caseId, editingPhoto.filename, { floor, space, filename: newFilename })
} else {
  // 新照片：用 nextIndex 取流水號，addPhoto 新增
  const idx = nextIndex(caseId, currentCategory)
  const filename = buildDefectFilename(idx, currentSubCategory, floorLabel, spaceInput)
  addPhoto(caseId, { index: idx, category, subCategory, floor, space, filename, uri: pendingUri, takenAt: ... })
}
setLastFloor(floorInput)           // 跨 shot 保留樓層
if (spaceInput.trim()) addRecentSpace(spaceInput.trim())
closePanel()
```

**handleSkip 邏輯（新照片 mode）：**
```typescript
// skip 時仍要存照片，只是不帶 floor/space 標籤
addPhoto(caseId, { ..., filename: buildDefectFilename(idx, subCategory), uri: pendingUri })
closePanel()
```

**handleSkip（edit mode）：** 直接 `closePanel()`，不做任何修改。

### 10.5 從列表頁開啟 edit mode

```typescript
// 列表頁點縮圖時：
setCurrentContext(photo.category, photo.subCategory)
setPendingEditFilename(photo.filename)
router.push(`/case/${caseId}/defect/shoot`)

// 拍攝頁 useEffect：
useEffect(() => {
  if (!pendingEditFilename) return
  const photo = casePhotos.find(p => p.filename === pendingEditFilename)
  if (photo) {
    setPendingEditFilename(null)
    setTimeout(() => handleEditPhoto(photo), 150)  // 等畫面 mount 完才開 panel
  }
}, [pendingEditFilename])
```

---

## 11. 樓層輸入規格

```
輸入框值（raw）：純數字字串或 'B1'/'B2'/'RF'
  '2'  → 顯示 '2F'
  'B1' → 顯示 'B1F'
  'RF' → 顯示 'RF'（頂樓特例）

－按鈕：adjFloor(current, -1)
＋按鈕：adjFloor(current, +1)
樓層顯示標籤（即時）：floorDisplay(floorInput)

// 送出時才轉成顯示格式存入 photo.floor
const floorLabel = floorDisplay(floorInput)  // '' 代表無樓層資訊
```

---

## 12. 最近空間 chips 規格

```typescript
// recentSpaces：最多 5 個，新的排前面，自動去重
addRecentSpace(space):
  filtered = recentSpaces.filter(sp => sp !== space)
  recentSpaces = [space, ...filtered].slice(0, 5)

// 點 chip 時：append 到現有 spaceInput（不覆蓋，讓使用者可以組合）
setSpaceInput(prev => prev + sp)
spaceInputRef.current?.focus()
```

---

## 13. 即時檔名預覽

Panel 內所有輸入都即時反映在預覽行：

```typescript
const previewIndex   = editingPhoto ? editingPhoto.index : nextIndex(caseId, currentCategory)
const previewSubCat  = editingPhoto ? editingPhoto.subCategory : currentSubCategory
const previewFloor   = floorDisplay(floorInput)
const previewFilename = buildDefectFilename(previewIndex, previewSubCat, previewFloor || undefined, spaceInput || undefined)
// 完整路徑顯示：`📁 缺失/${currentCategory}/${previewFilename}`
```

---

## 14. 設計 Token（缺失模組用色）

```typescript
// 主色：red (#ef4444)
// 不同於申報(amber)、AR(blue)、樓梯(green)，缺失統一用紅色
border active:    rgba(239,68,68,0.3)
bg active:        rgba(239,68,68,0.08) ~ rgba(239,68,68,0.12)
label panel top:  rgba(245,158,11,0.4)   // amber 的金邊（品牌一致性）
```

---

## 15. 完整檔案清單

| 路徑 | 職責 |
|------|------|
| `src/constants/slots.ts` | `DEFECT_CATEGORIES` 定義 |
| `src/utils/fileNaming.ts` | `buildDefectFilename`, `buildDefectPath`, `floorDisplay`, `adjFloor` |
| `src/store/defectStore.ts` | Zustand store，所有 state + actions |
| `src/db/defectDb.ts` | SQLite CRUD（save/delete/update/loadAll） |
| `app/case/[id]/defect/index.tsx` | DefectListScreen |
| `app/case/[id]/defect/shoot.tsx` | DefectShootScreen + LabelPanel |
