# mod 的 C# 怎麼跑起來：兩條完全不同的路

← [knowledge/](README.md)｜前一步：[package-loading](package-loading.md)

**主題**：package 被 `Activate()` 之後，它的 C# 是怎麼進到遊戲裡的。

出處標記：`E:` = `vendor/elin-decompiled/Elin/`（反編譯）、
`K:` = `vendor/game/Package/_ModdingKit/Source/ModdingKit/`（官方源碼）。

---

## 0. 先講結論：有兩條路，不要混在一起

| | **A. BepInEx 外掛** | **B. Roslyn 腳本** |
|---|---|---|
| 你放什麼 | 預先編好、帶 `[BepInPlugin]` 的 `.dll` | `Script/**/*.cs` 原始碼 |
| 誰載入 | `BepInEx/plugins/PackageLoader.dll` | ModdingKit（`_ModdingKit` package） |
| 何時 | package 啟用後、標題場景**之前** | 標題場景 `Scene.Init:Title` **之後** |
| 進入點 | `Awake()` / `Start()`（Unity 生命週期） | `static EScriptLoad()` |
| 日誌長相 | `Chain Loading Scripts: <目錄>` + `N plugin(s) to load` | `Assembly Name:` / `Script Hash:` |
| 熱重載 | 沒有 | 有（`cs.recompile`） |
| 本 repo 用哪條 | ✗ | ✓ 全部 |

本專案的工具鏈（`lint.sh` / `verify.sh`）只服務 **B**。看到日誌裡
`0 plugins to load` 是正常的——那是 A 在說「這包沒有預編外掛」，跟 B 無關。

## 1. 路 A：`PackageLoader.dll` 逐包 chainload

`vendor/game/BepInEx/plugins/PackageLoader.dll` 是一個 BepInEx 外掛，
GUID `elin.plugins.chainloader`、名稱 `Package Chainloader`
（`strings -el` 可讀出這些字串，包含 `Chain Loading Scripts: `）。

它拿 `BaseModManager.listChainLoad`（由 `ActivatePackages()` 填入，
`E:ModManager.cs:328,341`）逐一對每個已啟用的 package 目錄跑一次 BepInEx Chainloader：

```text
Chain Loading Scripts: Z:\…\Package\_ModdingKit
[Info   :   BepInEx] 1 plugin to load
[Info   :   BepInEx] Loading [Elin Scripting Kit 1.3.1]
[Message:   BepInEx] Chainloader startup complete
Chain Loading Scripts: Z:\…\Package\elin-selftest
[Info   :   BepInEx] 0 plugins to load
```

**ModdingKit 自己就是靠這條路進來的**：`_ModdingKit/ElinModdingKit.dll` 帶
`[BepInPlugin("elin.plugins.scripting", "Elin Scripting Kit", "1.3.1")]`
（`K:Modding/EModdingKit.cs:10-16`）。也就是說——

> **路 B 是路 A 的產物。** 少了 BepInEx，ModdingKit 不存在，`Script/*.cs` 一行都不會編。
> 這就是 `WINEDLLOVERRIDES=winhttp=n,b` 為什麼是生死線（見 [gotchas](../../wf/workflows/common/gotchas.md)）。

## 2. 路 B 的觸發點：ModdingKit 的 `Start()`

```csharp
private void Start()
{
    EScript.SetProvider(new EScriptProvider());
    EScriptLoader.LoadAllPackageScripts();
    InitConsole();
}
```
`K:Modding/EStartTask.cs:11-16`

這是 Unity 的 `Start()`，不是遊戲流程主動叫的。**實測順序**（2026-08-02，
`tools/verify.sh selftest` 的 `Player.log`）：

```text
Activating(100) : Elin Modkit Selftest/justty32.elin.selftest   ← package 啟用
Chain Loading Scripts: …\Package\elin-selftest                   ← 路 A
StartCase:True
Plugins:2
…
Scene.Init:Title                                                 ← 標題場景
#scripting using ElinModdingKit::EScriptProvider, api version …
Roslyn Version: 5.3.0-2.26078.5+…
Assembly Name: justty32-elin-selftest                            ← 路 B 開始編譯
```

**`EScriptLoad()` 跑的時候，標題場景已經建好、ModManager 早就初始化完畢。**
所以 `EScriptLoad` 裡可以放心存取 `ModManager.Instance`、`EClass.core` 這類東西；
反過來說，**任何比標題場景更早的時機，Roslyn 腳本都插不進去**——那種需求只能走路 A。

## 3. `LoadAllPackageScripts()` 的迴圈

`K:Scripting/EScriptLoader.cs:53-80`：

```csharp
foreach (var package in ModManager.Instance.ActivatedUserMods) {
    try {
        var loaded = new EScriptCompiler.PackageScriptCompiler(package).Compile();
        if (string.IsNullOrEmpty(loaded)) { continue; }
        TryLoadScript(loaded);
        FileWatcherHelper.Register($"es_csc_{package.id}", …/"Script", "*.cs", …);
    } catch (Exception ex) {
        ModUtil.LogModError("es_error_csc_diag".lang(package.id, ex.Message), package as ModPackage);
    }
}
```

要點：

- 對象是 **`ActivatedUserMods`**（:57）——沒 `Activate()` 成功就輪不到編譯。
  所以第 5 節那些「編譯沒發生」的症狀，第一個要排除的是 package 層的問題
  （見 [package-loading](package-loading.md)）。
- **每包獨立 try/catch**（:75-78）：一個 mod 編譯失敗**不會**影響其他 mod，
  錯誤走 `ModUtil.LogModError` 而不是讓遊戲爆掉。
- 編譯成功才註冊 `FileWatcher`（:66-74），偵測到 `Script/*.cs` 變動時**只跳提示視窗**
  ——不會自動重編。要重編得手動下 `cs.recompile`（那正是
  `LoadAllPackageScripts` 的 `[ConsoleCommand("recompile")]`，:52）。

## 4. `Compile()` 到底做了什麼

`K:Scripting/EScriptCompiler.cs:103-185`，按執行順序：

### 4.1 沒有 `Script/` 就直接跳過

```csharp
if (package.dirInfo.GetDirectories("Script") is not [{ } scriptDir] ||
    scriptDir.GetFiles("*.cs", SearchOption.AllDirectories) is not { Length: > 0 } scripts) {
    return null;
}
```
`K:EScriptCompiler.cs:105-108`

`GetDirectories("Script")` 要求**剛好一個**符合的目錄。子目錄會被遞迴掃到
（`SearchOption.AllDirectories`）。

### 4.2 組件名 = `<id>` 把 `[ ._]+` 換成 `-`

```csharp
internal static string GetPackageScriptName(string id)
{
    return Regex.Replace(id, "[ ._]+", "-").SanitizeFileName('-');
}
```
`K:EScriptCompiler.cs:92-95`（正規化那行是 **:94**）

例：`justty32.elin.selftest` → `justty32-elin-selftest`。產物就叫
`Package/<mod>/justty32-elin-selftest.{dll,pdb,log}`。
`verify.sh` 靠這個名字找編譯紀錄，`tools/lib/mod.sh` 的 `mod_assembly_name` 複製了這條規則。

### 4.3 快取比對的是**檔案路徑＋修改時間**，不是內容

```csharp
foreach (var file in files) {
    sb.Append($"{file.ShortPath()}_{file.LastWriteTimeUtc}");
}
return (sb.ToString().GetSha256Code(), fileContents);
```
`K:EScriptCompiler.cs:187-199`

這個 hash 會被塞進組件的 `AssemblyInformationalVersion`（:141-146），
下次啟動就拿現存 DLL 的 `ProductVersion` 來比（:131-139）：

```csharp
if (File.Exists(assemblyPath)) {
    var existingHash = FileVersionInfo.GetVersionInfo(assemblyPath).ProductVersion;
    if (existingHash != hash) { File.Delete(assemblyPath); … }
    else { return assemblyPath; }   // ← 早退
}
```

**實測佐證**（2026-08-02，兩次 `tools/verify.sh selftest` 之間 `Main.cs` 內容一個字都沒改，
只是被 `deploy.sh` 重新複製了一次）：

```text
第一次：Script Hash: dc707ad0043371d27291a0e3f9b7488e7dbf24257fcbd3d3740589cbbff202cf
第二次：Script Hash: f2c399dca957b37c03833a13106fbe40471e64f0d2e03b31bee95aaef2d2ca46
```

內容相同、hash 不同——**變的只有 mtime**。

**另一個實測觀察：跨 prefix 一定會重編。** 同一天、同一個 `Package/elin-selftest/Script/Main.cs`
（同一份實體檔案、同一個 mtime），無頭實例與使用者從 Steam 開的實例算出的 hash 不同，
所以後者日誌裡出現：

```text
Stale Hash: f2c399dca957b37c03833a13106fbe40471e64f0d2e03b31bee95aaef2d2ca46
```

也就是**無頭 verify 編好的 DLL，實機不會沿用**。實務影響不大（頂多多編一次幾百毫秒），
但別把「實機也有重編」當成「檔案被改過」的證據。

> 兩邊的 `ShortPath()` 輸出相同（都是 `common/Elin/…`），所以差異不是路徑；
> 推測來自 `$"{…}_{file.LastWriteTimeUtc}"` 的預設 `DateTime.ToString()` 受 culture 影響。
> **此推測未複驗**——`ShortPath()` 的實作不在已反編譯的組件裡。

三個推論：

1. **`touch Script/Main.cs` 就足以觸發重編**，即使內容一個字都沒改。
2. 反過來，**內容改了但 mtime 沒變（例如某些 `cp -p`、還原備份）就不會重編**。
3. **早退那條路不會寫 `.log`**（寫檔在 :182，早退在 :137）。這正是
   `verify.sh` 每次跑之前要先刪掉 `.dll/.pdb/.log` 的原因（`tools/verify.sh:56-59`）
   ——否則分不出「這次編譯成功」與「上次的產物還在」。

註：重編之前會先 `EScriptLoader.TryUnloadScript(_assemblyName)`（:129），
那會呼叫舊組件的 `EScriptUnload`（見第 6 節）。

### 4.4 編譯選項

`CompileScripts()`（`K:EScriptCompiler.cs:72-90`）用
`EScriptOptions.DefaultCompilationOptions`：

```csharp
new(OutputKind.DynamicallyLinkedLibrary,
    nullableContextOptions: NullableContextOptions.Enable,
    deterministic: true,
    optimizationLevel: OptimizationLevel.Release);
```
`K:Scripting/EScriptOptions.cs:85-89`

以及 `DefaultParseOptions`（`K:EScriptOptions.cs:77-82`）：
`LanguageVersion.Latest` ＋ `DefaultPreprocessors`。後者是
（`K:EScriptOptions.cs:37-45`）：

```csharp
internal static readonly string[] DefaultPreprocessors = [
#if DEBUG
    "DEBUG",
#endif
    "TRACE",
#if NIGHTLY
    "NIGHTLY",
#endif
];
```

**`TRACE` 一定有定義**；`DEBUG` / `NIGHTLY` 取決於 ModdingKit 自己是用什麼組態編的
（發行版推測是 Release，但**未複驗**，別依賴 `#if DEBUG`）。
`tools/lint.sh` 對應地帶 `-langversion:latest -nullable:enable -define:TRACE`。

### 4.5 ⚠️ `Script/*.cs` 沒有 implicit using

`EScriptOptions.DefaultScriptNamespaces`（`K:EScriptOptions.cs:12-35`）那份
`System` / `HarmonyLib` / `UnityEngine` / `EModding` … 的清單，
只經由 `CurrentDomainNamespaces`（:73）餵給 `DefaultScriptOptions.WithImports()`
（:91-95）——那是 **`ScriptOptions`**，也就是 `cs.eval` 即時腳本走的型別。

檔案編譯走的是 `CSharpCompilationOptions`（上面 4.4），**不含任何 using**。

> **每個 `.cs` 檔自己寫 `using`。** 這是本 repo 最常撞的坑，`lint.sh` 抓得到。

### 4.6 參考組件 = 當下 AppDomain 裡所有有實體檔案的組件

```csharp
var unityImage = Path.Combine(CorePath.rootExe, "Elin_Data/Managed/UnityEngine.CoreModule.dll");
List<MetadataReference> references = [MetadataReference.CreateFromFile(unityImage)];
foreach (var assembly in AppDomain.CurrentDomain.GetAssemblies()) {
    if (assembly.IsDynamic || string.IsNullOrEmpty(assembly.Location)) { continue; }
    references.Add(MetadataReference.CreateFromFile(assembly.Location));
}
```
`K:EScriptOptions.cs:98-121`（`UnityEngine.CoreModule` 是動態映像，得單獨從檔案補回來，:100-105）

因為是「**當下已載入的**組件」，所以你的腳本理論上參考得到別的 mod 由路 A 載入的 DLL。
`tools/lint.sh` 拿不到執行期狀態，改用磁碟上的
`Elin_Data/Managed/*.dll` ＋ `BepInEx/core/*.dll` ＋ `_ModdingKit/*.dll`——
是個**超集近似**，這是 lint 與遊戲之間唯一的實質差異。

編譯後 `WithMinimalReferences()`（`K:Scripting/EScriptLoader.cs:84-121`）把沒用到的參考
砍掉，只留「語意分析真的碰到的」加上 `DefaultReferences` 白名單
（`K:EScriptOptions.cs:47-64`），這樣產出的 DLL 才好散布。
實測 selftest 這種只印一行字的腳本，最後留 16 個參考。

### 4.7 產物與失敗時的殘留

```csharp
var asmFs = File.Open(assemblyPath, FileMode.Create, …);   // :158
var pdbFs = File.Open(pdbPath,      FileMode.Create, …);   // :159
var emitResult = compilation.Emit(asmFs, pdbFs, …);         // :162-166
if (!emitResult.Success) { throw new EScriptCompilationException(…); }  // :172-175
…
File.WriteAllText(…$"{_assemblyName}.log", log, Encoding.UTF8);          // :182
```

⚠️ **兩個容易誤判的地方**：

- 檔案在 `Emit` **之前**就被 `FileMode.Create` 開好了，所以**編譯失敗也會留下一個
  `.dll`**（內容不完整）。「`.dll` 存在」不能當成功證據。
- `.log` 在 :182 才寫，而失敗在 :173 就 throw 了，**編譯失敗根本不會產生 `.log`**。
  錯誤只會經由第 3 節的 catch 進到 `ModUtil.LogModError`，出現在 `Player.log` 裡。

因此 `verify.sh` 的判讀是：**`.log` 存在 ⇒ 編譯成功**（`tools/verify.sh:99-111`）。
它額外 grep `error CS` 是保險，正常路徑上不會命中。

成功時 `.log` 的內容（也會同步 `Debug.Log`，:181）：

```text
Roslyn Version: 5.3.0-2.26078.5+…
Assembly Name: justty32-elin-selftest
Script Count: 1
- Main.cs
Script Hash: dc707ad0043371d27291a0e3f9b7488e7dbf24257fcbd3d3740589cbbff202cf
References: 16
- common/Elin/Elin_Data/Managed/UnityEngine.CoreModule.dll
…
DLL size: 4 KB
PDB size: 1.49 KB
```

## 5. 載入與 `EScriptLoad` 的契約

```csharp
var assembly = Assembly.Load(File.ReadAllBytes(assemblyPath));
assembly.RegisterScript(assembly.GetName().Name);
assembly.InvokeScriptMethod("EScriptLoad");
```
`K:Scripting/EScriptLoader.cs:41-44`

而 `InvokeScriptMethod`（`K:EScriptLoader.cs:172-184`）是：

```csharp
var inits = assembly.GetTypes()
    .SelectMany(t => t.GetMethods(AccessTools.all))
    .Where(mi => mi.Name == methodName);
foreach (var init in inits) {
    try { init.Invoke(null, args); }
    catch (Exception ex) { Debug.LogError("es_error_csc_diag".lang(init.Name, ex.Message)); }
}
```

所以 `EScriptLoad` 的規則是：

- **必須是 `static`**（`Invoke(null, …)`），**無參數**（`args` 是空的）。
- **可以是 `private`**（`AccessTools.all` 含非公開）。
- **類別名稱、命名空間都不限**，方法名對就會被叫到。
- **同一個組件裡有幾個 `EScriptLoad` 就會被叫幾次**，順序取決於
  `GetTypes()`——**不要依賴順序**。
- **丟出例外不會中斷遊戲**，只會變成一行 `Debug.LogError`。
  意思是「沒炸」不等於「成功」，所以本 repo 要求 mod 自己印 marker，
  由 `verify.sh` 證據 ③ 去撈（`tools/verify.sh:113-120`）。

`RegisterScript` 只是發一個 `escript.script_loaded` 事件（`K:EScriptLoader.cs:150-153`）。

> 注意 `RegisterDefaultScriptNamespaces()`（`K:EScriptLoader.cs:162-170`）**沒有**
> 在載入流程裡被呼叫。它會把你的命名空間加進 `CurrentDomainNamespaces`，
> 影響的是之後 `cs.eval` 的即時腳本，跟檔案編譯無關。

## 6. 卸載與熱重載：`EScriptUnload`

```csharp
assembly.UnregisterScript();
assembly.InvokeScriptMethod("EScriptUnload");
ClassCache.assemblies.Remove(assembly.FullName);
CommandRegistry.assemblies.Remove(assembly);
```
`K:Scripting/EScriptLoader.cs:25-29`

觸發點有兩個：主控台 `cs.unload <組件名>`（:17），以及**每次重編之前**
（`K:EScriptCompiler.cs:129`）。

⚠️ **.NET 沒辦法真的卸載組件**——`TryUnloadScript` 只是叫你的 `EScriptUnload`
並把組件從幾張快取表移除，舊的型別還在記憶體裡。所以：

> **在 `EScriptLoad` 裡 patch 的，一定要在 `EScriptUnload` 裡 unpatch。**
> 否則 `cs.recompile` 一次就疊一層 Harmony patch。

## 7. 症狀 → 原因對照

| 日誌症狀 | 意思 |
|---|---|
| 有 `Activating(...)`，但完全沒有 `Roslyn Version:` | ModdingKit 沒起來 → BepInEx 沒注入 → 檢查 `WINEDLLOVERRIDES=winhttp=n,b` |
| 有 `Roslyn Version:`，但沒有你的 `Assembly Name:` | 你的 package 沒進 `ActivatedUserMods`，或沒有 `Script/*.cs`（§3、§4.1） |
| 有 `Assembly Name:` 但沒有後面的 `DLL size:` | Emit 失敗；錯誤在 `Player.log` 的 `LogModError`，**不在 `.log`**（§4.7） |
| `.log` 沒更新但 DLL 在 | hash 沒變、早退了（§4.3）——先刪產物再測 |
| 一切正常但 marker 沒出現 | `EScriptLoad` 丟了例外（被吞成 `LogError`），或簽章不對（§5） |
| `0 plugins to load` | 路 A 的訊息，跟 Roslyn 腳本無關，正常（§1） |
