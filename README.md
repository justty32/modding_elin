# elin — Elin mod 開發工作區

讓 AI agent **自主開發 [Elin](https://store.steampowered.com/app/2135150/Elin/) 的 mod** 的工具鏈與知識庫：
開發 → 靜態檢查 → 打包 → 佈署 → 無頭測試，一條龍。

不是給人用的 GUI 工具，是給 agent 用的——腳本提供冪等的可重複動作、
知識庫記錄遊戲的**真實行為**（每條都附 `檔案:行號`，而不是憑印象）。

> Steam AppID 2135150｜Lafrontier｜Unity 2021.3.45f2 Mono + BepInEx + ModdingKit（Roslyn 執行期編譯 C#）
> 本機是 Manjaro Linux，遊戲是 Windows 版，透過 Proton 執行。

## 30 秒上手

```bash
tools/new.sh    relics --title "Relics of Elin"   # 建一個新 mod 的骨架
tools/lint.sh   relics                            # package.xml + C# 對照遊戲組件編譯（2-5 秒）
tools/verify.sh relics                            # 無頭啟動遊戲，確認真的載入、真的編譯、真的跑（2-5 分）
tools/build.sh  relics --dist                     # 打包成可散布的 zip
```

**完整決策表、驗證分層、無頭怎麼跑起來的 → [`tools/README.md`](tools/README.md)。**
每支腳本都吃 `-h`（說明從檔頭生成，不會與實作脫節）。

## 你來找什麼？

| 你要找的 | 去哪裡 |
|---|---|
| **做好的 mod 成品**（zip，拿去安裝／發佈）| [`mods/dist/`](mods/dist/README.md)。開發中的即建即部署走 `tools/deploy.sh`，暫存產物在 `mods/build/` |
| 動手做某件事 | [AGENTS.md](AGENTS.md)（鐵律）→ [WORKFLOWS.md](wf/WORKFLOWS.md)（派發表）|
| 做／改一個 mod | [workflows/mod-dev/README.md](wf/workflows/mod-dev/README.md) |
| 跑工具 | [tools/README.md](tools/README.md) |
| 這台機器怎麼跑遊戲（Proton / prefix / 無頭 / 日誌）| [workflows/dev-env.md](wf/workflows/dev-env.md) |
| 遊戲到底怎麼運作 | [docs/knowledge/](docs/knowledge/README.md) — 本 repo 的**真相層**，每條附行號 |
| 早期架構分析（五個層級的 modding 總覽）| [docs/analysis/](docs/analysis/README.md) — **非權威**，只當索引 |
| 踩過的坑 | [workflows/common/gotchas.md](wf/workflows/common/gotchas.md) |
| repo 佈局 / 找檔案在哪 | [INDEX.md](wf/INDEX.md) |

## 目錄

**非侵入式佈局**：頂層只有 `AGENTS.md`、`CLAUDE.md`、本檔三個 `.md`，
工作流 kernel 的其餘部分收在 `wf/`，不把一堆 `.md` 攤在專案根目錄。

| 路徑 | 內容 |
|---|---|
| `tools/` | 工具鏈。6 個 bash 進入點 + `lib/`（路徑／相依／XML 判讀／Proton 啟動）|
| `mods/` | **自製 mod 原始碼**（一個子目錄一個 mod）＋ `build/`（打包暫存，gitignore）＋ `dist/`（帶版本的交付成品）|
| `docs/` | `knowledge/` 遊戲真相層（附行號）+ `analysis/` 早期架構分析（**非權威**）|
| `vendor/` | **唯讀**第三方素材（三個 symlink）：遊戲安裝、反編譯 C# 源碼、官方文檔站源碼 |
| `wf/` | 工作流 kernel：`WORKFLOWS`/`INDEX`/`DEV-GUIDE`/`SESSION-LOG`/`WAIT_USER` + `workflows/` + `inbox/` |
| `.claude/` | slash 指令定義 |

## Mod 五層架構速查

由簡到深，**能用淺的就別用深的**：

| 層 | 手段 | 適合 | Steam Workshop |
|---|---|---|---|
| 1 | 素材替換（`Texture Replace/`、`Portrait/`、`Sound/`）| 換貼圖／肖像／音樂 | ✅ |
| 2 | Source Sheet（`Data/Source/*.xlsx`）| 新增角色／物品／種族／區域等純資料 | ✅ |
| 3 | C# 腳本（`Script/*.cs`，Roslyn 執行期編譯）| 新邏輯、事件、右鍵選單 | ✅ |
| 4 | Harmony Patch（寫在 `Script/*.cs` 裡）| 改任何既有行為 | ✅ |
| 5 | BepInEx 插件（已編譯 DLL）| 要比 package 更早載入 | ❌ |

## 四條鐵律

1. **絕不在使用者的真實桌面裸開 Elin。** 遊戲一開就搶走鍵盤滑鼠焦點。
   自動化一律走 `tools/verify.sh`；要用 `tools/run.sh` 先問使用者。
2. **啟動一定要帶 `SteamAppId`，無頭一定要靜音。** 少了前者，Steam 會跳確認框要使用者
   手動按確定、還會再開一個有聲音的完整實例；`-nographics` 本身也不關聲音。
3. **要宣稱「能動」必須跑過 `tools/verify.sh` 並貼出輸出。沒跑就說沒跑。**
4. **`docs/analysis/` 不是權威。** 任何 API 結論都要回 `vendor/elin-decompiled/` 或
   `vendor/game/Package/_ModdingKit/Source/` 複驗，並附 `檔案:行號`。

完整鐵律見 [AGENTS.md](AGENTS.md)。

## `mods/` 現況

| mod | 內容 |
|---|---|
| `elin-selftest` | **工具鏈的自我測試夾具，不是給玩家的 mod**。只在 `EScriptLoad()` 印一行 marker，用來驗證 lint → deploy → verify 這條管線本身是通的。永遠不進 `dist/` |
