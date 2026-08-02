# testing — 跑驗證（單檔工作流）

← [WORKFLOWS](../WORKFLOWS.md)｜[INDEX](../INDEX.md)

Elin mod 沒有一般意義的單元測試框架——**驗證就是「把它裝進遊戲、確認遊戲真的接受了」**。
本檔講分層與判斷；每支工具的用法在 [tools/README.md](../../tools/README.md)。

## 指令

- **快速驗證（改完就跑，鐵律要求的那套）**：`tools/lint.sh <mod>`（2–5 秒）
- **完整驗證（宣稱能動之前必跑）**：`tools/verify.sh <mod>`（2–5 分）
- **全部 lint 一遍**：`tools/lint.sh --all`
- **看上一次的遊戲日誌**：`tools/verify.sh --log`

## 三層，越後面越貴也越真

| 層 | 做什麼 | 能證明 | 不能證明 |
|---|---|---|---|
| **lint** | Roslyn 對照遊戲組件編譯 `Script/**/*.cs` + package.xml 欄位語意 | 編得過、API 名字沒打錯、欄位沒缺 | patch 打在對的方法上、資料表欄位對得上 |
| **verify** | `-batchmode -nographics` 無頭啟動，判三項證據 | 遊戲真的載入這包、Roslyn 真的編出 DLL、`EScriptLoad()` 真的跑了 | 遊戲玩起來對不對（無頭到不了實際遊玩）|
| **使用者實玩** | `tools/run.sh <mod>` 交給使用者 | 畫面、手感、數值平衡 | — |

**不要跳級**：lint 沒過就別跑 verify（啟動一次遊戲要好幾分鐘，編譯錯誤幾秒就抓得到）。
**也不要停在 lint**：lint 全綠不代表 mod 是對的。

## verify 的三項證據

三個同時成立才算過（判讀邏輯在 `tools/verify.sh`，依據見 [tools/README.md](../../tools/README.md)）：

1. **package 被掃到** — 日誌的 `Loading local Package...` 段落列出這個 mod
2. **Script 編譯成功** — 遊戲把產物寫回 `Package/<mod>/<assembly>.{dll,log}`，且 `.log` 裡沒有 error
3. **`EScriptLoad()` 有跑** — mod 自己 `Debug.Log` 的 marker 出現在日誌

只有 ① 沒有 ②③ ＝ 遊戲看到這包但腳本沒跑起來，那是**失敗**。
最常見的原因是 BepInEx 沒注入（見 [gotchas](common/gotchas.md)）。

## 跑不了的東西 → 記 WAIT_USER

無頭跑得到標題畫面就停住，所以這些**本質上驗不了**，一律記進 [WAIT_USER](../WAIT_USER.md)
請使用者親自看：

- 貼圖／肖像／特效長什麼樣
- UI 排版、字有沒有被切掉
- 戰鬥手感、數值平衡
- 需要實際進遊戲存檔／讀檔才會觸發的行為
