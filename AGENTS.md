# elin — Agent 專案備忘

最頂層路由器：只放 always-on 鐵律與入口連結，細節在各工作流。

## 專案摘要

- 專案一句話：讓 AI agent **自主開發 Elin（Steam AppID 2135150）的 mod** 的工具鏈與知識庫
  ——開發 → 靜態檢查 → 打包 → 佈署 → 無頭測試，一條龍。
- 遊戲：Unity 2021.3.45f2 Mono + BepInEx + ModdingKit（Roslyn 執行期編譯 C#）
- 主要語言：C#（mod 內容）＋ Bash（工具進入點）＋ Python3（XML 判讀）
- 遊戲安裝：`~/.local/share/Steam/steamapps/common/Elin/`（Windows 版，Linux 上走 Proton）
- lint：`tools/lint.sh <mod>` — package.xml ＋ Roslyn 對照遊戲組件編譯
- deploy：`tools/deploy.sh <mod>` → 遊戲的 `Package/<mod>/`
- verify：`tools/verify.sh <mod>` — `-batchmode -nographics` 無頭啟動，三項證據判讀
- build：`tools/build.sh <mod>` → `mods/build/<mod>-<version>.zip`

## 先讀哪裡

- 要動手做某件事 → [WORKFLOWS.md](wf/WORKFLOWS.md)：依意圖派發到對應工作流
- 要做 mod → [workflows/mod-dev/README.md](wf/workflows/mod-dev/README.md)
- **要跑工具 → [tools/README.md](tools/README.md)**（決策表：我想做 X 就跑哪支；每支也吃 `-h`）
- 遊戲怎麼運作 → [docs/knowledge/](docs/knowledge/README.md)（真相層，每條附 `檔案:行號`）
- repo 結構 → [INDEX.md](wf/INDEX.md)

## Always-on 鐵律

### 本專案專屬（違反會壞事）

1. **絕不在使用者的真實桌面裸開 Elin。** 遊戲一開就搶走鍵盤滑鼠焦點。
   自動化一律走 `tools/verify.sh`（`-batchmode -nographics`，不建圖形裝置、不開視窗）。
   要用 `tools/run.sh` **先問使用者**。
2. **啟動遊戲一定要帶 `SteamAppId`，而且無頭一定要靜音。**
   少了 `SteamAppId`，Steamworks 會請 Steam 重啟遊戲——**使用者的 Steam 會跳確認框
   要他手動按確定**，按了之後 Steam 還會再開一個有畫面有音樂的完整實例。
   `-nographics` 也不關聲音。這兩件事 `tools/lib/game.sh` 都處理好了，別把那幾行拿掉。
   **要診斷「遊戲在出聲」，先 `pgrep -af Elin.exe` 數有幾個實例**，別急著調參數
   （2026-08-02 為此調錯地方調很久）。
3. **要宣稱「能動」必須跑過 `tools/verify.sh` 並貼出輸出。沒跑就說沒跑。**
   `lint.sh` 全綠只代表「編得過」，不代表 Harmony patch 打在對的方法上。
4. **`docs/analysis/` 不是權威**，那是早期分析、只當索引。任何 API 結論都要回
   `vendor/elin-decompiled/`（反編譯原始碼）或 `vendor/game/Package/_ModdingKit/Source/`
   （ModdingKit 官方源碼）複驗，並在文件裡附 `檔案:行號`。
5. **唯讀區不准寫**：`vendor/` 三個項目都是 symlink，寫下去會改到別的 repo 或遊戲安裝。
   唯一該寫進遊戲目錄的東西是 `tools/deploy.sh` 放的 `Package/<mod>/`。
6. **改完必跑 `tools/lint.sh`。** 它 2–5 秒，而啟動一次遊戲要好幾分鐘。
7. **`Script/*.cs` 沒有 implicit using。** ModdingKit 的預設命名空間只套用在 `cs.eval`
   的即時腳本上；檔案編譯不含任何 using。每個檔案自己寫 `using`。
8. **畫面、手感、數值平衡由使用者判斷。** AI 取得狀態靠日誌（純文字），不讀截圖
   ——人眼更可靠，圖片也很吃 token。

### 通用

- 重構必須 behavior-preserving；改完跑對應檢查。
- 未經使用者確認，不 push、不開新大型工作。
- 不 revert 使用者或其他 agent 的未確認變更；遇衝突先停下說明。
- 各工作流的具體流程在自己的入口檔，不在本檔重複。
- 小事可以跳流程；工作流只在能降低交接／同步／設計風險時才啟用。
- 非微小工作先定義 `Done when:`。
- 需要使用者親自驗證／實機確認 → 記到 [WAIT_USER.md](wf/WAIT_USER.md)。
- 跨 session 的 open 狀態 → [SESSION-LOG.md](wf/SESSION-LOG.md) 或對應工作流的 `session-log.md`。
- 引用外部程式碼或技術結論時附來源位置：`path/to/file:line`、型別/方法名、URL。
- 架構圖／流程圖用 Mermaid、表格、列點；**不要 ASCII 框線圖**（中文全形寬度對不齊）。
- 輸出語言：繁體中文。

## 分層思想

**非侵入式佈局**：repo 頂層只有 `AGENTS.md`（本檔）、`CLAUDE.md`、`README.md` 三個 `.md`，
工作流 kernel 的其餘部分收在 `wf/`。慣例見 `~/repo/workflows/non-invasive-import.md`。

```text
AGENTS.md → wf/WORKFLOWS.md / wf/INDEX.md → 各工作流入口 → 工作流內容
                        ↘ tools/            （冪等腳本，唯一該被直接執行的一層）
                        ↘ mods/             （自製 mod 原始碼 + build/ + dist/）
                        ↘ docs/knowledge/   （遊戲真相層，附行號）
                        ↘ docs/analysis/    （早期分析，非權威，只當索引）
                        ↘ vendor/           （唯讀第三方：反編譯碼、官方文檔、遊戲安裝）
```

- `README.md` = 初入一個資料夾先讀的入口／導引。
- `INDEX.md` = 描述該資料夾頂層結構的索引。
- durable 知識歸到它所屬的工作流，不堆在頂層。

## 本地專案規則

- **佈署目標是遊戲安裝的 `Package/<mod>/`**。`BaseModPackage.willActivate` 預設 `true`
  （`vendor/elin-decompiled/Elin/Plugins.basecore/BaseModPackage.cs:30`），
  放進去就生效，不必手動 enable、不要手改 `loadorder.txt`（那是遊戲寫出來的快取）。
- **`<version>` 不能低於遊戲的 `versionMod`**，否則 `BaseModPackage.IsValidVersion`
  （`BaseModPackage.cs:52`）會讓這包被**靜默剔除**，日誌不會說為什麼。
  `tools/new.sh` 預設抄 `_ModdingKit/package.xml` 的版本。
- **`<id>` 決定編譯產物檔名**：`[ ._]+` 會被換成 `-`（`EScriptCompiler.cs:94`），
  例如 `justty32.elin.selftest` → `justty32-elin-selftest.dll`。
- **編譯產物由遊戲寫回 `Package/<mod>/`**（`.dll` / `.pdb` / `.log`）。用 `deploy.sh --link`
  時那些會落在本 repo 裡，已由 `.gitignore` 排除。
- **git**：目前尚未 `git init`。commit / push 須經使用者確認。
- **commit 訊息**：`feat(selftest): ...` / `feat(tools): ...` / `docs(knowledge): ...`
- **測試環境**：Manjaro Linux ＋ KDE Wayland。無頭需要 `xvfb-run` 與 Proton，本機都有。
  Windows 未複驗。

## 這台機器的實況（會影響工具怎麼寫）

- **Elin 的 Steam AppID 是 `2135150`**（2026-08-02 更正，舊文件寫的 `3065150` 是錯的）。
  Steam 正常認得這份安裝，`compatdata/2135150` 就是使用者的 prefix、**存檔在裡面**。
  `run.sh` 用它；**無頭刻意用假 appid `3065150`** 讓 Steamworks 保持離線
  （`ELIN_HEADLESS_APPID`，理由在 `tools/lib/paths.sh`）——**別把兩邊統一**。
- **從 Steam 玩一定要在啟動選項填 `WINEDLLOVERRIDES="winhttp=n,b" %command%`**，
  否則 BepInEx 不注入、mod 的 C# 一行都不編譯，而且表面上看起來 mod 有載入
  （照樣 `Activating(100)`，只有 `Plugins:0` 露餡）。
- **無頭圖形只有一條路：`-batchmode -nographics`**。其餘都試過且失敗，實測紀錄見
  [tools/README.md](tools/README.md)「無頭啟動的圖形環境」與 `tools/lib/game.sh` 檔頭。
- **使用者的桌面上可能同時有別的 Proton 遊戲在跑**（例如 Skyrim）。收尾殺 process 時
  只殺自己那個 process group，別 `pkill wineserver` 全清。

## 使用者必須親自做的事

- 提供／維護 Elin 的安裝（本 repo 不含遊戲本體）。
- 任何要用真實桌面開遊戲的驗證（見鐵律 1）。
- 畫面、渲染、手感、數值平衡的判斷（見鐵律 8）。
- 目前 open 的項目一律看 [WAIT_USER.md](wf/WAIT_USER.md)。
