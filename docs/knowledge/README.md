# knowledge/ — Elin 引擎真相層

**本 repo 對遊戲行為的權威記錄。** 規矩只有一條：

> **每一條結論都要附 `檔案:行號`。** 沒有出處的推測不進這裡。

出處來自 `vendor/elin-decompiled/Elin/`（反編譯 C#）或
`vendor/game/Package/_ModdingKit/Source/ModdingKit/`（官方 ModdingKit 未混淆源碼）。
少數只能靠實測的（例如執行順序）標明**實測日期與怎麼測的**。

與 [`../analysis/`](../analysis/README.md) 的分工見 [docs/README.md](../README.md)。

## 目前有的

| 檔 | 回答什麼問題 |
|---|---|
| [package-loading](package-loading.md) | 遊戲怎麼找到我的 mod 目錄？`package.xml` 讀哪些欄位？為什麼佈署了卻沒生效？ |
| [script-compilation](script-compilation.md) | 我的 C# 什麼時候被編譯、什麼時候被呼叫？`EScriptLoad` 的簽章規則？產物與快取？ |

兩篇合起來就是一個 mod 從「一個目錄」到「程式碼在跑」的完整路徑：

```mermaid
flowchart LR
    A["Package/&lt;mod&gt;/"] --> B["掃描 + 讀 package.xml<br/>package-loading §2-3"]
    B --> C["loadorder.txt 覆寫<br/>§4"]
    C --> D["IsValidVersion<br/>§5"]
    D --> E["Activate()<br/>§6"]
    E --> F["BepInEx chainload<br/>script-compilation §1"]
    E --> G["Roslyn 編 Script/*.cs<br/>§4"]
    G --> H["EScriptLoad()<br/>§5"]
```

## 刻意不放這裡的東西

**無頭啟動的環境條件**（`-batchmode -nographics`、`WINEDLLOVERRIDES`、
`SteamAppId`、靜音、Xvfb）**不是引擎真相，是這台機器的實測結論**，
沒有源碼行號可附。它們留在：

- [tools/README.md](../../tools/README.md)「無頭是怎麼跑起來的」——決策與失敗紀錄
- `tools/lib/game.sh` 檔頭——每個設定少了會怎樣
- [gotchas](../../wf/workflows/common/gotchas.md)——踩過的坑
- [dev-env](../../wf/workflows/dev-env.md)——這台機器的環境

其中**唯一有源碼出處**的那條（BepInEx 沒注入 ⇒ ModdingKit 不存在 ⇒ 腳本不編譯）
已經寫進 [script-compilation §1](script-compilation.md)，環境那半留在上面幾處。
