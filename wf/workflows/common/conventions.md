# 程式碼慣例 + 導航 index 維護鏈（碼相關工作流共用）

← [common/README](README.md)｜[INDEX](../../INDEX.md)

碰原始碼的工作流（feature-dev / refactor / specs / plans…）共用這套規矩。純文檔/調查類工作流用不到。結構整理原則（被動、按需取用）在 [DEV-GUIDE](../../DEV-GUIDE.md)；always-on 鐵律在 [AGENTS.md](../../../AGENTS.md)。

本專案有兩種原始碼：**mod 的 C#**（`mods/*/Script/`）與**工具鏈的 Bash**（`tools/`），
慣例不同，分開寫。

## C#（mod 內容）

- **每個檔案自己寫 `using`**——沒有 implicit using（理由見 [gotchas](gotchas.md)）。
- **一個 mod 一個 Harmony id**，用 `<id>` 本身（`new Harmony("justty32.elin.<short>")`），
  這樣 `EScriptUnload` 才 unpatch 得乾淨。
- **`EScriptLoad()` 裡一定要 `Debug.Log("[<mod 目錄名>] loaded")`**
  ——那是 `verify.sh` 的證據 ③，不是裝飾。
- **Harmony patch 的目標一定附來源**：patch 上方註解寫
  `// vendor/elin-decompiled/Elin/Card.cs:1234 Card.MakeEgg`。
  遊戲更新後靠這行才找得回來。
- 單檔超過約 300 行就按領域拆（照 [DEV-GUIDE](../../DEV-GUIDE.md) 的觸發 A）。
- 不要在 `Script/` 裡放產物：`.dll` / `.pdb` / `.log` 是遊戲寫回來的，已 gitignore。

## Bash（tools/）

- **只有 `tools/*.sh` 這一層該被直接執行**；共用實作在 `tools/lib/`，由 `lib.sh` 聚合載入。
- **說明寫在檔頭註解**，`handle_help_flag` 會把它生成 `-h` 輸出——說明與實作同檔，不會脫節。
- **每支腳本冪等**：重跑不出錯、不留半成品。
- **所有路徑常數集中在 `lib/paths.sh`**，且都能用同名環境變數覆寫。散在各處的硬編路徑不收。
- **bash 只做行程與檔案系統編排**。格式判讀交給既有工具：XML → `python3` 的 ElementTree，
  C# → Roslyn。不要用 grep 硬解結構化格式。
- 「為什麼這樣做」寫進檔頭註解並附 `檔案:行號`（例：為什麼佈署到 `Package/`）。
  這是本專案最重要的一條——工具的正確性來自對遊戲原始碼的引用，不是憑印象。

## 導航 index（code map）維護鏈

目前程式碼量還小（`tools/` 十來個檔、`mods/` 剛起步），**尚未建獨立 code map**
——`tools/README.md` 的「目錄佈局」一節暫時兼這個角色。
等 `mods/` 長出多個有份量的 mod、agent 開始找不到檔案時，再照下面的鏈建
`common/code-map/CODE_MAP.md`。

三個面向構成維護鏈：**程式碼 → code map → 文檔**。

**優先級（衝突或時間不夠時，依序保持一致）：** 程式碼 > code map > 文檔。
**code map 與程式碼衝突時：以程式碼為準，立即修正 code map。**

**日常規則：**
1. **修改前**：先讀 code map，找到相關領域，只讀清單中列出的檔案——不要讀無關領域的檔案。
2. **修改後**：若新增或刪除了原始碼檔案，或某檔案的職責有顯著改變，必須同步更新 code map。
3. 原始碼檔案本身**不加**「對應 code map」的註釋（維護成本過高）；反向查找直接 grep code map 文件。
