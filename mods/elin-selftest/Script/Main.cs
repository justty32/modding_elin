// Elin Modkit Selftest — 進入點。
// Script/ 底下的 .cs 由遊戲用 Roslyn 在執行期編譯（EScriptCompiler.PackageScriptCompiler）。
// 注意：檔案編譯**沒有** implicit using，要用什麼就自己 using 什麼。
using UnityEngine;

public static class Main
{
    // 載入時（遊戲啟動、或遊戲內主控台 cs.recompile）
    public static void EScriptLoad()
    {
        Debug.Log("[elin-selftest] loaded");
    }

    // 卸載時（可選）
    public static void EScriptUnload()
    {
        Debug.Log("[elin-selftest] unloaded");
    }
}
