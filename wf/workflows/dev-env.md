# dev-env — 這台機器怎麼跑 Elin

← [INDEX](../INDEX.md)｜[WORKFLOWS](../WORKFLOWS.md)｜[AGENTS.md](../../AGENTS.md)

環境相關的 durable 知識收在這裡，不散在各處。**工具怎麼用**看
[tools/README.md](../../tools/README.md)；**踩過的坑**看 [common/gotchas](common/gotchas.md)。

## 現況

| 項目 | 值 |
|---|---|
| OS | Manjaro Linux，KDE **Wayland**（`DISPLAY=:1` 是 XWayland）|
| 遊戲 | `~/.local/share/Steam/steamapps/common/Elin/`（2.2 GB，Windows 版）|
| 引擎 | Unity 2021.3.45f2 Mono |
| Mod 機制 | UnityDoorstop（`winhttp.dll`）→ BepInEx → PackageLoader + ModdingKit |
| Proton | `Proton 11.0`（`tools/lib/deps.sh` 自動挑數字版最大的）|
| Steam AppID | **2135150**（見下節；`3065150` 是舊文件的錯誤值）|
| prefix（真桌面）| `~/.local/share/Steam/steamapps/compatdata/2135150`（Steam 建的，**存檔在這**）|
| prefix（無頭）| `~/.local/share/elin-modkit/prefix-headless`（拋棄式，獨立靜音）|
| 已裝的相關工具 | `xvfb-run`、`xdotool`、`wine`、`protontricks`、`dotnet` 8/10、`mono`(`mcs`/`csc`)、`python3`、`zip` |

## AppID 是 2135150（2026-08-02 更正）

**Elin 是正常從 Steam 安裝的，Steam 完全認得它。** 之前「Steam 不認得這份 Elin」的
結論是錯的——那是在查一個**不存在的 appid**（3065150）的結果。

三個獨立證據：

| 證據 | 內容 |
|---|---|
| `steamapps/appmanifest_2135150.acf` | `"name" "Elin"`、`"installdir" "Elin"` |
| 使用者從 Steam 啟動時的行程參數 | `reaper SteamLaunch AppId=2135150 -- …/Elin.exe` |
| 反編譯碼的 workshop 路徑 | `.../workshop/content/2135150`（`vendor/elin-decompiled/Elin/ModManager.cs:48`）|

**影響**：`compatdata/2135150` 才是使用者真正的 prefix（**存檔在裡面**）；
`protontricks 2135150` 也可以正常用。

### ⚠️ 兩組 appid，刻意不一樣

| 路徑 | 變數 | 值 | 為什麼 |
|---|---|---|---|
| `run.sh`（真桌面）| `ELIN_APPID` | `2135150` | 真的 appid ＋ 真的 prefix，看得到使用者存檔 |
| `verify.sh`（無頭）| `ELIN_HEADLESS_APPID` | `3065150` | **刻意用不存在的 appid** |

無頭那個假 appid 讓 Steamworks 連不上 Steam（無頭日誌 `IsOffline:True`，
實機 `IsOffline:False`），於是不同步 workshop、不跟 Steam client 互動——
正是 verify 想要的安靜狀態，而且這組合已實測過。
**不要順手把它「修正」成真 appid**，那會讓 Steamworks 真的連上 Steam，
可能重新引發「Steam 跳確認框」的問題。要改就得配一次完整 verify 實測。

### 從 Steam 玩一定要填啟動選項

```
WINEDLLOVERRIDES="winhttp=n,b" %command%
```

2026-08-02 實測沒填的後果：整份 `Player.log` 找不到 `BepInEx`、`Plugins:0`、
沒有 `Chain Loading Scripts`、沒有 Roslyn 訊息——**但 package 照樣
`Activating(100)`**，所以表面上「mod 有裝」，實際上 C# 一行都沒編譯。
填上之後同一份存檔重開，`Plugins:2`、Roslyn 編譯、`EScriptLoad` 全部到齊。

## 啟動遊戲的三種方式

| 方式 | 指令 | 什麼時候用 |
|---|---|---|
| 無頭驗證 | `tools/verify.sh <mod>` | **AI 自動化一律用這個**。不建圖形裝置、靜音、不開視窗 |
| 真實桌面 | `tools/run.sh [<mod>]` | 使用者要自己玩／用遊戲內主控台。**先問他** |
| 跟日誌 | `tools/run.sh --tail` | 遊戲已經在跑，想即時看日誌 |

## 啟動時一定要帶的環境（少一個就出事）

```bash
SteamAppId=$APPID SteamGameId=$APPID SteamClientLaunch=1     # 兩條路徑都要（appid 見上表）
WINEDLLOVERRIDES="winhttp=n,b"                               # 兩條路徑都要
PULSE_SERVER="/nonexistent-elin-modkit-mute"                 # 只有無頭要
ALSA_CONFIG_PATH=/dev/null                                   # 只有無頭要
SDL_AUDIODRIVER=dummy                                        # 只有無頭要
```

- **`SteamAppId` 三兄弟** — 沒有它們，Elin 的 `SteamAPI_RestartAppIfNecessary`
  會請 Steam 重啟遊戲：**使用者的 Steam 跳確認框、要他手動按確定**，
  按了之後 **Steam 還會再開一個完整實例**（有視窗、有音樂、不帶我們的參數）。
  也就是說「自動化」其實卡在人身上，而且會吵到他。
  這三個正是 Steam 啟動遊戲時會設的變數，自己設上去就不會被要求重啟。
  > ✅ **2026-08-02 使用者確認：確認框沒了。** 這條對策**驗證通過**，
  > 而且不需要 `steam_appid.txt`（那條備案不用了）。這也連帶說明
  > 為什麼無頭的假 appid 可以留著——它一樣觸發不到重啟要求。
  > 使用者選擇**只用環境變數**，不在遊戲目錄放 `steam_appid.txt`
  > ——那會寫進遊戲安裝，且遊戲更新可能清掉。

- **`winhttp=n,b`** — Doorstop 的 proxy DLL 要用**遊戲目錄那份**（native 優先）。
  少了它 BepInEx 不啟動 → ModdingKit 不存在 → **`Script/*.cs` 完全不編譯**，
  而且失敗得很安靜（package 照樣被掃到、照樣 `Activating(100)`，只有 `Plugins:0` 露餡）。

- **那三個音訊變數** — 只在無頭時加，`run.sh` 刻意不加（使用者要聽聲音）。
  另外無頭 prefix 的登錄檔也把 `HKCU\Software\Wine\Drivers` 的 `Audio` 設成空字串，
  那才是 wine 選音效驅動的正解——也正因為它是 prefix 層級的，無頭才用獨立 prefix。
  ⚠️ 用 `WINEDLLOVERRIDES` 關 `winepulse.drv` 之類**不生效**，別再試。
  **驗證要用 `pactl list sink-inputs`，不要用聽的。**

## 無頭：只有 `-batchmode -nographics` 這條路

其他都試過且失敗，實測表在 [tools/README.md](../../tools/README.md)「無頭是怎麼跑起來的」。
一句話：Xvfb 沒有 DRI3，Vulkan 的 surface present 做不到，所以任何走圖形裝置的路徑
（DXVK / wined3d）都會死；而遊戲只有 D3D11 shader，OpenGL 也不是出路。
`-batchmode -nographics` 讓 Unity 根本不建 GfxDevice，繞開整個問題。

無頭跑得到 `Scene.Init:Title`，而 mod 掃描、Roslyn 編譯、`EScriptLoad()`
全都在這之前完成——正好涵蓋 verify 要看的東西。**進不了實際遊玩**，
所以「玩起來對不對」還是得靠使用者。

## 日誌在哪

- **無頭**：`-logFile` 導到 `/tmp/elin-modkit-verify/game.log`（`tools/verify.sh --log` 濾乾淨印出來）
- **真桌面**：prefix 內的 `pfx/drive_c/users/steamuser/AppData/LocalLow/Lafrontier/Elin/Player.log`
  （`tools/run.sh --tail` 會跟）
- **遊戲寫回的編譯紀錄**：`Package/<mod>/<assembly>.log`——Roslyn 版本、參考組件清單、
  script hash 都在裡面，是 verify 證據 ② 的來源

## Fresh clone 後要補什麼

`vendor/` 底下三個都是 **symlink**，換機器要重新指：

| symlink | 指向 | 怎麼補 |
|---|---|---|
| `vendor/game` | Elin 安裝目錄 | Steam 安裝遊戲後重新 `ln -s` |
| `vendor/elin-decompiled` | `~/repo/pas/projects/elin-decompiled` | clone [Elin-Decompiled](https://github.com/Elin-Modding-Resources) |
| `vendor/elin-docs` | `~/repo/pas/projects/elin-docs` | clone Elin.Docs（VitePress 官方文檔站原始碼）|

工具本身不需要安裝步驟，但要有：`xvfb-run`、`zip`、`python3`、`dotnet` SDK（提供 Roslyn）、Proton。
