# package 載入：從遊戲啟動到 `Activating(...)`

← [knowledge/](README.md)

**主題**：遊戲怎麼找到一個 mod 目錄、怎麼讀 `package.xml`、怎麼決定要不要啟用它。
不含 `Script/*.cs` 的編譯——那在 [script-compilation](script-compilation.md)。

出處標記：`E:` = `vendor/elin-decompiled/Elin/`（反編譯）。

---

## 1. 掃描的根目錄是遊戲安裝的 `Package/`

```csharp
rootMod = Application.dataPath + "/../Package/";
if (!Directory.Exists(rootMod)) { rootMod = Application.streamingAssetsPath + "/Package/"; }
rootExe = Application.dataPath + "/../";
```
`E:Plugins.basecore/CorePath.cs:221-226`

`Core.StartCase()` 把這個路徑餵給 ModManager 並啟動 `RefreshMods` 協程
（`E:Core.cs:214-226`）。所以**佈署目標就是 `<遊戲安裝>/Package/<mod>/`**，
不需要任何註冊步驟。

`ModManagerCore.Init()` 覆寫版印出四行，是判讀日誌的第一組錨點（`E:ModManager.cs:31-61`）：

```text
Initializing ModManager:_Elona/Z:/…/Elin/Elin_Data/../Package/
Workshop:
Packages:Z:/…/Elin/Elin_Data/../Package/
Core Mod:Z:/…/Elin/Elin_Data/../Package/_Elona/
```

⚠️ **`Packages:` 印的是根目錄路徑，不是 package 清單**（`E:ModManager.cs:59` 是
`Debug.Log("Packages:" + BaseModManager.rootMod)`）。想看清單要看下面第 3 節的
`InitPackagesMeta` 輸出。

## 2. `RefreshMods()` 的順序

`E:ModManager.cs:103-157`。順序有意義，弄反了就解釋不了日誌：

```mermaid
flowchart TD
    A["packages.Clear()<br/>ModManager.cs:108"] --> B["LoadLocalPackages()<br/>:110 掃 Package/"]
    B --> C["LoadCustomPackage()<br/>:111 掃 Custom/"]
    C --> D["workshop（IsOffline 時跳過）<br/>:112-127"]
    D --> E["InitPackagesMeta()<br/>:128 讀 package.xml"]
    E --> F["LoadLoadOrder()<br/>:129 用 loadorder.txt 覆寫"]
    F --> G["packages.Sort(loadPriority)<br/>:130"]
    G --> H["ActivatePackages()<br/>:141"]
```

`LoadLocalPackages()`（`E:ModManager.cs:196-216`）有兩個細節：

- **`Array.Reverse(directories)`**（:200）——目錄是**反序**加入的，所以
  `AddPackage` 配發的初始 `loadPriority`（`E:ModManager.cs:166`，`priorityIndex++`）
  跟檔案系統列出來的順序相反。實務上不用管，因為 `package.xml` 的
  `<loadPriority>` 會蓋掉它（下一節）。
- 名為 `Mod_FixedPackageLoader` 的目錄會被**直接刪除**（:206-209）。別這樣命名。

## 3. `package.xml`：只有九個標籤會被讀

`InitPackagesMeta()` 對每個 package 呼叫 `Init()`（`E:ModManager.cs:312`）：
沒有 `package.xml` 就 `return false`、整包不算數（`E:Plugins.basecore/BaseModPackage.cs:55-63`）。

有的話走 `UpdateMeta()`（`E:BaseModPackage.cs:65-143`），一個 `XmlReader` 的
`switch (xmlReader.Name)`，**只認這九個**：

| 標籤 | 欄位 | 備註 |
|---|---|---|
| `title` | `title` | |
| `author` | `author` | |
| `id` | `id` | 決定編譯產物檔名，見 [script-compilation](script-compilation.md) |
| `description` | `description` | |
| `version` | `version` | 太低會被靜默剔除，見第 5 節 |
| `builtin` | `builtin` | `bool.TryParse` |
| `tag` / `tags` | `tags` | 逗號分隔 |
| `loadPriority` | `loadPriority` | `updateOnly` 時**不**更新（:129） |
| `visibility` | `visibility` | |

**其餘標籤一律被忽略**——沒有相依宣告、沒有 API 版本宣告。想表達「需要另一個 mod」，
引擎這一層不提供，得自己在 `EScriptLoad` 裡檢查。

`InitPackagesMeta` 對例外的處理是**關掉那一包再繼續**（`E:ModManager.cs:318-322`）：

```csharp
catch (Exception ex) {
    package.willActivate = false;
    _loading?.Log("Mod " + package.title + "/" + package.id + " has failed to initialize, reason: " + ex.Message);
}
```

正常情況每包印一行 `title/id/willActivate/目錄`（`E:ModManager.cs:316`
的 `_loading?.Log(package.ToString())`），這才是真正的 package 清單：

```text
Elin Modding Kit/elin.plugins.modding/True/Z:\…\Package\_ModdingKit
Chinese Language/elin_language_chinese/True/Z:\…\Package\_Lang_Chinese
Elin Core/elin_core1/True/Z:\…\Package\_Elona
Slot/elin_minigame_slot/True/Z:\…\Package\Mod_Slot
Elin Modkit Selftest/justty32.elin.selftest/True/Z:\…\Package\elin-selftest
Total number of mods:5
```

`Total number of mods:` 在 `E:ModManager.cs:138`——`verify.sh` 拿它當「遊戲已經跑到
mod 載入階段」的信號。

## 4. `loadorder.txt` 會覆寫 `willActivate`，不只是排序快取

這是最容易搞錯的一段。`LoadLoadOrder()`（`E:ModManager.cs:74-101`）在
`InitPackagesMeta()` **之後**跑，用檔案內容蓋掉剛從 `package.xml` 讀進來的值：

```csharp
value.loadPriority = num;              // ModManager.cs:96 — 用檔案裡的「行號」當優先度
value.willActivate = array2[1] == "1"; // ModManager.cs:97 — 用檔案裡的旗標蓋掉
```

寫回則是 `SaveLoadOrder()`（`E:ModManager.cs:63-72`），格式是每行
`<絕對路徑>,<0|1>`，只寫非 builtin 且目錄還在的包。

實務結論：

- **新佈署的目錄不在 `loadorder.txt` 裡** → 字典查不到（:94）→ 保留
  `willActivate` 的預設值 `true`（`E:BaseModPackage.cs:30`）→ **直接生效**。
  這就是「丟進 `Package/` 就會被載入」的機制。
- **但如果這個 mod 曾經被使用者在遊戲內關掉**，`loadorder.txt` 裡就有
  `<路徑>,0`，之後你再怎麼重新佈署都還是關的。**排查「mod 明明在卻沒作用」時要看這個檔**。
- **`<loadPriority>` 只在第一次載入生效**。一旦這包進了 `loadorder.txt`，
  優先度就變成檔案裡的行序（:96）。要重排就得讓遊戲重寫這個檔，或直接刪掉它。
- 手動編輯這個檔會被下一次 `SaveLoadOrder()` 蓋掉，但**在被蓋掉之前是有效的**
  ——它不是唯讀快取。

## 5. 版本太低 → 靜默剔除

`ActivatePackages()` 的迴圈條件（`E:ModManager.cs:332`）：

```csharp
if ((disableMod && !package.builtin) || !package.IsValidVersion()) { continue; }
```

`continue` **沒有任何日誌**。而判定是（`E:BaseModPackage.cs:50-53`）：

```csharp
public bool IsValidVersion() => !Version.Get(version).IsBelow(BaseCore.Instance.versionMod);
```

所以 `<version>` 低於 `BaseCore.Instance.versionMod` 的包會**完全消失**：
日誌裡看得到它被掃到（第 3 節那行），但看不到 `Activating(...)`，也沒有任何理由。
`tools/new.sh` 預設抄 `_ModdingKit/package.xml` 的版本就是為了避開這件事。

> `versionMod` 是 Unity Inspector 欄位，靜態讀不到，所以 `tools/lint.sh` 拿
> `_ModdingKit/package.xml` 的版本當代理值，且**只當警告不當錯誤**。

## 6. `Activate()` 的四個條件與 `Activating(...)` 日誌

`E:BaseModPackage.cs:145-153`：

```csharp
if (!hasPublishedPackage && installed && dirInfo.Exists && willActivate) {
    Debug.Log("Activating(" + loadPriority + ") : " + title + "/" + id);
    activated = true;
    Parse();
}
```

- `installed` 由 `AddPackage` 設成 `true`（`E:ModManager.cs:164`），本機目錄一定成立。
- `hasPublishedPackage` 是「這包同時有 workshop 版」的去重旗標（`E:ModManager.cs:131-137`）。
- 日誌長這樣，**括號裡是 `loadPriority`**：

```text
Activating(-100) : Elin Core/elin_core1
Activating(-90) : Elin Modding Kit/elin.plugins.modding
Activating(100) : Elin Modkit Selftest/justty32.elin.selftest
```

`Parse()`（`E:BaseModPackage.cs:155-202`）接著掃子目錄：`Actor/` 自己處理
（`.xlsx`、`PCC/`、`Sprite/`），其餘丟給 `ModManager.ParseExtra()`
（`E:ModManager.cs:353-392`），那裡是一張 `dir.Name.ToLower()` 的 switch：
`talktext` / `map` / `map piece` / `texture replace` / `texture` / `portrait` /
`langmod` / `sound` / `lang`。

⚠️ **`Script/` 不在這張表裡**。`Parse()` 完全不管 C#——那條路徑另外走，見
[script-compilation](script-compilation.md)。

## 7. 活過來之後

`ActivatePackages()` 結尾（`E:ModManager.cs:328,341,349-350`）：

- 每個成功啟用的包，目錄路徑進 `BaseModManager.listChainLoad`——
  這份清單是 BepInEx chainload 的輸入，見 [script-compilation](script-compilation.md) 第 1 節。
- `ModUtil.OnModsActivated()`（`E:ModUtil.cs:145-161`）掛上各種 loader 與事件訂閱，
  並發出 `elin.mods.activated` 事件。
- 之後 `Core.StartCase()` 第二次執行，印 `Plugins:<n>`（`E:Core.cs:229`），
  `n` 是 `ModManager.ListPluginObject.Count`——**BepInEx 外掛物件數，不是 mod 數**。

---

## 對照：這些事實在工具鏈裡的用途

| 事實 | 誰在用 |
|---|---|
| 根目錄是 `Package/` | `tools/deploy.sh` |
| `Total number of mods:` | `tools/verify.sh` 的等待條件 |
| `title/id/True/目錄` 那行 | `verify.sh` 證據 ①（package 被掃到） |
| `IsValidVersion` 靜默剔除 | `tools/lint.sh` 檢查 3、`verify.sh` 失敗時的提示 |
| `loadorder.txt` 覆寫 `willActivate` | 排查「佈署了卻沒生效」 |
