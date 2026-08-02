# Level 3：Modding 架構深度分析

> 本層級依循模板 A（遊戲原始碼分析），根據使用者目標（mod 開發）調整關注點。

## Modding 總覽

Elin 提供五種 Mod 層級，由簡到深：

| 層級 | 技術 | 難度 | 能力範圍 | Steam Workshop |
|---|---|---|---|---|
| 1. 素材替換 | 檔案覆蓋 | ⭐ | 貼圖/音效/肖像 | ✅ |
| 2. Source Sheet | Excel → 二進位 | ⭐⭐ | 新增角色/物品/種族/區域 | ✅ |
| 3. C# 腳本 | Roslyn 執行期編譯 | ⭐⭐⭐ | 新邏輯 + Harmony Patch | ✅ |
| 4. Harmony Patch | IL 修補 | ⭐⭐⭐⭐ | 修改任何既有行為 | ✅ (包在腳本內) |
| 5. BepInEx 插件 | 已編譯 DLL | ⭐⭐⭐⭐⭐ | 完整 API 存取 | ❌ |

## 層級 1：素材替換

### 原理
遊戲載入素材時，會先檢查 `Custom/` 目錄和已啟用的 Mod Package，優先使用找到的替換素材。

### 做法
在 Mod 的 `Package/<ModName>/` 下建立對應子目錄：

| 目錄 | 用途 | 格式 |
|---|---|---|
| `Texture Replace/` | 替換 sprite | `{spritesheet}_{tile}.png`（如 `objC_2115.png`） |
| `Portrait/` | 新增/替換肖像 | `{id}.png` |
| `Sound/BGM/` | 背景音樂 | `.ogg` / `.wav` |
| `Skin/` | 自訂外觀 | `.png` |

### 驗證方式
- 貼圖替換：遊戲內選單 `Esc → Tools → Texture Viewer` 確認
- 肖像：建立角色或遇到對應 NPC 時確認

## 層級 2：Source Sheet Mod

### 原理
遊戲資料（角色、物品、種族、區域…）的權威來源是開發者在 Google Sheets 上的 Excel 表。Mod 透過提供 `.xlsx` 覆蓋表來新增或修改資料列。

遊戲啟動時 `SourceManager.Init()` 會匯入所有 Package 的 Source Sheet。

### 核心資料表

| 資料表 | Google Sheets | 涵蓋內容 |
|---|---|---|
| **SourceGame.xlsx** | [連結](https://docs.google.com/spreadsheets/d/16-LkHtVqjuN9U0rripjBn-nYwyqqSGg_) | Elements, Formulas(Calc), Stats, Checks, Factions, Religions, Zones, Zone Affixes, Quests, Areas, Home Resources, Research, Persons |
| **SourceChara.xlsx** | [連結](https://docs.google.com/spreadsheets/d/1CJqsXFF2FLlpPz710oCpNFYF4W_5yoVn) | Characters(Chara), Barks(CharaTalk), Tactics, Races, Jobs, Hobbies |
| **SourceCard.xlsx** | [連結](https://docs.google.com/spreadsheets/d/175DaEeB-8qU3N4iBTnaal1ZcP5SU6S_Z) | Things, Foods, Recipes, SpawnLists, Categories, Collectables, KeyItems |

### 做法

1. 從 Google Sheets 下載對應的 `.xlsx` 模板
2. 在 Mod 目錄下建立 `Data/Source/` 子目錄
3. 放入只含你要新增/修改的列的 `.xlsx` 檔案（不需要整份表）
4. 欄位名稱對應原始碼中的 `SourceXxx.Row` 屬性（參見 [Level 2 分析](02_level2_core_modules.md#sourceracerow-欄位範例)）

### 範例：新增自訂種族

在 `Data/Source/SourceRace.xlsx` 中新增一列：
- `id`: `my_custom_race`
- `name`: `Custom Race`
- `playable`: `1`
- `STR`, `END`, `DEX`…：設定屬性值
- `skill`: `rsHealing 3`…
- …等

## 層級 3：C# 腳本 Mod

### 原理
ModdingKit 在遊戲啟動時掃描所有已啟用 Mod 的 `Script/` 目錄，以 Roslyn 編譯 `.cs` 檔案為 DLL，載入後呼叫 `EScriptLoad()`。

### 編譯環境
- **C# 語言版本**：14（最新）
- **預設參考組件**：`Elin.dll`、`Plugins.*.dll`、`UnityEngine.dll`、`0Harmony.dll` 等（見 `EScriptOptions.DefaultReferences`）
- **預設命名空間**：`System.*`、`UnityEngine`、`HarmonyLib`、`EModding.*`、`Newtonsoft.Json` 等

### 生命週期

```csharp
// Script/MyMod.cs（放在 Package/MyMod/Script/ 下）

// 腳本載入時（遊戲啟動或 cs.recompile）
public static void EScriptLoad()
{
    // 註冊 Harmony patch
    var harmony = new Harmony("my.mod.id");
    harmony.PatchAll();
    
    // 訂閱事件
    BaseModManager.SubscribeEvent<GameIOContext>(EVENT.PostLoad, OnGameLoaded);
}

// 腳本卸載時
public static void EScriptUnload()
{
    // 清理資源
}
```

### Hot Reload
ModdingKit 會監視 `Script/` 目錄的 `.cs` 檔案變更。修改後遊戲內會彈出提示，執行 `cs.recompile` 主控台指令即可重新載入。

## 層級 4：Harmony Patch

### 原理
Harmony 是 .NET 執行期 IL 修補框架，能在任何方法前/後插入自訂邏輯，或完全取代方法。

### Prefix Patch（方法執行前）
```csharp
[HarmonyPatch(typeof(Card), nameof(Card.MakeEgg))]
[HarmonyPrefix]
internal static void DoubleEggs(ref int num)
{
    num = 2;  // 修改參數：原本生 1 顆蛋 → 生 2 顆
}
```

### Postfix Patch（方法執行後）
```csharp
[HarmonyPatch(typeof(Card), nameof(Card.MakeEgg))]
[HarmonyPostfix]
internal static void RenameEgg(Thing __result)
{
    __result.name = "Golden Egg";  // 修改回傳值
}
```

### Prefix Skip（完全取代方法）
```csharp
[HarmonyPatch(typeof(Card), nameof(Card.MakeEgg))]
[HarmonyPrefix]
internal static bool DropTaxBillInstead(ref Thing __result)
{
    __result = ThingGen.Create("bill_tax");
    return false;  // 跳過原始方法
}
```

### 執行期修改 Source 資料
```csharp
[HarmonyPatch(typeof(SourceManager), nameof(SourceManager.Init))]
[HarmonyPrefix]
internal static void EditSources()
{
    var sources = EMono.sources;
    var row = sources.things.rows.Find(r => r.id == "bone");
    row.name = "Modified Bone";  // 改名
}
```

## 層級 5：BepInEx 插件

### 原理
直接編譯成 `.dll` 放在 `BepInEx/plugins/` 下。比 Package 腳本擁有更多控制權（更早載入、無 Roslyn 編譯步驟），但無法透過 Steam Workshop 分發。

### 基本結構
```csharp
[BepInPlugin("my.plugin.id", "My Plugin", "1.0.0")]
public class MyPlugin : BaseUnityPlugin
{
    private void Awake()
    {
        // 最早載入點
        var harmony = new Harmony("my.plugin.id");
        harmony.PatchAll();
    }
}
```

## 事件系統 API

`BaseModManager.SubscribeEvent<T>(EventId, Action<T>)` 支援的事件：

### 存檔 IO
| 事件 | 屬性替代 | 參數 | 時機 |
|---|---|---|---|
| `EVENT.PreLoad` | `[ElinPreLoad]` | `GameIOContext` | 讀檔前 |
| `EVENT.PostLoad` | `[ElinPostLoad]` | `GameIOContext` | 讀檔後 |
| `EVENT.NewGame` | `[ElinPostLoad]` | `GameIOContext` | 新遊戲 |
| `EVENT.PreSave` | `[ElinPreSave]` | `GameIOContext` | 存檔前 |
| `EVENT.PostSave` | `[ElinPostSave]` | `GameIOContext` | 存檔後 |

### 遊戲系統
| 事件 | 屬性替代 | 參數 | 時機 |
|---|---|---|---|
| `EVENT.CharaCreated` | `[ElinCharaOnCreate]` | `Chara` | 角色建立後 |
| `EVENT.ThingCreated` | `[ElinThingOnCreate]` | `Thing` | 物品建立後 |
| `EVENT.ActPerformed` | `[ElinActPerform]` | `Act` | 行動執行後 |
| `EVENT.PreSceneInit` | — | `Scene.Mode` | 場景初始化前 |
| `EVENT.PostSceneInit` | — | `Scene.Mode` | 場景初始化後 |

### Source Data
| 事件 | 屬性替代 | 時機 |
|---|---|---|
| `EVENT.SourceImporting` | — | Source 匯入前 |
| `EVENT.SourceImported` | — | Source 匯入後 |
| `EVENT.SourceLangSet` | — | 語言設定 |

### 右鍵選單註冊
```csharp
// 註冊一個右鍵選單項目
ModUtil.AddContextMenuEntry("SubGroup/MyButton", "My Button Text");
```
屬性替代：`[ElinContextMenuEntry]`

## 關鍵 API 速查

| API | 來源 | 用途 |
|---|---|---|
| `EClass._map` | `Elin.dll` | 當前地圖 |
| `EClass.core` | `Elin.dll` | 遊戲核心 |
| `EMono.sources` | `Plugins.BaseCore.dll` | SourceManager 實例 |
| `ThingGen.Create(id)` | `Elin.dll` | 建立物品 |
| `CharaGen.Create(id)` | `Elin.dll` | 建立角色 |
| `EScript.EvaluateScript(script)` | `Plugins.Scripting.dll` | 評估 C# 腳本 |
| `ModUtil.FindSourceRowPackage(row)` | `Plugins.Modding.dll` | 找出哪個 Package 提供了某資料列 |

## 開發工作流建議

### 最常見的 Mod 開發流程
1. **確定目標**：要新增內容還是修改既有行為？
2. **選擇層級**：純資料 → Sheet Mod；要改行為 → 腳本 + Harmony
3. **建立 Package**：`Package/MyMod/` + `package.xml`
4. **開發與測試**：修改 `.cs` → 遊戲內 `cs.recompile` → 驗證
5. **發布**：遊戲內 Mod Viewer → Publish → Steam Workshop

### 除錯工具
- **遊戲內主控台**：Reflex CLI，支援 `cs.eval` 直接執行 C#
- **外部主控台**：Named Pipe `\\.\pipe\Elin\Console`（Windows only，Linux/Proton 環境下不可用）
- **開發者面板**：`Alt+M` 查看滑鼠指向的物件資訊
- **除錯面板**：`mod.debug` 主控台指令
- **遊戲日誌**：`%localappdata%low/Lafrontier/Elin/Player.log`（Windows）；Proton 下在對應的 `compatdata` prefix 中
