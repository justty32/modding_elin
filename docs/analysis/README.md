# Elin Modding 分析總覽

> Steam AppID 3065150 | Lafrontier | Unity Mono + BepInEx + Roslyn C# 執行期編譯
> 分析路徑：`~/.local/share/Steam/steamapps/common/Elin/`

> ⚠️ **本目錄不是權威。** 這是 2026-08-01 在 `~/repo/pas/analysis/elin/` 做的早期分析，
> 2026-08-02 隨本專案成立搬進來。它的價值是「快速鋪出全貌、告訴你該去哪裡找」，
> 但 API 名稱、欄位、行為描述**沒有逐條回原始碼複驗**。
> 任何結論都要回 [`vendor/elin-decompiled/`](../../vendor/README.md) 或
> `vendor/game/Package/_ModdingKit/Source/` 複驗，驗過的寫進
> [`docs/knowledge/`](../knowledge/README.md) 並附 `檔案:行號`。

## 分析產物地圖

```
docs/analysis/
├── README.md                                    ← 本檔：總覽入口
├── session_log.md                               ← 操作日誌
│
├── architecture/
│   ├── 01_level1_initial_exploration.md         ← 目錄結構、技術棧、入口點、五層 Mod 架構總覽
│   ├── 02_level2_core_modules.md                ← 12 個核心組件職責、Package 系統、事件系統、資料格式
│   ├── 03_level3_modding_architecture.md        ← 完整 Modding API、事件清單、Harmony Patch、開發工作流
│   ├── 04_level4_deep_systems.md                ← 大地圖生成 + PoE 天賦樹深度分析、實作方案
│   └── 05_level5_ai_drama.md                    ← NPC AI 行為 + Drama 腳本演出、五系統整合方案
│
└── tutorial/
    └── 01_quickstart_first_mod.md               ← 第一個 Mod 逐步教學（含 Linux/Proton 注意事項）
```

## 外部資源（本 repo 已用 symlink 收在 `vendor/`）

| 資源 | 本 repo 路徑 | 說明 |
|---|---|---|
| 反編譯原始碼 | `vendor/elin-decompiled/Elin/` | 224,950 行 C#，完整遊戲邏輯 |
| 官方 Modding Wiki 源 | `vendor/elin-docs/` | VitePress 文檔站，含 API 教學 |
| ModdingKit 原始碼 | `vendor/game/Package/_ModdingKit/Source/ModdingKit/` | 官方 ModdingKit C# 源碼（**未混淆**，比反編譯的可讀）|
| 遊戲組件 | `vendor/game/Elin_Data/Managed/*.dll` | `tools/lint.sh` 就是拿這批當編譯參考 |

## Modding 架構速查

```
五層 Mod 架構（由簡到深）：
  1. 素材替換     → Custom/ + Package Texture Replace/
  2. Source Sheet → Excel 覆蓋 → 新增角色/物品/種族
  3. C# 腳本      → Package/*/Script/*.cs → Roslyn 執行期編譯
  4. Harmony Patch → IL 修補 → 修改任何既有行為
  5. BepInEx 插件  → 已編譯 DLL → 完整 API 存取
```

## 遊戲核心架構

```
World : Spatial
  └── Region : Zone
        ├── EloMap (世界地圖 tilemap)
        └── Zone : Spatial (各區域)
              ├── Map : MapBounds, IPathfindGrid
              ├── Cell[,] (地圖格)
              └── Chara : Card, IPathfindWalker
                    └── ElementContainer (屬性/技能/專長)
```

## 五個改造目標的切入點

| 目標 | 核心 Patch 點 | 難度 |
|---|---|---|
| 動態大地圖 | `EloMap.Init()`, `Zone.Generate()`, `MapGen` | ⭐⭐⭐⭐ |
| PoE 天賦樹 | 擴充 `Feat` + `PrimitiveCanvas` + `LayerTalentTree` | ⭐⭐⭐ |
| NPC AI | `GoalList`, `AIAct`, `GoalWork` | ⭐⭐ |
| Drama 演出 | `DramaSequence`, `[ElinDramaActionInvoke]` | ⭐⭐⭐ |
| 新內容 | Source Sheet Mod (Excel) | ⭐⭐ |
