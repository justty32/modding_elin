# Level 1：初始探索 — Elin

## 專案概述

**Elin** 是日本開發者 Lafrontier 開發的沙盒式 roguelike RPG，為經典免費遊戲 **Elona** 的精神續作。玩家在開放世界中自由探索、戰鬥、建造、經商，無固定主線劇情。

- **Steam 商店**：Elin (App ID: 3065150)
- **開發者**：Lafrontier (DK / gottyduke)
- **發行狀態**：Early Access（2024 年起）
- **遊戲引擎**：Unity (Mono backend，非 IL2CPP)
- **Modding 框架**：BepInEx 5.x（官方內建）+ 官方 ModdingKit

## 目錄結構

```
Elin/                               # 遊戲根目錄 (~/.local/share/Steam/steamapps/common/Elin/)
├── BepInEx/                        # Modding 框架（官方預裝）
│   ├── config/BepInEx.cfg          # BepInEx 設定
│   ├── core/                       # BepInEx 核心 (Harmony, Mono.Cecil, MonoMod)
│   └── plugins/PackageLoader.dll   # 遊戲 Package 載入器
├── Custom/                         # 使用者素材替換（不覆蓋原始檔）
│   ├── Drawing/                    # 自訂繪圖
│   ├── Portrait/                   # 自訂肖像 (含 overlay)
│   ├── Skin/                       # 自訂外觀
│   └── Sound/BGM/                  # 自訂背景音樂
├── Elin_Data/                      # Unity 資料目錄
│   ├── Managed/                    # .NET 組件 (核心遊戲邏輯)
│   │   ├── Elin.dll                # 主遊戲邏輯 (3.4MB)
│   │   ├── Assembly-CSharp.dll     # Unity 啟動橋接 (6KB)
│   │   ├── Plugins.dll             # 插件核心
│   │   ├── Plugins.Modding.dll     # Modding 框架
│   │   ├── Plugins.Scripting.dll   # 腳本引擎
│   │   ├── Plugins.UI.dll          # UI 系統
│   │   └── ...（約 100 個組件）
│   ├── Plugins/x86_64/             # 原生插件 (Steamworks.NET)
│   ├── Resources/                  # Unity 內建資源
│   └── ScriptingAssemblies.json    # 腳本組件清單
├── Package/                        # 遊戲內容包（模組化架構）
│   ├── _Elona/                     # 核心遊戲內容包（builtin, priority -100）
│   │   ├── package.xml
│   │   ├── Data/Source/            # 遊戲資料（二進位序列化 .NET 物件）
│   │   ├── Map/ Map Piece/         # 地圖與地圖碎片
│   │   ├── Actor/ Widget/ Texture/ # 角色、元件、貼圖
│   │   ├── Portrait/ Etc/ Lang/    # 肖像、雜項、語言
│   │   └── Data/PCC/               # 玩家角色資料
│   ├── _ModdingKit/                # 官方 Modding 工具包（builtin, priority -90）
│   │   ├── package.xml
│   │   ├── ElinModdingKit.dll      # ModdingKit 執行期
│   │   ├── Microsoft.CodeAnalysis*.dll  # Roslyn C# 編譯器
│   │   ├── LangMod/                # 語言 Mod 工具
│   │   └── Source/ModdingKit/      # ModdingKit 原始碼（開放參考）
│   ├── _Lang_Chinese/              # 簡體中文語言包（builtin, priority -10）
│   │   ├── package.xml
│   │   └── Lang/CN/                # 中文語言檔
│   └── Mod_Slot/                   # 內建小遊戲範例（builtin, priority -5）
│       ├── package.xml
│       └── Minigame.CustomSlots.dll
├── User/                           # 使用者內容（存檔與自訂內容）
│   ├── Map/ Map Piece/             # 自訂地圖
│   ├── PCC/                        # 自訂角色
│   ├── Scene/                      # 自訂場景
│   ├── Texture Replace/            # 貼圖替換
│   ├── Lot Template/               # 地段模板
│   └── Widget/                     # 自訂元件
├── Elin.exe                        # 遊戲執行檔（Windows PE，透過 Proton 執行）
├── UnityPlayer.dll                 # Unity 引擎執行期
├── doorstop_config.ini             # BepInEx 注入設定
├── winhttp.dll                     # BepInEx 代理 DLL（劫持 Unity 載入流程）
└── MonoBleedingEdge/               # Mono 執行環境
```

## 技術棧

| 層級 | 技術 | 用途 |
|---|---|---|
| 遊戲引擎 | Unity 2022+ (Mono backend) | 渲染、物理、資源管理 |
| .NET 執行期 | Mono (mscorlib 4.6k) | C# 執行環境 |
| Modding 框架 | BepInEx 5.x + Harmony | 執行期修補、插件載入 |
| 腳本編譯器 | Microsoft.CodeAnalysis (Roslyn) | 執行期 C# 腳本編譯 |
| UI | Unity UI (uGUI) + TextMeshPro | 遊戲介面 |
| 動畫 | DOTween / DOTween Pro | UI 與物件動畫 |
| 非同步 | UniTask | C# async/await 替代方案 |
| 資料序列化 | .NET BinaryFormatter（遊戲資料）、Newtonsoft.Json | 存檔、設定 |
| 試算表讀取 | NPOI | Excel 匯入（開發期） |
| 網路 | Steamworks.NET + Heathen | Steam 整合（多人、Workshop） |
| CLI 工具 | Reflex CLI | 遊戲內開發者主控台 |
| 打包壓縮 | Ionic.Zip.Unity、SharpZipLib、LZ4 | 資源打包與壓縮 |

## 入口點

1. **Steam 啟動** → Proton → `Elin.exe`
2. **BepInEx 注入**：`winhttp.dll` 代理 → `doorstop_config.ini` → `BepInEx\core\BepInEx.Preloader.Unity.dll`
3. **Unity 啟動** → `Assembly-CSharp.dll`（極小，僅 6KB）→ `Elin.dll`（3.4MB 主邏輯）
4. **Package 載入**：`BepInEx\plugins\PackageLoader.dll` → 掃描 `Package/` → 依 `loadPriority` 載入
5. **ModdingKit 啟動**：`EModdingKit.Awake()` → 初始化 Reflex CLI → `Start()` 時設定 `EScriptProvider` + 編譯所有 Package 腳本 → `OnStartCore()` 設定異常處理與 Mod 完整性檢查

## 建置與執行指令

### 透過 Steam/Proton 執行
```bash
# 正常啟動（透過 Steam）
steam steam://rungameid/3065150

# 直接透過 Proton 執行
cd ~/.local/share/Steam/steamapps/common/Elin
python3 ~/.local/share/Steam/steamapps/common/Proton\ -\ Experimental/proton run Elin.exe
```

### ModdingKit 建置（開發 ModdingKit 本身才需要）
```bash
# 需要 .NET SDK 10.x
export ElinGamePath=~/.local/share/Steam/steamapps/common/Elin
git clone https://github.com/gottyduke/Elin.Plugins.git
cd Elin.Plugins/ModdingKit/
dotnet restore ./ModdingKit --locked-mode
dotnet build ./ModdingKit -c Debug -o ./out --no-restore
```

## Modding 架構總覽

Elin 的 Mod 系統是多層次的，從輕量到深度依序為：

```mermaid
graph TD
    A[Custom/ 素材替換] --> B[User/ 使用者內容]
    B --> C[Package 腳本 Mod]
    C --> D[Package 完整 Mod]
    D --> E[BepInEx 插件 Mod]
    
    A1[貼圖/音效/肖像] --- A
    B1[地圖/角色/場景] --- B
    C1[Roslyn C# 腳本<br/>執行期動態編譯] --- C
    D1[Package 目錄<br/>含腳本+資料+素材] --- D
    E1[已編譯 DLL<br/>完整 Harmony 權限] --- E
```

### 各層級能力對照

| 能力 | Custom/ | User/ | Package 腳本 | Package 完整 | BepInEx 插件 |
|---|---|---|---|---|---|
| 素材替換 | ✅ | ✅ | ✅ | ✅ | ✅ |
| 自訂地圖/角色 | ❌ | ✅ | ✅ | ✅ | ✅ |
| 新增遊戲邏輯 | ❌ | ❌ | ✅ (C#) | ✅ | ✅ |
| Harmony 修補 | ❌ | ❌ | ✅ | ✅ | ✅ |
| 存取內部 API | ❌ | ❌ | 受限 | 受限 | 完整 |
| 跨 Mod 通訊 | ❌ | ❌ | ✅ (event) | ✅ | ✅ |
| Steam Workshop | ❌ | 部分 | ✅ | ✅ | ❌ |

## 關鍵發現

1. **官方對 Modding 極為友善**：BepInEx 預裝、ModdingKit 內建原始碼、Package 系統支援 Steam Workshop
2. **遊戲資料採二進位序列化**：`_Elona/Data/Source/` 下的 `SourceChara`、`SourceRace` 等是 .NET BinaryFormatter 產物，不是明文 JSON/XML
3. **Roslyn 執行期編譯是核心特色**：Package 的 `Script/` 目錄下 `.cs` 檔案由 Roslyn 在遊戲啟動時動態編譯成 DLL，支援 hot-reload（檔案監視器）
4. **內建中文支援**：`_Lang_Chinese` 是官方內建 Package
5. **ModdingKit 原始碼公開**：`Package/_ModdingKit/Source/` 目錄下有完整的 ModdingKit C# 原始碼，可作為 Mod 開發參考
