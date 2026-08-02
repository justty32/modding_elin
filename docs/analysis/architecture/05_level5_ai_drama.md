# Level 5：NPC AI、行為控制與腳本演出系統

> 模板 A：L5 網路通訊/存檔格式/資源定義，依使用者目標調整為 **AI 行為系統**與**Drama 腳本演出**。

## A. NPC AI 系統架構

### A.1 AI 類別階層

```mermaid
graph TD
    ACT[Act 基礎行動]
    AIACT[AIAct : Act]
    
    ACT --> AIACT
    
    subgraph "目標層 (Goals)"
        GOAL[Goal : AIAct]
        GOAL_TASK[GoalTask : Goal]
        GOAL_WORK[GoalWork : Goal]
        NOGOAL[NoGoal : Goal]
        GOAL_COMBAT[GoalCombat]
        GOAL_IDLE[GoalIdle]
        GOAL_SLEEP[GoalSleep]
        GOAL_SEARCH[GoalSearch]
        GOAL_SPOT[GoalSpot]
        GOAL_SIEGE[GoalSiege]
        GOAL_WAIT[GoalWait]
        GOAL_AUTOCOMBAT[GoalAutoCombat]
        GOAL_GRAZE[GoalGraze]
        GOAL_HOBBY[GoalHobby]
        GOAL_NEEDS[GoalNeeds]
        GOAL_ENEMY[GoalVisitorEnemy]
        GOAL_GUEST[GoalVisitorGuest]
        GOAL_MANUAL[GoalManualMove]
        GLOBAL_EXPLORE[GlobalGoalExplore]
        GLOBAL_VISIT[GlobalGoalVisitAndStay]
        GLOBAL_TOWN[GlobalGoalVisitTown]
        GLOBAL_ADV[GlobalGoalAdv]
    end
    
    subgraph "工作層 (Work)"
        AIWORK[AIAct : AIAct]
        TASKPOINT[TaskPoint : Task, IInspect]
    end
    
    subgraph "具體行動層 (Actions)"
        AI_SLEEP[AI_Sleep]
        AI_EAT[AI_Eat]
        AI_GOTO[AI_Goto]
        AI_FISH[AI_Fish]
        AI_FARM[AI_Farm]
        AI_CRAFT[AI_Craft]
        AI_COOK[AI_Cook]
        AI_CLEAN[AI_Clean]
        AI_IDLE[AI_Idle]
        AI_HAUL[AI_Haul]
        AI_EQUIP[AI_Equip]
        AI_READ[AI_Read]
        AI_PRAY[AI_Pray]
        AI_SHOP[AI_Shopping]
        AI_STEAL[AI_Steal]
        AI_SLAUGHTER[AI_Slaughter]
        AI_TORTURE[AI_Torture]
        AI_DANCE[AI_Dance]
        AI_DRINK[AI_Drink]
        AI_FUCK[AI_Fuck]
        AI_MASSAGE[AI_Massage]
        AI_ATTACK[AI_AttackHome]
    end
    
    GOAL --> AIACT
    GOAL_TASK --> GOAL
    GOAL_WORK --> GOAL
    NOGOAL --> GOAL
    AIWORK --> AIACT
    TASKPOINT --> TASK
```

### A.2 核心 AI 類別

#### Act → AIAct → Goal 鏈

**`Act`**（基礎行動類別）：
- 行動的原子單位
- 擁有 `source`（`SourceElement.Row`）

**`AIAct : Act`**（`AIAct.cs:5`）：
- 所有 AI 行為的基礎類別
- **狀態機**：`Status { Running, Fail, Success }`
- **父子鏈**：`child: AIAct`、`parent: AIAct` — 支援巢狀 AI
- **協程驅動**：`IEnumerator<Status> Enumerator` — 使用 C# 迭代器作為行為樹
- **重試機制**：`restartCount`、`MaxRestart`（預設 5）
- **失敗處理**：`onChildFail: Func<Status>`、`isFail: Func<bool>`
- **屬性覆蓋點**：
  - `IsNoGoal` — 是否不算目標
  - `IsAutoTurn` — 是否自動跳過回合
  - `IsIdle` — 是否為閒置
  - `CancelOnAggro` — 受到攻擊時是否取消

**`Goal : AIAct`**（`Goal.cs:3`）：
- 最高層級的 AI 目標
- 由 `GoalList` 管理優先級與切換
- 子類別分為兩大類：
  - **具體目標**：`GoalCombat`、`GoalSleep`、`GoalIdle`、`GoalSearch`、`GoalSpot`
  - **通用容器**：`GoalTask`（任務導向）、`GoalWork`（工作導向）、`NoGoal`（無目標）

### A.3 NPC 日常工作循環

從 `GoalWork`、`GoalNeeds`、`GoalTask` 等類別的存檔位置推測：

```
每個 NPC 每回合：
1. GoalList 評估所有可用目標的優先級
2. 選出最高優先級 Goal
3. Goal.Execute() → 生成子 AIAct
4. AIAct 的 Enumerator 逐步執行
5. 子 AIAct 完成 → 回到父 Goal
6. 回合結束 → GoalEndTurn
```

**需求驅動系統**（`GoalNeeds`）：
- NPC 有基本需求（飢餓、疲勞、膀胱等）
- 需求值低於閾值時觸發對應 Goal
- 例如：`GoalSleep` 在疲勞時優先

**工作驅動系統**（`GoalWork` → `TaskPoint`）：
- `TaskPoint` 是地圖上標記的工作點
- `TaskManager` 管理所有待完成工作
- AI 會尋找最近的可用 `TaskPoint` 並前往執行
- 工作類型：`TaskMine`、`TaskDig`、`TaskBuild`、`TaskFarm`、`TaskClean`、`TaskChopWood` 等

### A.4 AI 控制架構

```csharp
// AI 的協程範例（從 AIAct 的結構推測）
public class AI_Sleep : AI_TargetThing
{
    public override IEnumerator<Status> Run()
    {
        // 1. 尋找床
        if (!FindTarget()) yield return Status.Fail;
        
        // 2. 移動到床（使用子 AI_Goto）
        yield return StartChild(new AI_Goto(target));
        
        // 3. 執行睡眠
        owner.Sleep();
        yield return Status.Success;
    }
}
```

### A.5 AI 擴充點

| 擴充點 | 方法 | 說明 |
|---|---|---|
| 新增 AI 行動 | 繼承 `AIAct` 或 `AIWork` | 實作 `Run()` 協程 |
| 新增 Goal | 繼承 `Goal` 或 `GoalTask` | 加入 `GoalList` 的優先級評估 |
| 修改優先級 | Harmony patch `GoalList` | 改變 NPC 行為優先級 |
| 新增工作類型 | 繼承 `TaskPoint` | 定義新工作點與 AI 執行邏輯 |
| 全域行為 | 繼承 `GlobalGoal` | 影響 NPC 的跨區域行為（探索、旅行） |

## B. Drama 腳本演出系統

### B.1 架構總覽

```mermaid
graph TD
    subgraph "Drama 定義層"
        DSHEET[Drama Sheet<br/>Excel Source Data]
        DCUSTOM[DramaCustomSequence<br/>動態生成的對話]
    end
    
    subgraph "Drama 執行層"
        DMGR[DramaManager]
        DSEQ[DramaSequence]
        DEVENT[DramaEvent]
        DACTOR[DramaActor]
        DCHOICE[DramaChoice]
        DSETUP[DramaSetup]
    end
    
    subgraph "Drama Event 類型"
        DTALK[DramaEventTalk<br/>對話/敘述]
        DGOTO[DramaEventGoto<br/>跳轉步驟]
        DMETHOD[DramaEventMethod<br/>呼叫 C# 方法]
        DWAIT[DramaEventWait<br/>等待]
        DEXIT[DramaEventExit<br/>退出]
        DENDROLL[DramaEventEndRoll<br/>結尾捲軸]
    end
    
    subgraph "UI 層"
        LD[DramaLayer]
        DD[DialogDrama]
    end
    
    subgraph "擴充層"
        CDE[CustomDramaExpansion<br/>自訂 Drama 擴充]
        CDEH[CustomDramaExpansionHelper]
    end
    
    DSHEET --> DSEQ
    DCUSTOM --> DSEQ
    DSEQ --> DMGR
    DMGR --> DEVENT
    DMGR --> DACTOR
    DMGR --> DCHOICE
    DMGR --> DSETUP
    DMGR --> LD
    DMGR --> DD
    CDE --> DMGR
    CDEH --> CDE
```

### B.2 核心類別

#### DramaManager (`DramaManager.cs`)
- **Drama 的中央控制器**
- 管理演出中的所有資源：
  - `DramaSequence sequence` — 當前序列
  - `DramaOutcome outcome` — 演出結果
  - `DialogDrama dialog` — 對話框
  - `DramaSetup setup` — 設定
  - `List<DramaActor> actors` — 演出角色
  - `List<DramaChoice> _choices` — 玩家選項
  - `List<DramaEvent> customEvents` — 自訂事件
  - `Dictionary<string, string> dictLocalize` — 在地化字典
- **角色參考**：`TG`（目標角色）、`Person tg`

#### DramaSequence (`DramaSequence.cs`)
- **一個完整的劇情序列**
- `string id` — 序列識別碼
- `Dictionary<string, int> steps` — 步驟標籤與索引對應（類似 goto label）
- `Dictionary<string, DramaActor> actors` — 演員表
- `List<DramaEvent> events` — 事件列表
- 流程控制：`isLoop`（循環）、`canCancel`（可取消）、`skipJump`（跳躍目標）
- **關鍵方法**：
  - `GetActor(id)` — 解析角色（從 `persons`、`globalCharas`、`source.charas`、肖像）
  - `GetEvent<T>(idStep)` — 依步驟標籤取得特定事件

#### DramaEvent 體系
| 類別 | 用途 |
|---|---|
| `DramaEventTalk` | 對話/敘述文字 |
| `DramaEventGoto` | 跳轉到指定步驟 |
| `DramaEventMethod` | 呼叫 C# 方法（最強大的事件類型） |
| `DramaEventWait` | 等待（時間或條件） |
| `DramaEventExit` | 退出 Drama |
| `DramaEventEndRoll` | 工作人員名單捲動 |

#### DramaCustomSequence (`DramaCustomSequence.cs`)
- **動態生成對話序列**
- 用於 NPC 互動（非預設腳本的對話）
- `Build(Chara c)` — 根據角色動態建立對話內容
- 考慮因素：角色關係、年齡、公會、謠言、個性
- 支援變數：`bird`（小孩/成人用語差異）、`rumor`（謠言系統）、`isInGuild`

### B.3 Drama 擴充 API

從 Modding Docs 和原始碼中發現的擴充點：

```csharp
// 自訂 Drama 動作（在劇情腳本中可呼叫）
[ElinDramaActionInvoke]
public static bool MyDramaAction(DramaManager manager, string[] args)
{
    // args 來自 Drama Sheet 的欄位
    return true;
}

// 自訂 Drama 解析器（擴充 Drama 腳本語法）
[ElinDramaActionParser]
public static string MyDramaParser(string text, DramaManager manager)
{
    // 解析自訂語法
    return processedText;
}
```

**CustomDramaExpansion** 與 **CustomDramaExpansionHelper** 類別負責載入和註冊這些自訂擴充。

### B.4 Drama Sheet 格式（Excel 驅動）

Drama 內容在 `SourceChara.xlsx` 或類似的 Google Sheet 中定義：
- 每個劇情腳本是一個 sheet
- 每列是一個 `DramaEvent`
- 欄位包含：步驟標籤、事件類型、參數（文字、角色、跳轉目標等）
- 支援 `DramaEventMethod` 呼叫遊戲內 C# 方法

### B.5 LayerDrama — 演出 UI

`LayerDrama` 是 Drama 的 UI 層：
- 對話框顯示（`DialogDrama`）
- 角色肖像動畫（DOTween）
- 背景與過場效果
- 選項按鈕

## C. NPC AI + Drama 的整合：製作自訂 NPC 行為

### C.1 現有系統的組合能力

Elin 的 AI 和 Drama 系統可以組合成複雜的 NPC 行為：

1. **GlobalGoal** → 控制 NPC 的跨區域行為（旅行到特定城鎮）
2. **Goal** → 控制 NPC 的當前行為優先級
3. **AIAct** → 定義 NPC 的具體行動
4. **DramaCustomSequence** → 在 NPC 互動時觸發動態對話
5. **Drama Sheet** → 為重要 NPC 設計完整劇情線

### C.2 常見 Mod 場景與實作

#### 場景 1：讓 NPC 有日常作息
```csharp
// 擴充 GoalWork，讓 NPC 在特定時間做特定事
[HarmonyPatch(typeof(GoalList), "GetGoal")]
[HarmonyPostfix]
static void CustomSchedule(Chara chara, ref Goal __result)
{
    int hour = EClass.world.date.hour;
    if (chara.id == "my_custom_npc") {
        if (hour >= 22 || hour < 6) {
            __result = new GoalSleep();  // 晚上睡覺
        } else if (hour < 12) {
            __result = new GoalWork();   // 早上工作
        }
    }
}
```

#### 場景 2：NPC 互動觸發自訂對話
```csharp
// Harmony patch DramaCustomSequence.Build
[HarmonyPatch(typeof(DramaCustomSequence), "Build")]
[HarmonyPrefix]
static bool CustomDialogue(DramaCustomSequence __instance, Chara c)
{
    if (c.id == "my_special_npc") {
        // 載入自訂 Drama Sheet
        __instance.idCustom = "my_custom_drama";
        __instance.events = LoadMyDramaEvents(c);
        return false;  // 跳過原始邏輯
    }
    return true;
}
```

#### 場景 3：新增 AI 行動
```csharp
// 新 AI：NPC 會去餵養動物
public class AI_FeedAnimals : AIAct
{
    public override IEnumerator<Status> Run()
    {
        var pen = owner.FindThing(t => t.trait is TraitCageBreeding);
        if (pen == null) yield return Status.Fail;
        
        yield return StartChild(new AI_Goto(pen));
        owner.Pick(owner.GetFood());
        owner.Use(owner.held, pen);
        
        yield return Status.Success;
    }
}
```

## D. 實作方案總覽（五個系統的整合）

### D.1 五個系統的關係

```
遊戲過程中動態生成大地圖
  → Zone_Procedural 類型 + MapGen 擴充
  → EloMap 動態 tile 生成

NPC AI 自主行為
  → GoalList 優先級修改
  → 自訂 AIAct / Goal / GlobalGoal

PoE 天賦樹系統與 UI
  → LayerTalentTree : ELayer
  → 擴充 SourceElement (category=feat)
  → 節點連接資料模型

腳本演出 (Drama)
  → Drama Sheet 或 DramaCustomSequence
  → [ElinDramaActionInvoke] 自訂動作
  → LayerDrama UI
```

### D.2 建議開發順序

| Phase | 項目 | 依賴 | 難度 |
|---|---|---|---|
| **1** | 天賦樹 MVP（20 個節點 + 基礎 UI） | Feat 系統（現有） | ⭐⭐⭐ |
| **2** | NPC 日常作息（自訂 Goal/Schedule） | AIAct 協程 | ⭐⭐ |
| **3** | NPC 互動對話（DramaCustomSequence） | Drama 系統（現有） | ⭐⭐⭐ |
| **4** | 動態大地圖（Zone_Procedural + MapGen） | MapGen/NoiseSystem | ⭐⭐⭐⭐ |
| **5** | 天賦樹完整版（珠寶/Keystone） | Phase 1 | ⭐⭐⭐⭐ |
| **6** | 全域 NPC 行為（GlobalGoal 旅行） | Phase 2 + Phase 4 | ⭐⭐⭐ |

### D.3 關鍵 Harmony Patch 點彙總

| Patch 目標 | 用途 | 檔案 |
|---|---|---|
| `Zone.Generate()` | 攔截區域生成 | `Zone.cs:2471` |
| `MapGen.OnGenerateTerrain()` | 自訂地形生成 | `MapGen.cs:53` |
| `EloMap.Init()` | 動態世界地圖 tile | `EloMap.cs:160` |
| `Chara.TryUpgrade()` | 升級時給天賦點 | `Chara.cs:9064` |
| `Chara.elements.GetOrCreateElement()` | 追蹤 feat 購買 | `Chara.cs` |
| `GoalList` 相關 | 修改 NPC 行為優先級 | `GoalList.cs` |
| `DramaCustomSequence.Build()` | 自訂 NPC 對話 | `DramaCustomSequence.cs:20` |
| `DramaManager` | 注入自訂 DramaEvent | `DramaManager.cs` |
