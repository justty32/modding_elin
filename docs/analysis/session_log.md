# Elin 分析作業日誌

- **起始時間**：2026-08-01
- **作業系統**：Manjaro Linux
- **Agent**：Claude Code (DeepSeek v4 Pro)
- **專案路徑**：`~/.local/share/Steam/steamapps/common/Elin/`
- **分析目的**：理解 Elin 的 mod 架構，為後續 mod 開發做準備

## 操作紀錄

1. 定位 Steam 安裝目錄，Elin 位於 `~/.local/share/Steam/steamapps/common/Elin/`
2. 確認 Unity + Mono 架構，BepInEx 已內建於遊戲中
3. 探索 Package 系統：`_Elona`（核心）、`_ModdingKit`（官方 mod 工具）、`_Lang_Chinese`（中文）、`Mod_Slot`（小遊戲範例）
4. 分析 ModdingKit 原始碼：Roslyn C# 執行期編譯、EScriptLoader、EScriptCompiler、EScriptProvider
5. 探索 Custom/ 與 User/ 目錄結構（素材替換與使用者內容）
6. 分析遊戲資料格式：_Elona/Data/Source/ 下的二進位序列化 .NET 物件
7. 讀取 ScriptingAssemblies.json 確認完整 DLL 清單
8. 建立分析目錄結構並開始撰寫 Level 1 分析
9. 探索完整 _Elona package 結構（Actor/PCC/Sprite、Data/Source、Lang/EN+JP、Map/Map Piece 等）
10. 克隆 Elin-Modding-Resources/Elin.Docs（VitePress 文檔站原始碼）至 `projects/elin-docs/`
11. 閱讀官方文檔：Basic Mod、ModUtil API、Scripting API、Harmony Patch、Runtime Source Editing、Cheatsheet
12. 撰寫 Level 2（核心模組職責）與 Level 3（Modding 架構深度分析）
13. 撰寫快速啟動教學（第一個 Mod）
14. 克隆 Elin-Decompiled 反編譯原始碼（224,950 行 C#）至 `projects/elin-decompiled/`
15. 三個平行 agent 深度探索：地圖生成系統、UI 層系統、角色特質/Element/Feat 系統
16. 撰寫 Level 4（大地圖生成 + PoE 天賦樹系統深度分析）
17. 探索 NPC AI 系統（AIAct→Goal→GoalList 架構）與 Drama 腳本演出系統
18. 撰寫 Level 5（NPC AI + Drama 系統分析）
19. 更新 Level 4 補充 PrimitiveCanvas、Feat.Apply()、levelBonus 等關鍵發現
