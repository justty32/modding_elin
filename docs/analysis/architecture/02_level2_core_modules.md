# Level 2：核心模組職責 — Elin

## 主要組件架構

```mermaid
graph TD
    subgraph "BepInEx 層"
        BE[BepInEx Preloader]
        HARMONY[Harmony]
        PL[PackageLoader.dll]
    end
    
    subgraph "Unity 啟動層"
        ACS[Assembly-CSharp.dll<br/>6KB bootstrap]
    end
    
    subgraph "核心遊戲層"
        ELIN[Elin.dll<br/>3.4MB 主遊戲邏輯]
        PLUGINS[Plugins.dll<br/>插件核心]
    end
    
    subgraph "插件子系統"
        PM[Plugins.Modding.dll<br/>Modding 框架]
        PS[Plugins.Scripting.dll<br/>腳本引擎]
        PU[Plugins.UI.dll<br/>UI 系統]
        PA[Plugins.ActorSystem.dll<br/>角色系統]
        PBC[Plugins.BaseCore.dll<br/>基礎核心]
        PD[Plugins.Dungen.dll<br/>地城生成]
        PNS[Plugins.NoiseSystem.dll<br/>雜訊系統]
        PNG[Plugins.NameGen.dll<br/>名稱生成]
        PMK[Plugins.Etc.Markov.dll<br/>馬可夫鏈]
        PSO[Plugins.Sound.dll<br/>音效]
        PTW[Plugins.Tween.dll<br/>動畫]
        PCL[Plugins.Calc.dll<br/>計算]
        PUT[Plugins.Util.dll<br/>工具函式]
    end
    
    subgraph "ModdingKit 層"
        EMK[ElinModdingKit.dll<br/>92KB ModdingKit]
        ROSLYN[Microsoft.CodeAnalysis<br/>Roslyn C# 編譯器]
        REFLEX[Reflex.dll<br/>CLI 主控台]
    end
    
    subgraph "第三方依賴"
        DOT[DOTween]
        UT[UniTask]
        NP[NPOI]
        NJ[Newtonsoft.Json]
        SW[Steamworks.NET]
    end
    
    BE --> ACS
    PL --> PM
    ACS --> ELIN
    ELIN --> PLUGINS
    PLUGINS --> PM
    PLUGINS --> PS
    PLUGINS --> PU
    PLUGINS --> PA
    PLUGINS --> PBC
    EMK --> BE
    EMK --> ROSLYN
    EMK --> REFLEX
    EMK --> PM
```

## 組件職責詳解

### 1. BepInEx 層

| 組件 | 檔案 | 職責 |
|---|---|---|
| BepInEx Preloader | `BepInEx/core/BepInEx.Preloader.Unity.dll` | Unity 啟動前注入，載入 Harmony 與插件 |
| Harmony | `BepInEx/core/0Harmony.dll` | 執行期 IL 修補引擎 |
| PackageLoader | `BepInEx/plugins/PackageLoader.dll` | 掃描 `Package/` 目錄，依 `loadPriority` 載入遊戲內容包 |

**注入流程**：Steam → Proton → `Elin.exe` → `winhttp.dll`（代理劫持）→ `doorstop_config.ini` → `BepInEx.Preloader.Unity.dll` → Unity 啟動

### 2. 核心遊戲層

#### Elin.dll（3.4MB）— 主遊戲邏輯
- **推測包含**：遊戲世界狀態、存檔系統、地圖管理、戰鬥系統、經濟、對話、任務等核心遊戲玩法
- **角色**：`EClass`（全域核心類別）、`Scene`（場景管理）、`Dialog`（對話系統）、`GameIOContext`（存檔 IO）
- **標記**：未反編譯，上述為從 ModdingKit 原始碼推測的公開 API

#### Plugins.dll（221KB）— 插件核心
- 插件載入/管理基礎設施
- `BaseModManager`：事件系統中樞，管理所有 Package 的載入、啟用與事件發布
- `ModManager`：管理已啟用 Mod、提供查詢 API
- `ModUtil`：Mod 工具類別（找檔案提供者、記錄錯誤等）

### 3. 插件子系統

#### Plugins.Modding.dll（76KB）— Modding 框架
- Package 系統核心：`BaseModPackage`、`ModPackage`
- `package.xml` 解析與驗證
- `loadPriority` 排序與依賴解析
- Steam Workshop 整合
- `ModIntegrity`：存檔時記錄已啟用 Mod 清單，讀檔時檢查是否有 Mod 遺失

#### Plugins.Scripting.dll（14KB）— 腳本引擎
- `EScript`：腳本系統入口
- `IScriptProvider` 介面：腳本提供者抽象
- `EScriptRunner`：包裝已編譯腳本的執行委派

#### Plugins.UI.dll（267KB）— UI 系統
- `ELayer`、`EGui`：UI 層管理
- `LayerDebug`、`LayerConsole`：開發者面板

#### 其餘插件
| 組件 | 大小 | 推測職責 |
|---|---|---|
| Plugins.ActorSystem.dll | 38KB | 角色行為、AI 系統 |
| Plugins.BaseCore.dll | 166KB | 基礎資料結構與演算法 |
| Plugins.Dungen.dll | 51KB | 隨機地城生成 |
| Plugins.NoiseSystem.dll | 16KB | Perlin/Simplex 雜訊（地形生成） |
| Plugins.NameGen.dll | 13KB | 隨機名稱生成 |
| Plugins.Etc.Markov.dll | 47KB | 馬可夫鏈文字生成 |
| Plugins.Sound.dll | 27KB | 音效管理 |
| Plugins.Tween.dll | 55KB | DOTween 封裝 |
| Plugins.Calc.dll | 4KB | 遊戲計算公式 |
| Plugins.Util.dll | 28KB | 通用工具 |

### 4. ModdingKit 層

#### ElinModdingKit.dll（92KB）— ModdingKit 核心
- `EModdingKit`：BepInEx 插件入口，繼承 `BaseUnityPlugin`
- `EScriptCompiler`：Roslyn C# 執行期編譯引擎
- `EScriptLoader`：編譯後的腳本載入/卸載/熱重載
- `EScriptProvider`：`IScriptProvider` 實作，提供腳本評估與編譯
- `EScriptOptions`：編譯選項（預設參考組件、命名空間、前處理器）
- `EConsole`：遊戲內開發者主控台
- `EPipe`：外部命名管道主控台（`\\.\pipe\Elin\Console`）
- `EDebugInfo`：開發者除錯面板（Alt+M）
- `TypeQualifier`：動態型別解析（支援從字串解析型別）

#### 腳本編譯流程
```mermaid
sequenceDiagram
    participant PKG as Package
    participant EMK as EModdingKit
    participant ESC as EScriptCompiler
    participant ROS as Roslyn
    participant ESL as EScriptLoader
    participant ASM as AppDomain
    
    EMK->>EMK: Start() 呼叫 LoadAllPackageScripts()
    loop 每個已啟用 User Mod
        EMK->>PKG: 掃描 Package/*/Script/*.cs
        PKG-->>EMK: 腳本檔案清單
        EMK->>ESC: PackageScriptCompiler.Compile()
        ESC->>ESC: 計算 SHA256 雜湊
        alt DLL 已存在且雜湊匹配
            ESC-->>EMK: 回傳現有 DLL 路徑
        else 需要重新編譯
            ESC->>ROS: CSharpCompilation.Create()
            ROS-->>ESC: 編譯結果
            ESC->>ESC: Emit DLL + PDB
        end
        EMK->>ESL: TryLoadScript(assemblyPath)
        ESL->>ASM: Assembly.Load(bytes)
        ESL->>ESL: RegisterScript() + InvokeScriptMethod("EScriptLoad")
        ESL->>EMK: 設定 FileWatcher 監視 .cs 變更
    end
```

### 5. 事件系統

ModdingKit 透過 `BaseModManager` 提供事件系統，支援 Mod 間通訊：

- `BaseModManager.SubscribeEvent<T>(event, callback)` — 訂閱事件
- `BaseModManager.PublishEvent(event, data)` — 發布事件

已知事件：
| 事件 | 型別參數 | 時機 |
|---|---|---|
| `EVENT.PostLoad` | `GameIOContext` | 存檔讀取後 |
| `EVENT.PostSave` | `GameIOContext` | 存檔寫入後 |
| `escript.script_loaded` | `Assembly` | 腳本載入後 |
| `escript.script_unloaded` | `Assembly` | 腳本卸載前 |

## Package 系統架構

### Package 載入優先序

Package 依 `loadPriority` 由小到大載入（越小越先）：

| Package | Priority | 類型 | 說明 |
|---|---|---|---|
| `_Elona` | -100 | builtin | 核心遊戲內容 |
| `_ModdingKit` | -90 | builtin | Modding 工具 |
| `_Lang_Chinese` | -10 | builtin | 中文語言 |
| `Mod_Slot` | -5 | builtin | 小遊戲範例 |
| User Mods | >0 | user | Steam Workshop / 手動安裝 |

### package.xml 結構

```xml
<Meta>
  <title>顯示名稱</title>
  <id>唯一識別碼</id>
  <author>作者</author>
  <builtin>true</builtin>        <!-- 內建包，無法被停用 -->
  <loadPriority>-90</loadPriority> <!-- 載入順序，越小越先 -->
  <version>0.23.317</version>
  <description>描述文字</description>
</Meta>
```

### Package 目錄約定

```
MyMod/                    # Package 根目錄（放在 Package/ 下）
├── package.xml           # 必要：中繼資料
├── Script/               # 選用：C# 腳本（執行期 Roslyn 編譯）
│   └── *.cs
├── Lang/                 # 選用：語言檔
│   └── CN/ EN/ JP/
├── Texture/              # 選用：貼圖素材
├── Map/ Map Piece/       # 選用：地圖
├── Actor/ Widget/        # 選用：角色/元件
└── Data/                 # 選用：遊戲資料
    └── Source/           # 二進位序列化 SourceData
```

## 遊戲資料系統

### Source 資料格式

`_Elona/Data/Source/` 下的檔案是 .NET `BinaryFormatter` 序列化的 `List<SourceXxx.Row>` 物件：

| 檔案 | 對應型別 | 內容 |
|---|---|---|
| `SourceChara` | `SourceChara+Row` | 角色定義（NPC、怪物） |
| `SourceRace` | `SourceRace+Row` | 種族定義（屬性、技能、外觀） |
| `SourceElement` | — | 元素/屬性系統 |
| `SourceMaterial` | — | 材質定義 |
| `SourceFaction` | — | 陣營/勢力 |
| `SourceJob` | — | 職業定義 |
| `SourceAct` | — | 行動/技能 |
| `SourceObj` | — | 物件定義 |
| `SourceQuest` | — | 任務資料 |
| `SourceArea` | — | 區域類型 |
| `SourceBlock` | — | 區塊/地形 |
| `SourceFloor` | — | 地板類型 |
| `SourceLiquid` | — | 液體類型 |
| `SourceCategory` | — | 分類系統 |
| `SourcePerson` | — | 人物模板 |
| `SourceCheck` | — | 檢查/條件 |

### SourceRace.Row 欄位範例

從 `SourceRace` 二元資料中可辨識的欄位：
- `id`, `name`, `name_JP` — 識別與名稱
- `playable` — 是否可玩
- `sex` — 性別設定
- `pic`, `pic2` — 肖像 ID
- `DV`, `PV` — 防禦值/保護值
- `life`, `mana` — 基礎生命/魔力
- `STR`, `END`, `DEX`, `PER`, `LER`, `WIL`, `MAG`, `CHA` — 八項屬性
- `SPD` — 速度
- `material` — 身體材質
- `elements` — 元素親和
- `skill` — 種族技能
- `martial` — 武術天賦
- `meleeStyle`, `castStyle` — 戰鬥風格
- `raceBit` — 種族標記（位元旗標）
- `age` — 年齡公式（如 `r(30)+15`）
- `blood` — 血液類型
- `breeder` — 繁殖力
- `height` — 身高
- `figure` — 體型/裝備槽
- `elementMap` — 元素對應表
- `detail`, `detail_JP` — 描述文字

## 資料流

```mermaid
graph LR
    subgraph "開發期"
        EXCEL[Excel 試算表] -->|NPOI 匯入| BIN[BinaryFormatter<br/>Source* 檔案]
    end
    
    subgraph "執行期載入"
        BIN -->|Plugins.Modding| MEM[遊戲記憶體<br/>SourceData.Row]
        XML[package.xml] -->|PackageLoader| PM[PackageManager]
        CS[Script/*.cs] -->|Roslyn 編譯| DLL[執行期 DLL]
    end
    
    subgraph "遊戲執行"
        MEM --> GAME[遊戲實體<br/>Chara/Thing/Zone]
        DLL --> GAME
        PM --> GAME
    end
    
    subgraph "存檔"
        GAME -->|GameIOContext| SAVE[存檔]
        PM -->|ModIntegrity| SAVE
    end
```

## 關鍵耦合點（Mod 開發切入點）

### 1. Harmony Patch 點
- 任何 `Elin.dll` 或 `Plugins.*.dll` 中的 public/internal 方法都可透過 Harmony 修補
- ModdingKit 預設引用了所有核心組件作為 Roslyn 編譯參考

### 2. 事件訂閱
```csharp
// 存檔讀取後執行
BaseModManager.SubscribeEvent<GameIOContext>(EVENT.PostLoad, ctx => {
    // 自訂邏輯
});
```

### 3. 腳本生命週期
```csharp
// Package Script/ 中的 .cs 檔案
public static void EScriptLoad() {
    // 腳本載入時執行（註冊 Harmony patch、訂閱事件等）
}

public static void EScriptUnload() {
    // 腳本卸載時清理
}
```

### 4. Reflex CLI 命令註冊
```csharp
[ConsoleCommandClassCustomizer("my_mod")]
public static class MyModCommands {
    [ConsoleCommand("hello")]
    public static string Hello() => "Hello from my mod!";
}
```

### 5. 內建命名空間
ModdingKit 預設匯入以下命名空間供腳本使用，無需 `using`：
- `System`, `System.Collections`, `System.Collections.Generic`, `System.IO`, `System.Linq`, `System.Text`, `System.Text.RegularExpressions`, `System.Reflection`
- `HarmonyLib` — Harmony 修補
- `EModding`, `EModding.API`, `EModding.Helper`, `EModding.Helper.Runtime`, `EModding.Helper.Runtime.Exceptions`
- `UnityEngine`, `UnityEngine.UI`
- `ReflexCLI.Attributes` — CLI 屬性
- `Newtonsoft.Json`, `Newtonsoft.Json.Serialization`
