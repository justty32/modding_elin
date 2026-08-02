# docs/ — 文檔層

| 目錄 | 是什麼 | 權威性 |
|---|---|---|
| [`knowledge/`](knowledge/README.md) | **遊戲真相層**。每條結論都附 `檔案:行號`，回 `vendor/` 複驗過 | ✅ 權威 |
| [`analysis/`](analysis/README.md) | 早期的五層架構分析（2026-08-01 做的），涵蓋 modding 總覽、核心模組、地圖生成、天賦樹、AI/Drama | ❌ **非權威，只當索引** |

## 兩者的分工

`analysis/` 是「快速鋪出全貌」的產物：它告訴你**該去哪裡找**，
但裡面的 API 名稱、欄位、行為描述**沒有逐條回原始碼複驗**，會過期也會有錯。

`knowledge/` 是「確認過的事實」：每寫一條，都要在 `vendor/elin-decompiled/` 或
`vendor/game/Package/_ModdingKit/Source/` 找到出處並附上 `檔案:行號`。

**工作流程**：用 `analysis/` 定位 → 回 `vendor/` 複驗 → 把驗過的寫進 `knowledge/`。
