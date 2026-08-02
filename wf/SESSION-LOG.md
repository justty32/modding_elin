# SESSION-LOG — 進度日誌（hub）

← [AGENTS.md](../AGENTS.md)｜[INDEX](INDEX.md)

**只放「還沒完成」的活狀態**（in-flight / open）。完成的不留這裡——過程細節交給 git log（若有「已落地功能目錄」則濃縮一句進去）。待**使用者**親自驗證／做的另見 [WAIT_USER.md](WAIT_USER.md)。

> **膨脹就拆**：本檔若過大，就在 repo 頂層新立 **`session_logs/`** 資料夾，按工作流／類別**拆檔 + 一個 index 導航**（照 [DEV-GUIDE「結構整理原則」](DEV-GUIDE.md)）。

本檔同時 ① 連到各工作流自己的 session-log（若該工作流已長出自己的），② 收**不屬任何工作流**的進度。

> **條目格式**：每條只留**一行 open 狀態 + 指向細節的連結**（設計決策/修了什麼落到該工作流的文件、待使用者驗的進 [WAIT_USER](WAIT_USER.md)）。完成即整條刪除。

## 最新進度

- **`docs/knowledge/` 只涵蓋「載入 + 編譯」兩篇**
  （[package-loading](../docs/knowledge/package-loading.md)、
  [script-compilation](../docs/knowledge/script-compilation.md)，2026-08-02 建立）。
  尚未成文的主題：Source Sheet / `Data/Source/` 的欄位語意、Harmony patch 打哪些方法、
  存檔與 `EClass` 的生命週期。這些等第一個真 mod 需要時再回 `vendor/` 複驗開檔，
  不預先寫。

- **`tools/probes/` 是空目錄，預留給「遊戲內狀態探測」。**
  目前 verify 只驗到「載入 + 編譯 + `EScriptLoad` 有跑」。
  要驗更深的東西（例如「這個物品真的生得出來」「這個 patch 真的改到值」），
  做法是讓 mod 在 `EScriptLoad` 裡跑斷言並 `Debug.Log` 結果，verify 再從日誌撈。
  等第一個有實質內容的 mod 出現時再設計，不預先過度設計。

## 各工作流 session-log

| 工作流 | session-log | open 摘要 |
|--------|-------------|----------|

## 不屬任何工作流的進度

- **已版控（2026-08-02）**：remote 是 https://github.com/justty32/modding_elin ，
  分支 `main`，首個 commit `ff3a36a`。
  **push 仍須先問使用者**（AGENTS.md 通用鐵律）。
  同日稍早使用者曾說「git init 先不用」，後來改變主意——別再引用那個舊決定。
