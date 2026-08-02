# mod-dev — 做／改一個 Elin mod

← [INDEX](../../INDEX.md)｜[AGENTS.md](../../../AGENTS.md)｜派發 [WORKFLOWS](../../WORKFLOWS.md)

本專案的主工作流。**always-on 鐵律在 [AGENTS.md](../../../AGENTS.md)，工具用法在
[tools/README.md](../../../tools/README.md)**，本檔只講「做一個 mod 的流程與判斷」。

## 一條龍

```bash
tools/new.sh    <short> --title "顯示名稱"   # 只有第一次
tools/lint.sh   <short>                     # 2-5 秒，改完就跑
tools/verify.sh <short>                     # 2-5 分，宣稱能動之前必跑
tools/build.sh  <short> --dist              # 要交付才跑
```

`verify.sh` 會自己先 deploy。開發中連續改的話改用一次
`tools/deploy.sh <short> --link`，之後遊戲內主控台 `cs.recompile` 熱重載。

## 第一步：選層級

Elin 有五層 mod 手段，**由簡到深，能用淺的就別用深的**：

| 層級 | 手段 | 適合 | 放哪 |
|---|---|---|---|
| 1 | 素材替換 | 換貼圖／肖像／音樂 | `Texture Replace/`、`Portrait/`、`Sound/` |
| 2 | Source Sheet | 新增角色／物品／種族／區域等**純資料** | `Data/Source/*.xlsx` |
| 3 | C# 腳本 | 新邏輯、註冊事件、右鍵選單 | `Script/*.cs` |
| 4 | Harmony Patch | 改既有行為 | 一樣寫在 `Script/*.cs` 裡 |
| 5 | BepInEx 插件 | 要比 package 更早載入 | `BepInEx/plugins/*.dll`（**不能上 Workshop**）|

判斷順序：**純加資料 → 2；要有行為 → 3；要改原本就有的行為 → 4。**
5 只在 3/4 真的做不到（載入時機太晚）時才用，而且會失去 Workshop 散布能力。

各層的詳細做法在 [docs/analysis/architecture/03_level3_modding_architecture.md](../../../docs/analysis/architecture/03_level3_modding_architecture.md)
——那是**非權威索引**，結論要回 `vendor/` 複驗。

## 第二步：找切入點

想改什麼行為，就去反編譯碼找那個方法，把 `檔案:行號` 記下來：

```bash
grep -rn "MakeEgg" vendor/elin-decompiled/Elin/ | head
```

| 想做的事 | 主要看哪些型別 |
|---|---|
| 物品／角色生成 | `ThingGen`、`CharaGen`、`SourceManager` |
| 屬性／技能／專長 | `ElementContainer`、`Element`、`Feat` |
| 地圖／區域 | `Zone`、`Map`、`MapGen`、`EloMap`、`Region` |
| NPC 行為 | `AIAct`、`Goal`、`GoalList`、`GoalWork` |
| 劇情演出 | `DramaSequence`、`[ElinDramaActionInvoke]` |
| UI | `Layer*`、`PrimitiveCanvas` |

深度分析（大地圖生成、天賦樹、AI、Drama）在
[docs/analysis/architecture/](../../../docs/analysis/architecture/) 的 Level 4 / Level 5。

## 第三步：寫

`Script/*.cs` 的生命週期只有兩個進入點：

```csharp
using UnityEngine;
using HarmonyLib;

public static class Main
{
    public static void EScriptLoad()    // 遊戲啟動、或主控台 cs.recompile
    {
        new Harmony("justty32.elin.<short>").PatchAll();
        Debug.Log("[elin-<short>] loaded");   // ← verify.sh 的證據 ③，別拿掉
    }

    public static void EScriptUnload() { }   // 可選；熱重載時會先跑這個
}
```

**寫的時候記住三件事**（每一件都害過人）：

1. **沒有 implicit using。** 要用什麼就自己 `using`。
2. **`Debug.Log` 的 marker 是 verify 的證據 ③。** 改 mod 名字時記得一起改。
3. **`EScriptUnload` 要真的清乾淨。** 熱重載會重跑 `EScriptLoad`，
   Harmony patch 不 unpatch 就會疊上去。

## 第四步：驗

**不要跳級**。`lint.sh` 全綠只代表編得過，不代表 patch 打在對的方法上。

`verify.sh` 要三個證據同時成立才算過（①package 被掃到 ②Script 編譯成功
③`EScriptLoad` 有跑）。判讀細節見 [tools/README.md](../../../tools/README.md)。

再往上就是**使用者實際遊玩**——畫面、手感、平衡只有人眼判得準，
要他驗的事記進 [WAIT_USER](../../WAIT_USER.md)。

## `Done when:`

一個 mod 任務算做完，至少要滿足：

- [ ] `tools/lint.sh <mod>` 綠
- [ ] `tools/verify.sh <mod>` 三項全綠，**輸出貼出來**
- [ ] 新學到的引擎事實寫進 [docs/knowledge/](../../../docs/knowledge/README.md)，附 `檔案:行號`
- [ ] 踩到的坑寫進 [common/gotchas](../common/gotchas.md)
- [ ] 要使用者親自玩／看的部分記進 [WAIT_USER](../../WAIT_USER.md)
