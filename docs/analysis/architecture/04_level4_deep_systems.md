# Level 4：深入系統分析 — 大地圖生成 + PoE 天賦樹

> 模板 A（遊戲原始碼分析）：L4 戰鬥/技能樹/背包道具，針對使用者目標調整為**地圖生成**與**天賦樹系統**。

## A. 地圖生成系統深度分析

### A.1 架構總覽

```mermaid
graph TD
    subgraph "世界層"
        WORLD[World : Spatial]
        REGION[Region extends Zone]
        ELOMAP[EloMap : EClass]
        ELOMAP_ACTOR[EloMapActor]
    end
    
    subgraph "區域層"
        ZONE[Zone : Spatial]
        ZONE_BP[ZoneBlueprint]
        ZONE_PROFILE[ZoneProfile]
        ZONE_GEN[Zone.Generate]
    end
    
    subgraph "地圖生成層"
        MAPGEN[MapGen : BaseMapGen]
        MAPGEN_DUNGEN[MapGenDungen]
        MAPGEN_REGION[MapGenRegion]
        BASEMAPGEN[BaseMapGen]
    end
    
    subgraph "地圖層"
        MAP[Map : MapBounds, IPathfindGrid]
        CELL[Cell]
        MAP_PIECE[MapPiece]
    end
    
    WORLD --> REGION
    REGION --> ELOMAP
    ELOMAP --> ELOMAP_ACTOR
    ZONE --> ZONE_BP
    ZONE --> ZONE_PROFILE
    ZONE --> ZONE_GEN
    ZONE_GEN --> MAPGEN
    ZONE_GEN --> MAPGEN_DUNGEN
    ZONE_GEN --> MAPGEN_REGION
    MAPGEN --> BASEMAPGEN
    MAPGEN --> MAP
    MAP --> CELL
    MAP --> MAP_PIECE
```

### A.2 核心類別

#### World (`World.cs:3`)
- 繼承 `Spatial`，代表整個遊戲世界
- 只有一個子節點：`Region`（`children[0] as Region`）
- 管理 `GameDate`、`Season`、`Weather`、`Schedule`
- `ether` 值（以太風）

#### EloMap (`EloMap.cs:7`)
- **世界地圖的視覺化表示**
- `EloMap.TileInfo`：每個地圖格的描述
  - `sprite`、`blocked`、`sea`、`shore`
  - `isRoad`、`roadLeft/Right/Up/Down`
  - `source`：`SourceGlobalTile.Row`（含 `zoneProfile`、`alias`）
  - `CanEmbark`：`idZoneProfile != null` 時可進入
- `EloMap.Cell`：每個地圖格的運行時狀態
  - `zone`：該格的 `Zone` 實例
  - `obj`：物件 ID
- 使用 `TilemapGroup`（SuperTilemapEditor）渲染
- 多層 tilemap：`seaMap`、`fogmap`、`objScatterMap`、`objmap`、`extramap`、`cloudmap`
- **關鍵方法**：`Init(EloMapActor)` 初始化 tilemap 層

#### Zone (`Zone.cs:11`)
- 繼承 `Spatial`，實作 `ICardParent`、`IInspect`
- **核心屬性**：
  - `map: Map` — 該區域的地圖
  - `bounds: MapBounds` — 邊界
  - `branch: FactionBranch` — 據點
  - `elements: ElementContainerZone` — 區域元素
  - `instance: ZoneInstance` — 隨機副本實例
  - `landFeats: List<int>` — 地形特質
  - `bp: ZoneBlueprint` — 藍圖
  - `subset: MapSubset` — 地圖子集
  - `Generator: MapGenerator` — 地圖生成器（從 `DunGenProfile/Generator_*` 載入）
- **生成流程**（`Zone.cs:2471 Generate()`）：
  ```
  Zone.Generate()
    → bp.GenerateMap(this)      // ZoneBlueprint 驅動生成
      → MapGen 或 MapGenDungen  // 實際地形生成
        → Map.CreateNew(Size)    // 建立地圖
        → GenerateTerrain()     // 生成地形（高度、生態、河流、道路）
        → Populate(map)         // 放置內容（生物、物件、建築）
  ```
- **啟動流程**（`Zone.cs:615 OnCreate()`）：
  ```
  Zone.OnCreate()
    → OnGenerateMap()           // 虛擬方法，子類覆蓋
    → instance?.OnGenerateMap() // 副本實例的生成邏輯
    → AddGlobalCharasOnActivate()
    → OnActivate()              // 虛擬方法，子類覆蓋
  ```
- **子類範例**：`Zone_Town`、`Zone_Dungeon`、`Zone_Wilds`、`Zone_Field`、`Zone_RandomDungeon`、`Zone_User`

#### MapGen (`MapGen.cs:4`)
- 繼承 `BaseMapGen`
- **核心生成步驟**（`OnGenerateTerrain()`）：
  1. `map.CreateNew(Size)` — 建立空白地圖
  2. 根據 `ZoneProfile.GenType` 選擇生成策略（`Underground` / `Sky` / 一般）
  3. `layerBiome.FillHeightMap()` — 生態層高度圖（多次取樣，不同 scale）
  4. `layerHeight.FillHeightMap()` — 地形高度圖（bush、noise）
  5. `layerRiver.FillHeightMap()` — 河流層
  6. `biomeProfiles[num].layerBlock.FillHeightMap()` — 區塊放置
  7. 不同 biome profile 的 material/block 過濾
- **輔助方法**：
  - `MakeNeighbor()` / `MakeRoad()` — 生成相鄰區域連接與道路
  - `ModifyHeight(Map)` — 調整地形高度
  - `MakeRiver(Map)` / `TryMakeRiver()` — 河流生成
  - `Populate(Map)` — 放置實體（NPC、物件、建築）

#### ZoneBlueprint (`ZoneBlueprint.cs`)
- 定義區域名稱、描述、地圖大小、生態類型
- `zoneProfile` 參照 `ZoneProfile`（地形生成參數）
- `GenerateMap(Zone)` 觸發實際生成

### A.3 地圖資料流

```
SourceZone.xlsx (Google Sheets)
  → SourceZone.Row (二進位序列化)
    → Zone.source (Zone 建立時的資料來源)
      → ZoneProfile (地形參數：大小、生態、生成類型)
        → MapGen.GenerateTerrain()
          → Map (Cell[, ] 二維陣列)
            → Cell (每個格子的材質、高度、物件)
```

### A.4 現有 Zone 類型（部分）

| 類別 | 檔案 | 用途 |
|---|---|---|
| `Zone_Town` | `Zone_Town.cs` | 城鎮 |
| `Zone_Dungeon` | `Zone_Dungeon.cs` | 地城 |
| `Zone_Wilds` | `Zone_Wilds.cs` | 野外 |
| `Zone_Field` | `Zone_Field.cs` | 平原/田野 |
| `Zone_RandomDungeon` | `Zone_RandomDungeon.cs` | 隨機地城 |
| `Zone_RandomDungeonFactory` | `Zone_RandomDungeonFactory.cs` | 隨機地城工廠 |
| `Zone_User` | `Zone_User.cs` | 使用者自訂區域 |
| `Zone_StartSite` | `Zone_StartSite.cs` | 起始地點 |
| `Zone_Civilized` | `Zone_Civilized.cs` | 文明區域（基礎類別） |
| `Zone_Underground` | `Zone_Underground.cs` | 地下 |

## B. 角色進階系統深度分析（Element/Feat）

### B.1 架構總覽

```mermaid
graph TD
    subgraph "資料層"
        SE[SourceElement.Row]
        SE_CAT[category: attribute/skill/ability/feat]
        SE_GROUP[group: 分組]
        SE_REQ[req: string[] 需求]
        SE_COST[cost: int[] 花費]
        SE_TAG[tag: string[] 標籤]
        SE_PARENT[aliasParent/aliasRef/parentFactor]
    end
    
    subgraph "執行期層"
        EC[ElementContainer]
        EL[Element]
        FEAT[Feat extends Element]
        EL_DICT[dict: Dictionary int, Element]
    end
    
    subgraph "角色層"
        CHARA[Chara : Card]
        CHARA_ELEM[elements: ElementContainer]
        CHARA_UPG[c_upgrades: CharaUpgrade]
        CHARA_FEAT[feat: int 剩餘 feat 點數]
    end
    
    subgraph "UI層"
        LAYER_ABILITY[LayerAbility]
        LAYER_TACTICS[LayerTactics]
        LAYER_TECH[LayerTech]
    end
    
    SE --> EL
    EL --> FEAT
    EC --> EL_DICT
    CHARA --> CHARA_ELEM
    CHARA_ELEM --> EC
    CHARA --> CHARA_UPG
    CHARA --> CHARA_FEAT
    LAYER_ABILITY --> CHARA_ELEM
    LAYER_TACTICS --> CHARA_ELEM
```

### B.2 SourceElement.Row 關鍵欄位

從 `SourceElement.cs` 反編譯原始碼：

| 欄位 | 型別 | 說明 |
|---|---|---|
| `id` | `int` | 唯一識別碼 |
| `name` / `name_JP` | `string` | 名稱 |
| `category` | `string` | 分類：`"attribute"`, `"skill"`, `"ability"`, `"feat"` |
| `group` | `string` | 分組（可用作樹分支） |
| `categorySub` | `string` | 子分類（如 `"spell"`） |
| `aliasParent` | `string` | 父元素別名 |
| `aliasRef` | `string` | 參考元素別名 |
| `aliasMtp` | `string` | 倍率參考別名 |
| `parentFactor` | `float` | 父元素影響因子 |
| `req` | `string[]` | 需求條件 |
| `cost` | `int[]` | 購買/升級花費 |
| `max` | `int` | 最大等級 |
| `lvFactor` | `int` | 等級因子 |
| `value` | `int` | 基礎數值 |
| `tag` | `string[]` | 標籤：`"class"`, `"hidden"`, `"innate"`, `"noPet"` 等 |
| `type` | `string` | 元素類型 |
| `abilityType` | `string[]` | 能力類型 |
| `proc` | `string[]` | 觸發效果 |

### B.3 Feat 系統（現有）

從 `Chara.cs` 反編譯原始碼中發現的 Feat 機制：

```csharp
// Chara.cs:9042 附近 — 取得可購買的 Feat 清單
Feat feat = elements.GetOrCreateElement(item.id) as Feat;
int num = (feat.ValueWithoutLink <= 0) ? 1 : (feat.ValueWithoutLink + 1);
if (num <= feat.source.max 
    && !feat.HasTag("class")       // 非職業專屬
    && !feat.HasTag("hidden")      // 非隱藏
    && !feat.HasTag("innate")      // 非天生
    && (!pet || !feat.HasTag("noPet"))  // 寵物可用
    && (showAll || feat.IsPurchaseFeatReqMet(elements)))  // 滿足購買條件
{
    list.Add(Element.Create(feat.id, num) as Feat);
}

// Chara.cs:10398 附近 — Feat 點數消耗
base.feat -= num4;  // 消耗剩餘 feat 點數

// CharaUpgrade.cs — 升級追蹤
if (element is Feat)
    c.SetFeat(item.idEle, 0);  // 記錄花費
c.feat += spent;  // 返還 feat 點數
```

**重要發現**：Elin **已經有 Feat 系統**！
- `Chara.feat` — 角色剩餘的 feat 點數
- `CharaUpgrade` — 追蹤每個元素已花費的點數
- `Feat : Element` — Feat 是 Element 的子類別
- Feat 有標籤系統（class/hidden/innate/noPet）
- Feat 有需求檢查（`IsPurchaseFeatReqMet`）
- Feat 有最大等級（`source.max`）
- Feat 有效果應用（`feat.Apply(value, elements)`）

**但注意**：現有 Feat 系統是**線性列表**，不是樹狀結構。`SourceElement.Row` 有 `group`、`aliasParent`、`aliasRef` 欄位可用來建立樹狀關係，但目前的 UI（`LayerAbility`、`LayerTactics`）都是列表顯示。

### B.4 ElementContainer 存儲模型

從 `ElementContainer.cs`：
```csharp
public Dictionary<int, Element> dict;  // id → Element 映射

// 序列化為緊湊的 int[] 格式（每 5 個 int 一組）：
// [id, vBase, vExp, vPotential, vTempPotential]
```

每個 `Element` 有五個核心值：
- `vBase` — 基礎值
- `vExp` — 經驗值
- `vPotential` — 潛力值
- `vTempPotential` — 暫時潛力
- `vSource` — 來源加成

### B.5 現有 UI 面板

| 類別 | 用途 | 複雜度 |
|---|---|---|
| `LayerAbility : ELayer, IDragParent` | 能力/法術列表（分頁、拖曳排序） | 高 |
| `LayerTactics : ELayer` | 戰術設定 | 中 |
| `LayerTech : ELayer` | 科技樹（據點） | 中 |
| `LayerChara : ELayer` | 角色資訊總覽 | 高 |
| `LayerInfo : ELayer` | 物品/角色詳細資訊 | 中 |
| `LayerInspect : ELayer` | 檢查模式 | 中 |

**`LayerAbility`** 是最複雜的範例（有分頁、動態列表 `UIDynamicList`、排序、拖曳），適合做為天賦樹 UI 的參考模板。

## C. UI 層系統深度分析

### C.1 Layer 體系

```
MonoBehaviour
  └── Layer : MonoBehaviour, IUISkin    (Plugins.UI/Layer.cs:8)
        └── ELayer : Layer              (ELayer.cs:3)
              ├── LayerAbility          (LayerAbility.cs:5)
              ├── LayerTactics          (LayerTactics.cs:1)
              ├── LayerTech             (LayerTech.cs:1)
              ├── LayerChara            (LayerChara.cs)
              ├── LayerInventory        (LayerInventory.cs)
              ├── LayerGlobalMap        (LayerGlobalMap.cs)
              ├── ... (約 60+ 個 Layer 子類別)
              └── Widget : ELayer       (Widget.cs)
                    ├── WidgetHotbar
                    ├── WidgetMinimap
                    ├── WidgetStatsBar
                    └── ...
```

### C.2 ELayer 關鍵 API

從 `ELayer.cs`：
```csharp
// 靜態存取器（遊戲全域狀態）
public static Player player => core.game.player;
public static Chara pc => core.game.player.chara;
public static Map _map => core.game.activeZone.map;
public static Zone _zone => core.game.activeZone;
public static World world => core.game.world;
public static UI ui => core.ui;
public static SourceManager sources => core.sources;

// 添加 UI 層
public void AddLayerToUI(string id) {
    ui.AddLayer(id);
}

// 生命週期
public override void OnBeforeAddLayer() { }
public override void OnAfterAddLayer() { }
public virtual void OnInit() { }
```

### C.3 建立自訂 Layer 的模式

從 `LayerAbility.cs:5` 的範例：
```csharp
public class LayerAbility : ELayer, IDragParent
{
    public static LayerAbility Instance;  // 單例
    
    [Serializable]
    public class Config { ... }           // 設定類別（可序列化）
    
    public UIDynamicList list;            // Unity UI 元件
    
    public override void OnInit()         // 初始化
    {
        // 設定 tabs
        windows[0].AddTab("tabName", content);
        // 設定列表
        list.sortMode = ...;
    }
}
```

## D. 實作方案：動態大地圖生成

### D.1 現有系統的擴充點

目前 Elin 的世界地圖是**預設的靜態地圖**（`map_ntyris`）。`EloMap` 使用 `TilemapGroup` 從預設 tilemap 資源載入。

**要實現動態大地圖，有兩個層級可切入：**

#### 方案 A：擴充 EloMap（世界地圖層）
- 修改 `EloMap.Init()` 以使用 Procedural 生成的 tilemap 而非靜態資源
- 利用現有的 `MapGen.MakeNeighbor()` / `MakeRoad()` 等方法生成世界地形
- 每個 `EloMap.TileInfo` 對應一個 `Zone`，動態建立 `SourceGlobalTile` 和 `ZoneProfile`

#### 方案 B：動態 Zone 生成（區域層）
- 利用現有的 `Zone.Generate()` / `MapGen` 管線
- 建立新的 `Zone_Procedural` 類型，在玩家探索時動態生成
- 使用 `ZoneInstance` 機制管理隨機內容

### D.2 建議的實作路徑

1. **建立新 Zone 類型**：繼承 `Zone`，覆蓋 `OnGenerateMap()` 以使用自訂生成邏輯
2. **建立自訂 MapGenerator**：實作 `BaseMapGen`，或擴充 `MapGen` 加入新地形層
3. **修改 EloMap**：Harmony patch `EloMap.Init()` 或 `EloMap.TileInfo` 的建立流程
4. **資料驅動**：透過 Source Sheet Mod 新增 `SourceZone` 與 `SourceGlobalTile` 定義

## E. 實作方案：PoE 風格天賦樹

### E.1 現有系統的複用

Elin **已經有 Feat 系統**，這大大降低了實作難度：

| PoE 概念 | Elin 對應 | 現有支援 |
|---|---|---|
| 天賦節點 | `SourceElement.Row`（`category = "feat"`） | ✅ |
| 節點效果 | `Feat.Apply(value, elements)` | ✅ |
| 購買花費 | `cost: int[]` | ✅ |
| 需求條件 | `req: string[]` | ✅ |
| 最大等級 | `max: int` | ✅ |
| 節點標籤 | `tag: string[]` | ✅ |
| 分組/分支 | `group: string` | ✅ |
| 父子關係 | `aliasParent`, `parentFactor` | ✅（部分） |
| 節點連接線 | **無** | ❌ 需實作 |
| 樹狀 UI | **無** | ❌ 需實作 |
| 起點/職業起點 | **無** | ❌ 需實作 |
| 珠寶插槽 | **無** | ❌ 需實作 |

### E.2 需要新增的資料結構

```csharp
// 天賦樹定義（新增 Source Sheet 或 JSON config）
public class TalentTreeConfig {
    public string id;
    public string name;
    public int startNodeId;          // 起始節點
    public Dictionary<int, NodeConfig> nodes;  // 節點定義
}

public class NodeConfig {
    public int id;
    public int elementId;            // 對應 SourceElement id
    public Vector2 position;         // 樹中位置
    public List<int> connections;    // 連接到的節點 ID
    public string nodeType;          // "normal", "notable", "keystone", "jewel"
    public string iconPath;          // 圖示路徑
}
```

### E.3 UI 實作架構

需要建立新的 `LayerTalentTree : ELayer`：

```csharp
public class LayerTalentTree : ELayer, IDragParent
{
    // 樹的縮放與平移
    private Vector2 panOffset;
    private float zoom = 1.0f;
    
    // 節點渲染
    private Dictionary<int, GameObject> nodeObjects;
    
    // 連線渲染（使用 LineRenderer 或自訂 mesh）
    private List<LineRenderer> connections;
    
    public override void OnInit()
    {
        // 1. 載入天賦樹配置
        // 2. 生成節點 GameObject
        // 3. 繪製連線
        // 4. 設定拖曳與縮放
    }
    
    private void OnNodeClicked(int nodeId)
    {
        // 檢查需求 → 花費點數 → 套用 Feat
        if (CanPurchase(nodeId)) {
            PurchaseNode(nodeId);
            RefreshUI();
        }
    }
}
```

### E.4 Harmony Patch 點

```csharp
// 在角色建立時初始化天賦樹資料
[HarmonyPatch(typeof(Chara), "OnCreate")]
[HarmonyPostfix]
static void InitTalentTree(Chara __instance) { }

// Hook feat 點數取得（升級時給天賦點）
[HarmonyPatch(typeof(Chara), "TryUpgrade")]
[HarmonyPostfix]  
static void GrantTalentPoint(Chara __instance) { }

// 擴充右鍵選單以開啟天賦樹
[ElinContextMenuEntry]
static void AddTalentTreeMenu() {
    ModUtil.AddContextMenuEntry("SubGroup/TalentTree", "Open Talent Tree");
}
```

### E.5 資料流設計

```
SourceElement.xlsx (新增 feat rows)
  → 定義天賦節點的效果（elementId）
  
TalentTree json config (放入 Package/Data/)
  → 定義節點位置、連接、類型
  
LayerTalentTree.cs
  → 讀取 config → 渲染 UI
  
Chara.elements (ElementContainer)
  → 存儲已購買的 feat → Feat.Apply()
  
CharaUpgrade / Chara.feat
  → 追蹤花費／剩餘點數
```

## F. 關鍵發現補充（來自反編譯原始碼深入探索）

### F.1 PrimitiveCanvas：自訂繪圖系統

`Plugins.UI/PrimitiveUI/PrimitiveCanvas.cs` 提供了在 UI Canvas 上繪製任意圖形的能力：

| 方法 | 用途 |
|---|---|
| `DrawLine(Vector2, Vector2, StrokeStyle)` | 線段（天賦樹節點連線） |
| `DrawCircle(center, radius, color)` | 填充圓（天賦節點） |
| `DrawRegularSolid(center, radius, sides, color, stroke)` | N 邊形 |
| `DrawPath(points[], strokeStyle, closePath)` | 多段線 |
| `DrawRectangle(Rect, color, stroke)` | 矩形 |
| `Clear()` | 清除所有 |

**現有使用範例**：`PUIExampleRPGStats` 在 `WindowChara` 中用作雷達圖——這證明了 `PrimitiveCanvas` 適合用於天賦樹的節點與連線繪製。

### F.2 Feat.Apply() 的工作方式

`Feat.Apply(int value, ElementContainer owner)` 使用一個大型 switch 語句，透過 `owner.ModBase(elementId, amount)` 直接修改其他元素：

```csharp
// Feat.cs 中的實際模式
case 1620: // featSTR
    owner.ModBase(70, value * 2);  // +2 STR per level
    break;
case 1630: // featHardy
    owner.ModBase(65, value * 3);  // +3 HP per level  
    break;
```

這意味著**天賦節點的效果可以直接複用這個模式**——新節點只需要在 `Feat.Apply()` 中加入新的 `case`（或透過 Harmony prefix 攔截）。

### F.3 元素系統的「一切皆 Element」哲學

艾琳沒有獨立的屬性/技能/特質系統。**全部都是 `Element`**。`SourceElement.Row.category` 決定行為：

| category | 說明 | C# 類別 |
|---|---|---|
| `"attribute"` | 主屬性 (STR, DEX...) | `Element` |
| `"skill"` | 技能 (格鬥, 長劍...) | `Skill : Element` |
| `"feat"` | 專長/被動 | `Feat : Element` |
| `"ability"` | 主動能力 | `Ability : Act : Element` |
| `"resist"` | 抗性 | `Resistance : Element` |
| `"mutation"` | 突變 | `Feat` |
| `"ether"` | 以太病 | `Feat` |

### F.4 levelBonus：按等級解鎖的內建機制

`SourceElement.Row.levelBonus` 是一個字串，格式為 `"Lv,UnlockAlias"`，定義了元素在特定等級時自動解鎖其他元素。這是一種**內建的樹狀解鎖機制**，可用於天賦樹的「節點 A 升到 Lv3 後解鎖節點 B」。

## G. 實作優先級建議

### Phase 1：天賦樹 MVP
1. 建立 Source Sheet 新增 30-50 個 Feat 元素
2. 建立 JSON 天賦樹配置（8-10 個節點的簡單樹）
3. 實作 `LayerTalentTree` 基礎 UI（節點 + 連線 + 點擊購買）
4. 整合現有 `Chara.feat` 點數系統
5. 加入右鍵選單入口

### Phase 2：大地圖 MVP
1. 研究 `MapGenRegion` 與 `EloMap` 的 tilemap 生成
2. 實作 procedural `EloMap` tile 生成（用現有 `MapGen` noise 層）
3. 每個 tile 對應動態建立的 `Zone`（使用 `Zone_User` 或自訂類型）
4. 加入探索迷霧

### Phase 3：完整功能
1. 天賦樹：珠寶插槽、職業起點、Keystone 大節點
2. 大地圖：生態區域、道路系統、特殊地點標記
3. 兩系統整合：特定天賦節點影響地圖探索
