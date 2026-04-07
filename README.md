# 外勤人員拍攝 APP

建築物公安檢查外勤人員使用的拍照 APP，支援離線拍攝、GPS 定位、照片分類（申報/AR/樓梯/缺失）。

## 技術架構

- **Flutter** (Dart) — 跨平台行動應用框架
- **Firebase** — Auth / Firestore / Storage
- **Riverpod** — 狀態管理
- **sqflite** — 本地離線資料庫

## 功能

- 離線優先拍照功能（Offline-first photo capture）
- 案件管理與查詢
- 缺失分類與標記（申報/AR/樓梯/缺失）
- NAS 匯出功能
- 批次 Excel 匯入案件資料

## 專案結構

```
field_inspection/    主要 Flutter 應用程式
prototype/           HTML 原型與 Mockup
```

## 開發環境

1. 安裝 Flutter SDK
2. 進入 `field_inspection/` 目錄
3. 執行 `flutter pub get` 安裝相依套件
4. 執行 `flutter run` 啟動應用程式
