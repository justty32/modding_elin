#!/usr/bin/env bash
# 前置條件檢查。由 lib.sh 載入，不要直接執行。
#
# 每個 require_* 要嘛靜靜通過，要嘛用 die 說清楚缺什麼、怎麼補。
# 原則：缺東西要在**開始做事之前**就爆掉，不要跑到一半才發現。

require_game() {
    [ -d "$ELIN_GAME_DIR" ] || die "找不到 Elin 安裝：$ELIN_GAME_DIR（用 ELIN_GAME_DIR 指定）"
    [ -f "$ELIN_GAME_DIR/Elin.exe" ] || die "$ELIN_GAME_DIR 裡沒有 Elin.exe，不像是遊戲目錄"
    [ -d "$ELIN_MANAGED_DIR" ] || die "找不到組件目錄：$ELIN_MANAGED_DIR"
}

require_python() {
    command -v python3 >/dev/null || die "需要 python3（用來解析 package.xml）"
}

# Roslyn：用 dotnet SDK 內附的 csc.dll。ModdingKit 在遊戲內也是用 Roslyn 編譯，
# 所以本機這一份與遊戲那一份的判斷幾乎一致（見 tools/README.md「lint 為什麼可信」）。
require_csc() {
    if [ -z "$ELIN_CSC" ]; then
        command -v dotnet >/dev/null || die "需要 dotnet SDK（提供 Roslyn 編譯器）"
        ELIN_CSC="$(ls -d /usr/share/dotnet/sdk/*/Roslyn/bincore/csc.dll 2>/dev/null | sort -V | tail -1)"
        [ -n "$ELIN_CSC" ] || ELIN_CSC="$(ls -d "$(dirname "$(readlink -f "$(command -v dotnet)")")"/sdk/*/Roslyn/bincore/csc.dll 2>/dev/null | sort -V | tail -1)"
    fi
    [ -n "$ELIN_CSC" ] && [ -f "$ELIN_CSC" ] || die "找不到 Roslyn csc.dll（用 ELIN_CSC 指定路徑）"
}

require_proton() {
    # 只挑「Proton <數字>」這種正式版目錄：`Proton Hotfix` / `Proton - Experimental`
    # 排序時會排到數字版後面，sort -V 會選到它們，那不是我們要的。
    if [ -z "$ELIN_PROTON" ]; then
        ELIN_PROTON="$(ls -d "$STEAM_ROOT"/steamapps/common/Proton\ [0-9]*/ 2>/dev/null \
            | grep -v Beta | sort -V | tail -1)"
        [ -n "$ELIN_PROTON" ] || ELIN_PROTON="$(ls -d "$STEAM_ROOT"/steamapps/common/Proton*/ 2>/dev/null | tail -1)"
    fi
    ELIN_PROTON="${ELIN_PROTON%/}"
    [ -n "$ELIN_PROTON" ] && [ -x "$ELIN_PROTON/proton" ] \
        || die "找不到 Proton（在 $STEAM_ROOT/steamapps/common/ 底下）。用 ELIN_PROTON 指定"
}

require_headless() {
    command -v xvfb-run >/dev/null || die "需要 xvfb-run（無頭啟動遊戲用）"
}

require_zip() {
    command -v zip >/dev/null || die "需要 zip（打包 mod 用）"
}
