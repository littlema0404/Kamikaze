![Kamikaze](docs/hero.png)

# Kamikaze

繁體中文 | [English](README.en.md)

名稱取自 Of Monsters and Men 的歌曲〈Kamikaze〉。

把 macOS Dock 常駐顯示在 Touch Bar 上，並可加上亮度、音量與時間。

## 功能

- 在任何 app 前景時都顯示 Dock 的釘選 app 與執行中 app，點一下開啟或切換，點前景 app 會隱藏它
- 亮度、音量按鈕點了才展開膠囊 slider，拖動以 5% 為單位，5 秒沒操作自動收合
- 獨立的靜音按鈕
- 可自訂格式的時間
- 設定視窗可以拖動排列 Touch Bar 項目順序，並即時預覽
- 設定：只顯示執行中的 app、執行中圓點、圖示大小、app 間距、登入時自動開啟、是否在選單列顯示圖示（隱藏後再次打開 Kamikaze 即可回到設定）
- 介面支援英文與繁體中文，跟著系統語言切換

## 建置

需要 Xcode 與有 Touch Bar 的 Mac。

```bash
./scripts/build-app.sh
open build/Kamikaze.app
```

包成 dmg（輸出到 `build/Kamikaze-<版本>.dmg`）：

```bash
./scripts/build-dmg.sh
```

打開 dmg 後把 Kamikaze 拖到「應用程式」即可安裝。dmg 只有 ad-hoc 簽章、沒有經過 Apple 公證，在別台 Mac 第一次開啟會被 Gatekeeper 擋下：在 Finder 對 Kamikaze 按右鍵選「打開」，或到「系統設定 → 隱私權與安全性」按「強制打開」。

圖示素材（app icon、選單列 icon、本頁主視覺）由腳本產生：

```bash
swift scripts/generate-assets.swift
```

## 注意

Kamikaze 用 private API（`DFRFoundation`、`DisplayServices`）讓 Touch Bar 常駐並調整內建螢幕亮度，因此無法上架 App Store，新版 macOS 也可能讓它失效。
