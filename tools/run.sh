#!/usr/bin/env bash
# 在**使用者的真實桌面**開遊戲。會在他螢幕上彈出視窗——動手前一定先問他。
# 用法：
#   tools/run.sh                 # 開遊戲（不佈署任何東西）
#   tools/run.sh <mod>           # 先佈署再開
#   tools/run.sh --tail          # 不開遊戲，只即時跟著印 Player.log
#
# 什麼時候用這支：使用者要**自己看畫面／自己玩**，或要用遊戲內主控台
# （Enter 開 Reflex CLI）下 cs.recompile、mod.debug 之類的指令。
#
# AI 自動化驗證一律走 tools/verify.sh（自己開 Xvfb，不碰真實桌面）。
# 遊戲一開就會抓走鍵盤滑鼠焦點，把它塞進自動化流程只會干擾使用者。

source "$(dirname "$0")/lib.sh"
handle_help_flag "$@"

player_log="$(elin_player_log)"

if [ "${1:-}" = "--tail" ]; then
    [ -f "$player_log" ] || die "還沒有 Player.log：$player_log"
    tail -f "$player_log" | grep --line-buffered -vE "SymType:|SymGetSymFromAddr64"
    exit 0
fi

if [ "$#" -ge 1 ]; then
    "$MODKIT_ROOT/tools/deploy.sh" "$1" || die "佈署失敗"
fi

require_game; require_proton
elin_prefix_ready

warn "即將在真實桌面開啟 Elin（Proton: $(basename "$ELIN_PROTON")）"
info "Player.log: $player_log"
info "遊戲內：Enter 開 Reflex 主控台；cs.recompile 熱重載腳本；Alt+M 開發者面板"

# winhttp=n,b 是 Doorstop → BepInEx → ModdingKit 的注入鏈，沒有它 mod 的
# Script/*.cs 完全不會被編譯。2026-08-02 實測：使用者從 Steam 開遊戲、啟動選項沒填
# 這個時，日誌整份找不到 BepInEx、`Plugins:0`、沒有任何 Roslyn 訊息——但 package 照樣
# `Activating(100)`，所以看起來「mod 有裝」，其實 C# 一行都沒跑。
#
# SteamAppId 讓 Steamworks 不要向 Steam 要求重啟——否則使用者的 Steam 會跳確認框，
# 按了之後還會**再開一個**遊戲實例。理由在 tools/lib/game.sh 檔頭。
# 這裡用的是**真實** AppID（2135150），prefix 也是使用者真正那一個
# （compatdata/2135150），所以從這裡開的遊戲看得到自己的存檔。
# 無頭走的是另一組刻意造假的值，別把兩邊混在一起（見 tools/lib/paths.sh）。
#
# 這裡刻意**不**靜音：使用者是要自己玩的。
cd "$ELIN_GAME_DIR"
exec env \
    STEAM_COMPAT_DATA_PATH="$ELIN_PREFIX" \
    STEAM_COMPAT_CLIENT_INSTALL_PATH="$STEAM_ROOT" \
    SteamAppId="$ELIN_APPID" \
    SteamGameId="$ELIN_APPID" \
    SteamClientLaunch=1 \
    WINEDLLOVERRIDES="winhttp=n,b" \
    "$ELIN_PROTON/proton" run "$ELIN_GAME_DIR/Elin.exe"
