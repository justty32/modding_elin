# tools/ — 工具鏈入口

冷啟動的 agent 讀這一頁就能做完一輪開發。每支腳本都吃 `-h`，
說明直接從該檔檔頭生成，**不會和實作對不上**。

## 我想做什麼 → 跑哪支

| 我想…… | 指令 | 要多久 |
|---|---|---|
| 開一個新 mod | `tools/new.sh <short> --title "顯示名稱"` | 秒 |
| 改完程式碼，先確認沒打錯字／沒用錯 API | `tools/lint.sh <mod>` | 2–5 秒 |
| 裝進遊戲 | `tools/deploy.sh <mod>` | 秒 |
| 開發中要邊改邊試 | `tools/deploy.sh <mod> --link` 一次，之後遊戲內 `cs.recompile` | 秒 |
| 確認 mod 真的被載入、腳本真的編譯成功 | `tools/verify.sh <mod>` | 2–5 分 |
| 打包成可散布的 zip | `tools/build.sh <mod>`（`--dist` 進交付區）| 秒 |
| 使用者要自己看／自己玩（**先問他**） | `tools/run.sh <mod>` | 1 分 |
| 看上一次跑的日誌 | `tools/verify.sh --log` | 秒 |

`<mod>` 三種寫法都吃：`selftest`、`elin-selftest`、完整路徑。

## 驗證分層：越後面越貴也越真

```
lint  →  verify（載入 + 編譯 + marker）  →  使用者實際遊玩
2-5秒     無頭，2-5 分鐘                    人眼判斷手感/畫面/平衡
```

**不要跳級**。lint 沒過就別跑 verify——啟動一次遊戲要好幾分鐘，編譯錯誤幾秒就抓得到。
反過來也一樣：**lint 全綠不代表 mod 是對的**。lint 只保證「編得過」，
不保證 Harmony patch 打在對的方法上、不保證 Source Sheet 欄位對得上。

## lint 為什麼可信

遊戲載入 mod 時，ModdingKit 用 **Roslyn** 把 `Script/**/*.cs` 編成 DLL。
`lint.sh` 用**同一批 `Elin_Data/Managed/*.dll`** ＋ dotnet SDK 內附的 Roslyn ＋
對齊的編譯選項（`-langversion:latest -nullable:enable -define:TRACE -target:library`）
編一次，所以「這裡編得過」與「遊戲裡編得過」差距極小——省下好幾分鐘的遊戲啟動。

唯一的實質差異：遊戲用「執行期已載入的組件」當參考，lint 用磁碟上的超集近似。
完整推導、行號、以及那份編譯選項的出處見
[knowledge/script-compilation §4](../docs/knowledge/script-compilation.md)。

⚠️ **`Script/*.cs` 沒有 implicit using。** `EScriptOptions.DefaultScriptNamespaces`
那份預設命名空間只套用在 `cs.eval` 的即時腳本上（走 `ScriptOptions`）；
檔案編譯走的是 `DefaultCompilationOptions`，不含任何 using。每個檔案自己寫 `using`。

## verify 的三個證據

`verify.sh` 不看「有沒有噴錯」就宣稱成功，它要三個獨立證據同時成立：

1. **package 被掃到** — `Player.log` 出現 `<title>/<id>/True/<目錄>` 那行，
   以及 `Activating(<loadPriority>) : <title>/<id>`
2. **Script 編譯成功** — 遊戲把產物寫回 `Package/<mod>/<assembly>.{dll,pdb,log}`。
   **`.log` 存在就代表成功**——它是編譯流程的最後一步才寫的，失敗會更早 throw
3. **`EScriptLoad()` 真的跑了** — mod 自己印的 marker 出現在 `Player.log`

只有 ① 沒有 ②③ ＝ 遊戲看到這包但腳本沒跑起來，那是**失敗**，不是成功。

⚠️ 反過來，**`.dll` 存在不算證據**：檔案在 Emit 之前就被建好了，編譯失敗也會留一個。
每次 verify 之前先刪產物也是必要的（hash 沒變會早退、連 `.log` 都不寫）。
症狀對照表在 [knowledge/script-compilation §7](../docs/knowledge/script-compilation.md)。

`<assembly>` 是 `<id>` 把 `[ ._]+` 換成 `-` 的結果，
例如 `justty32.elin.selftest` → `justty32-elin-selftest.dll`。

## 佈署為什麼是 `Package/`

掃描根目錄就是 `<遊戲安裝>/Package/`，而 `BaseModPackage.willActivate` 預設 `true`，
所以**把目錄放進去就會被載入**，不必手動 enable。

⚠️ 但 `loadorder.txt` **不只是排序快取，它會覆寫 `willActivate`**——
一個曾被使用者關掉的 mod，重新佈署還是關的。排查「佈署了卻沒生效」先看這個檔。
機制與行號見 [knowledge/package-loading](../docs/knowledge/package-loading.md)。

## 無頭是怎麼跑起來的

Elin 是 Windows Unity build，Linux 上走 Proton。無頭的關鍵是
**`-batchmode -nographics`**：Unity 完全不建 GfxDevice，所以不需要任何
GPU、Vulkan、DRI3、甚至不需要真的 X server。

2026-08-02 把其他路都試過一遍，只有這條通：

| 試法 | 結果 |
|---|---|
| Xvfb + 預設 D3D11（DXVK）| DXVK 認得 NVIDIA、device 建得起來，但 `<RI> Input initialized.` 之後在 `dxgi` 裡 **Crash**——Xvfb 沒有 DRI3，surface present 做不到 |
| 加 `dxgi.deferSurfaceCreation = True` | 一樣 crash |
| `-force-glcore`（wined3d → OpenGL）| `InitializeEngineGraphics failed`——**遊戲只有 D3D11 shader**，OpenGL 路徑是死路 |
| **`-batchmode -nographics`** | ✅ 一路跑到 `Scene.Init:Title`，ModManager 掃 package、Roslyn 編 Script、`EScriptLoad()` 全部完成 |

啟動時另外套幾件事，每一件少了都會出事（實作與理由在 `tools/lib/game.sh` 檔頭）：

| 設定 | 少了會怎樣 |
|---|---|
| `SteamAppId` / `SteamGameId` / `SteamClientLaunch` | Steamworks 會請 Steam 重啟遊戲 → **使用者的 Steam 跳確認框、要他手動按確定**，按了之後 Steam 還會**再開一個完整實例**（有視窗、有音樂、不帶我們的參數）。等於自動化其實卡在人身上 |
| `WINEDLLOVERRIDES=winhttp=n,b` | Doorstop 不注入 → BepInEx 不啟動 → ModdingKit 不存在 → **`Script/*.cs` 完全不編譯**。而且很安靜：package 照樣被掃到、照樣印 `Activating(100)`，只是 `Plugins:0` |
| 獨立的無頭 prefix + 登錄檔 `Wine\Drivers\Audio=""`，外加 `PULSE_SERVER` / `ALSA_CONFIG_PATH` / `SDL_AUDIODRIVER` | `-nographics` **不關聲音**。用獨立 prefix 是因為靜音只能改 prefix 登錄檔，共用會把使用者自己玩時的聲音也關掉。⚠️ 用 `WINEDLLOVERRIDES` 關 `.drv` 是**無效**的 |
| 外面再套一層 `xvfb-run` | 便宜的保險，確保任何路徑都不會把視窗彈到使用者桌面上 |

`-logFile "Z:<unix 絕對路徑>"` 把 Unity 日誌導到我們指定的位置
（Proton 把 Linux 的 `/` 掛在 `Z:`），不必去 prefix 裡撈 `Player.log`。

## 目錄佈局

```
tools/
  new.sh lint.sh build.sh deploy.sh verify.sh run.sh   ← 6 個進入點，只有這層該被直接執行
  lib.sh          聚合入口：source 它就會照相依順序載入 lib/
  lib/
    log.sh        die/info/ok/warn；--help 從檔頭生成
    paths.sh      所有路徑常數，全部可用同名環境變數覆寫
    deps.sh       require_game / require_csc / require_proton / require_headless …
    mod.sh        resolve_mod_dir / mod_field（真的解 XML）/ mod_assembly_name
    game.sh       Proton + Xvfb 啟動、等日誌、殺 process group
  probes/         （預留）遊戲內狀態探測腳本
```

**分工線**：bash 只做行程與檔案系統編排；判讀交給既有工具
——XML 給 python3 的 ElementTree、C# 給 Roslyn。不要在 bash 裡用 grep 硬解格式。

## 環境覆寫

所有路徑都能用同名環境變數蓋掉（定義在 `lib/paths.sh`）：

```bash
ELIN_GAME_DIR=/opt/Elin tools/lint.sh selftest
ELIN_PROTON="$HOME/.local/share/Steam/steamapps/common/Proton - Experimental" tools/verify.sh selftest
```

`MODKIT_ROOT` 由腳本自身位置推導，整包 repo 搬到哪都不用改設定。
