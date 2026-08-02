# 快速啟動：建立第一個 Elin Mod

## 前置知識
- 已閱讀 [Level 1：初始探索](../architecture/01_level1_initial_exploration.md) 了解目錄結構
- 已閱讀 [Level 3：Modding 架構](../architecture/03_level3_modding_architecture.md) 了解 Mod 層級

## 目標
建立一個最簡單的 Elin Mod Package，驗證 Mod 系統能正確載入。

## 步驟 1：建立 Mod 目錄

```bash
mkdir -p ~/.local/share/Steam/steamapps/common/Elin/Package/MyFirstMod
```

## 步驟 2：建立 package.xml

在 `Package/MyFirstMod/package.xml`：

```xml
<?xml version="1.0" encoding="utf-8"?>
<Meta>
  <title>My First Mod</title>
  <id>my.first.mod.test</id>
  <author>YourName</author>
  <loadPriority>100</loadPriority>
  <version>0.23.331</version>
  <tags>Test</tags>
  <description>My first Elin mod</description>
  <builtin>false</builtin>
</Meta>
```

> **注意**：`version` 必須設為你的 Elin 遊戲版本號，否則 Mod 不會被載入。

## 步驟 3：驗證 Mod 被載入

1. 啟動 Elin
2. 遊戲內選單 `Esc → Tools → Mod Viewer`
3. 找到你的 Mod，應顯示為 `[Local] My First Mod`
4. 點選 Mod 可查看詳細資訊

## 步驟 4：加入內容（選一種）

### 選項 A：加入自訂肖像

```bash
mkdir -p ~/.local/share/Steam/steamapps/common/Elin/Package/MyFirstMod/Portrait
# 放入任意 PNG 肖像圖，命名為例如 special_n_custom1.png
```

### 選項 B：加入 C# 腳本

```bash
mkdir -p ~/.local/share/Steam/steamapps/common/Elin/Package/MyFirstMod/Script
```

建立 `Script/HelloWorld.cs`：

```csharp
using UnityEngine;

public static class HelloWorld
{
    public static void EScriptLoad()
    {
        Debug.Log("[MyFirstMod] Hello, Elin modding world!");
    }
    
    // EScriptUnload 是可選的
    public static void EScriptUnload()
    {
        Debug.Log("[MyFirstMod] Goodbye!");
    }
}
```

重新啟動遊戲（或執行 `cs.recompile` 主控台指令），檢查 `Player.log` 中是否有 `[MyFirstMod] Hello, Elin modding world!`。

## 步驟 5：Hot Reload（腳本 Mod）

修改 `HelloWorld.cs` 後：
1. 遊戲內會彈出「Script changed」提示
2. 在 Reflex 主控台（Enter 鍵開啟）輸入 `cs.recompile`
3. 腳本會重新編譯並載入，無需重啟遊戲

## 下一步

- 閱讀 [Modding Cheatsheet](https://elin-modding-resources.github.io/Elin.Docs/articles/2_Getting%20Started/modding_cheatsheet.html) 了解常見操作
- 閱讀 [Harmony Patch 教學](https://elin-modding-resources.github.io/Elin.Docs/articles/50_Patching/normal_harmony.html) 學習修改遊戲行為
- 閱讀 [Source Sheet Mod 教學](https://elin-modding-resources.github.io/Elin.Docs/articles/3_Making%20A%20Source%20Sheet%20Mod%20WIP/CommonSourceSheetModTutorial/common_source_mod.html) 學習新增遊戲資料

## 在 Linux/Proton 下的注意事項

由於本機是 Manjaro + Proton 執行：

1. **Player.log 位置**：在 Steam 的 Proton compatdata 目錄下
   ```bash
   # 註（2026-08-02 更正）：AppID 是 2135150，不是本文原本寫的 3065150
   find ~/.local/share/Steam/steamapps/compatdata/2135150 -name "Player.log" 2>/dev/null
   ```

2. **外部主控台 (Named Pipe) 不可用**：`EPipe` 使用 Windows Named Pipe，在 Proton 下無法使用。改用遊戲內 Reflex 主控台。

3. **檔案路徑大小寫**：Linux 檔案系統區分大小寫，確保 `Script/`、`Texture Replace/` 等目錄名稱大小寫正確。

4. **文字編輯器**：用任何 Linux 編輯器（VS Code、vim 等）直接編輯 `Package/` 下的檔案即可。
