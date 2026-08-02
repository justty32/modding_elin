# INDEX — elin 專案地圖

整個專案的頂層導航。elin = **讓 AI agent 自主開發 Elin mod 的工具鏈與知識庫**
（開發 → 靜態檢查 → 打包 → 佈署 → 無頭測試）。
[AGENTS.md](../AGENTS.md) 只放鐵律 + 指向本檔；細節從這裡分流出去。

---

## Repo 佈局

**非侵入式佈局**：repo 頂層只留 `AGENTS.md`、`CLAUDE.md` 兩個 agent 入口，
加上給人讀的 `README.md`；工作流 kernel 的其餘部分全收在 `wf/`。

```text
elin/
  AGENTS.md CLAUDE.md README.md   ← 頂層只有這三個 .md
  tools/    mods/    docs/    vendor/    wf/    .claude/
```

| 路徑 | 內容 |
|------|------|
| [`tools/`](../tools/README.md) | **工具鏈**。6 個進入點（new / lint / build / deploy / verify / run）+ `lib/`。每支吃 `-h` |
| `mods/` | **自製 mod 原始碼**，一個子目錄一個 mod。`build/`（打包暫存，gitignore）、[`dist/`](../mods/dist/README.md)（帶版本的交付成品）|
| [`docs/`](../docs/README.md) | [`knowledge/`](../docs/knowledge/README.md) 遊戲真相層（附行號）＋ [`analysis/`](../docs/analysis/README.md) 早期架構分析（**非權威**，只當索引）|
| [`vendor/`](../vendor/README.md) | **唯讀**第三方素材，三個都是 symlink：`game/`（遊戲安裝）、`elin-decompiled/`（反編譯 C#）、`elin-docs/`（官方文檔站原始碼）|
| `wf/` | 工作流 kernel：本檔 + `WORKFLOWS` / `DEV-GUIDE` / `SESSION-LOG` / `WAIT_USER` + `workflows/` + `inbox/` |
| `.claude/` | [commands](../.claude/commands/)（slash 指令，如 `/wf-tick`）|

## 工作流

工作流的**選擇與入口**見 **[WORKFLOWS.md](WORKFLOWS.md)** 的派發表。
每個工作流的 durable 知識歸在 `workflows/<該工作流>/` 或單檔 `workflows/<該工作流>.md`。

| 工作流 | 入口 | 管什麼 |
|---|---|---|
| **mod-dev** | [workflows/mod-dev/README.md](workflows/mod-dev/README.md) | 本專案主工作流：做／改一個 Elin mod |
| **feature-dev** | [workflows/feature-dev/README.md](workflows/feature-dev/README.md) | 開發／修改功能、修 bug（通用）|
| **testing** | [workflows/testing.md](workflows/testing.md) | 三層驗證（lint → verify → 使用者實玩）|
| **dev-env** | [workflows/dev-env.md](workflows/dev-env.md) | 這台機器怎麼跑遊戲：Proton、prefix、無頭、日誌在哪 |
| tick / routines / schedule | [workflows/tick.md](workflows/tick.md) | kernel 內建的定期喚醒 |
| inbox | [workflows/inbox/README.md](workflows/inbox/README.md) | agent 之間的信件 |

[DEV-GUIDE](DEV-GUIDE.md) 是**被動的結構整理參考**（結構整理原則 + 四級成長軌跡）
——**只在要重構／整理結構時取用**。always-on 的**鐵律**在 [AGENTS.md](../AGENTS.md)；
碰原始碼的**程式碼慣例**在 [workflows/common/conventions.md](workflows/common/conventions.md)。

## 通用（跨工作流共享）

| 路徑 | 內容 |
|------|------|
| [common/README](workflows/common/README.md) | 跨工作流共通的入口 |
| [common/gotchas](workflows/common/gotchas.md) | **踩坑**：環境／啟動、mod 載入、寫 C#、Linux 專屬 |
| [common/conventions](workflows/common/conventions.md) | C# 與 Bash 的程式碼慣例、code map 維護鏈 |

## 活狀態（只列還沒完成的）

三軸：進度＝我手上的、待使用者＝卡在人、信件＝agent 之間收發（像 email）。

| 檔案 | 用途 |
|------|------|
| [SESSION-LOG](SESSION-LOG.md) | 進度 hub → 各工作流 session-log（open-only）|
| [WAIT_USER](WAIT_USER.md) | 待**使用者**親自做／驗證的（實機遊玩、畫面判斷）|
| `inbox/`（放信處）+ [workflows/inbox/](workflows/inbox/README.md)（使用方式）| agent 之間的**信件** |
