# 共通踩坑（跨工作流）

← [INDEX](../../INDEX.md)

不專屬任一工作流、任何人都可能撞到的坑，記/查這裡。某工作流專屬的坑記在該工作流自己的 `gotchas.md`（長出來後在下表加一列導流）。

## 哪類坑記哪裡

| 坑的性質 | 記/查這裡 |
|---------|----------|
| 不專屬任一工作流的共通坑 | **common/gotchas**（本檔）|

條目格式：一條一個坑，**粗體標題 + 現象與對策**，必要時連結細節。

---

## 環境 / 啟動

- **少了 `WINEDLLOVERRIDES=winhttp=n,b`，mod 的 C# 完全不會編譯，而且失敗得很安靜。**
  Elin 靠 UnityDoorstop（遊戲目錄的 `winhttp.dll`）注入 BepInEx；wine 預設用內建 winhttp，
  Doorstop 就被跳過 → BepInEx 不啟動 → ModdingKit（`[BepInPlugin("elin.plugins.scripting")]`）
  不存在 → `EScriptLoader.LoadAllPackageScripts()` 不會被呼叫。
  **症狀**：ModManager 照樣掃到你的 package、照樣印 `Activating(100) : <你的 mod>`，
  但日誌裡 `Plugins:0`、沒有任何 Roslyn 訊息、`Package/<mod>/` 底下不會產出 `.dll`。
  2026-08-02 為此白跑一輪 verify。

- **不設 `SteamAppId` 的話，「自動化」根本不是自動的，而且會多開一個有聲音的實例。**
  ✅ **已解決（2026-08-02 使用者確認：確認框沒了）**——下面的對策有效，別再改。
  Elin 有 Steamworks 整合。直接執行 `Elin.exe` 時，`SteamAPI_RestartAppIfNecessary`
  發現自己不是被 Steam 叫起來的，就請 Steam 重啟它 →
  **使用者的 Steam 跳出確認框，要他手動按確定**；按了之後 **Steam 會再開一個完整實例**
  （有視窗、有音樂、不帶我們的 `-batchmode -nographics`、不用我們的靜音 prefix）。
  對策：啟動時帶 `SteamAppId=<appid> SteamGameId=<appid> SteamClientLaunch=1`
  ——那正是 Steam 啟動遊戲時會設的變數。
  ⚠️ `<appid>` 兩條路徑刻意不同：`run.sh` 用真的 `2135150`，無頭用假的 `3065150`
  （下一條）。
  （使用者選擇只用環境變數，不在遊戲目錄放 `steam_appid.txt`。）

- **診斷「遊戲在出聲」時，先確認你在看的是哪一個實例。**
  2026-08-02 花了很久在調靜音，結論是**調錯地方**：無頭實例大概本來就是安靜的，
  使用者聽到的是上面那個 Steam 另外開的實例。教訓是**先數有幾個 Elin.exe**
  （`pgrep -af Elin.exe`），再去調參數。

- **無頭跑遊戲一定要靜音；`-nographics` 不關聲音。** 目前三層防護（環境變數
  `PULSE_SERVER` / `ALSA_CONFIG_PATH` / `SDL_AUDIODRIVER`、以及無頭 prefix 登錄檔的
  `HKCU\Software\Wine\Drivers` `Audio=""`）**尚未單獨驗證哪一層真的有效**
  ——因為當時的聲音來源是別的實例。登錄檔那層是 wine 選音效驅動的正解，
  也正因為它是 prefix 層級的，無頭才用獨立 prefix（`ELIN_HEADLESS_PREFIX`），
  免得把使用者自己玩時的聲音一起關掉。
  **驗證方式不是用聽的**：跑的時候 `pactl list sink-inputs` 不該出現 `Elin.exe`。
  ⚠️ 用 `WINEDLLOVERRIDES` 關 `winepulse.drv` 之類**不會生效**（音效驅動不是靠
  DLL override 選的），別再試。

- **Xvfb 上任何走圖形裝置的路徑都會死。** DXVK 的 device 建得起來（日誌看得到 NVIDIA），
  但 present 需要 DRI3，Xvfb 沒有 → `<RI> Input initialized.` 之後在 `dxgi` 裡 Crash；
  `dxgi.deferSurfaceCreation = True` 也救不了。`-force-glcore` 則是
  `InitializeEngineGraphics failed`——**遊戲只有 D3D11 shader**。
  唯一出路是 `-batchmode -nographics`（Unity 根本不建 GfxDevice）。

- **殺遊戲時不要 `pkill wineserver`。** 使用者桌面上可能同時有別的 Proton 遊戲在跑
  （2026-08-02 當下是 Skyrim SE）。只殺自己那個 process group（`stop_elin` 就是這樣做的）。

- **★ Elin 的 AppID 是 `2135150`，不是 `3065150`。** 2026-08-02 之前整個 repo 都寫錯，
  於是得出「Steam 不認得這份 Elin」這個**錯誤結論**——其實只是在查一個不存在的 appid。
  `compatdata/2135150` 是使用者真正的 prefix（存檔在裡面），`protontricks 2135150` 也能用。
  ⚠️ 但 `tools/lib/paths.sh` 的 `ELIN_HEADLESS_APPID=3065150` 是**刻意保留的假值**，
  用來讓無頭的 Steamworks 保持離線，別順手統一。細節見 [dev-env](../dev-env.md)。

- **教訓：查不到 appid 時，先確認 appid 本身對不對。** 當時的證據（沒有 appmanifest、
  沒有 compatdata、config 搜不到）全部一致地指向「Steam 不認得」，但它們一致
  只是因為**同一個前提錯了**。反編譯碼裡其實早就寫著 `.../workshop/content/2135150`
  （`vendor/elin-decompiled/Elin/ModManager.cs:48`），只是沒把它跟 appid 連起來。

## Mod 載入

> 這一節的完整機制與行號在 [knowledge/package-loading](../../../docs/knowledge/package-loading.md)
> 與 [knowledge/script-compilation](../../../docs/knowledge/script-compilation.md)，這裡只留「會咬人的那一口」。

- **`<version>` 太低會被靜默剔除。** `BaseModPackage.IsValidVersion` 是
  `!Version.Get(version).IsBelow(BaseCore.Instance.versionMod)`
  （`vendor/elin-decompiled/Elin/Plugins.basecore/BaseModPackage.cs:50-53`），
  在 `ActivatePackages()` 裡是一句沒有日誌的 `continue`（`ModManager.cs:332`）。
  不合格就整包消失，日誌**不會說為什麼**。`tools/new.sh` 預設抄 `_ModdingKit/package.xml` 的版本。

- **★ `loadorder.txt` 不只是排序快取，它會覆寫 `willActivate`。**
  `LoadLoadOrder()` 在讀完 `package.xml` **之後**才跑，直接蓋掉 `loadPriority` 與
  `willActivate`（`vendor/elin-decompiled/Elin/ModManager.cs:96-97`）。
  所以**一個曾經被使用者在遊戲內關掉的 mod，重新佈署幾次都還是關的**
  ——排查「東西明明在 `Package/` 裡卻沒作用」先看這個檔。
  同理，`<loadPriority>` 只在這包還沒進 `loadorder.txt` 時有效。
  手改會被下一次 `SaveLoadOrder()`（`ModManager.cs:63-72`）蓋掉，但在那之前是有效的。

- **編譯快取比對的是「檔案路徑＋mtime」，不是內容。**
  hash 來自 `ShortPath()_LastWriteTimeUtc` 的 SHA256（`EScriptCompiler.cs:187-199`），
  存進 DLL 的 `ProductVersion`，下次比對相同就**早退、連 `.log` 都不寫**
  （`EScriptCompiler.cs:131-139`）。推論：`touch` 就能逼它重編；
  而還原備份之類「內容變了但 mtime 沒變」的操作**不會**觸發重編。
  `verify.sh` 每次跑之前都會先刪 `Package/<mod>/<assembly>.{dll,pdb,log}`，
  否則分不出「這次編譯成功」與「上次的產物還在」。

- **編譯失敗不會產生 `.log`，而 `.dll` 照樣留下。**
  `.log` 是成功路徑的最後一步才寫（`EScriptCompiler.cs:182`），Emit 失敗在
  `:172-175` 就 throw 了；但 `.dll` 在 Emit **之前**就以 `FileMode.Create` 開好了（`:158`）。
  所以「有 `.dll`」不是成功證據，「沒有 `.log`」同時代表「沒編」和「編壞了」。
  真正的錯誤訊息走 `ModUtil.LogModError`，在日誌裡以 `#mod/` 開頭
  （`vendor/elin-decompiled/Elin/ModUtil.cs:72-80`）。

## 寫 C#

- **`Script/*.cs` 沒有 implicit using。** `EScriptOptions.DefaultScriptNamespaces`
  那份預設命名空間只套用在 `cs.eval` 的即時腳本（走 `ScriptOptions`）；
  檔案編譯走 `DefaultCompilationOptions`，不含任何 using。每個檔案自己寫。

- **`<id>` 決定 DLL 檔名。** `[ ._]+` 會被換成 `-`（`EScriptCompiler.cs:94`），
  `justty32.elin.selftest` → `justty32-elin-selftest.dll`。verify 靠這個名字找編譯紀錄。

- **`EScriptLoad` 必須是 `static` 且無參數**，但可以是 `private`、可以在任何類別裡
  （`EScriptLoader.cs:172-184` 用 `AccessTools.all` 找同名方法）。
  **同名的有幾個就會被叫幾次，順序不保證**。

- **`EScriptLoad` 丟例外不會讓遊戲爆掉**，只會變成一行 `Debug.LogError`
  （`EScriptLoader.cs:180-182`）。所以「沒炸」不等於「成功」——mod 要自己印 marker。

- **熱重載會重跑 `EScriptLoad`。** Harmony patch 不在 `EScriptUnload` 裡 unpatch 就會疊上去。
  `.NET 不能真的卸載組件`，`TryUnloadScript` 只是叫 `EScriptUnload` 再清幾張快取表
  （`EScriptLoader.cs:17-32`）。

- **`Script/*.cs` 變動只會跳提示視窗，不會自動重編。**
  FileWatcher 只 `CreatePopupScoped`（`EScriptLoader.cs:66-74`），要重編得下 `cs.recompile`。

## Linux 專屬

- **外部主控台（EPipe）用不了。** 它走 Windows Named Pipe，Proton 下不通。
  改用遊戲內 Reflex 主控台（Enter 開啟）。
- **檔名大小寫有差。** `Script/`、`Texture Replace/`、`Data/Source/` 的大小寫要正確，
  Windows 上不會出事、Linux 上會靜默找不到。
