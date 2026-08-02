#!/usr/bin/env bash
# 所有路徑常數。由 lib.sh 載入，不要直接執行。
#
# 每一個都能用**同名環境變數**覆寫，例如：
#   ELIN_GAME_DIR=/opt/Elin tools/lint.sh elin-selftest
#
# MODKIT_ROOT 由本檔自身位置推導，所以整包 repo 搬到哪都不用改設定。

MODKIT_ROOT="${MODKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"

# ── 遊戲本體 ────────────────────────────────────────────────────────────────
# Steam 安裝目錄。Elin 是 Windows 版，在 Linux 上透過 Proton 執行。
ELIN_GAME_DIR="${ELIN_GAME_DIR:-$HOME/.local/share/Steam/steamapps/common/Elin}"

# Elin 的**真實** Steam AppID。2026-08-02 三個獨立證據確認：
#   1. steamapps/appmanifest_2135150.acf 的 "name" 就是 "Elin"、"installdir" 是 "Elin"
#   2. 使用者從 Steam 啟動時的行程參數是 `SteamLaunch AppId=2135150`
#   3. 反編譯碼的 workshop 路徑是 .../workshop/content/2135150
#      （vendor/elin-decompiled/Elin/ModManager.cs:48）
# 在此之前本檔寫的是 3065150，那是錯的——「Steam 不認得這份 Elin」的舊結論
# 完全來自查錯 appid。使用者真正的 prefix／存檔都在 compatdata/2135150。
ELIN_APPID="${ELIN_APPID:-2135150}"

# ⚠️ 無頭**刻意**用一個不存在的 appid，不要順手「修正」成上面那個。
# 假 appid 讓 Steamworks 連不上 Steam（無頭日誌 `IsOffline:True`，實機是 `False`），
# 於是無頭不同步 workshop、不跟 Steam client 互動——正是 verify 要的安靜狀態，
# 而且這個組合已經實測過。改成真 appid 會讓 Steamworks 真的連上 Steam，
# 可能重新引發那個「Steam 跳確認框」的問題（見 wf/WAIT_USER.md）。
# 要改就得配一次完整的 verify 實測。
ELIN_HEADLESS_APPID="${ELIN_HEADLESS_APPID:-3065150}"
# Mod 的佈署目標：Package/<ModName>/。ModManager.RefreshMods() 掃這裡，
# BaseModPackage.willActivate 預設 true（vendor/elin-decompiled/Elin/Plugins.basecore/BaseModPackage.cs:30），
# 所以放進去就會生效，不必手動 enable。
ELIN_PACKAGE_DIR="${ELIN_PACKAGE_DIR:-$ELIN_GAME_DIR/Package}"
ELIN_MANAGED_DIR="${ELIN_MANAGED_DIR:-$ELIN_GAME_DIR/Elin_Data/Managed}"
ELIN_MODKIT_PKG="${ELIN_MODKIT_PKG:-$ELIN_PACKAGE_DIR/_ModdingKit}"

# ── 本 repo ────────────────────────────────────────────────────────────────
ELIN_MODS_DIR="${ELIN_MODS_DIR:-$MODKIT_ROOT/mods}"
ELIN_BUILD_DIR="${ELIN_BUILD_DIR:-$ELIN_MODS_DIR/build}"
ELIN_DIST_DIR="${ELIN_DIST_DIR:-$ELIN_MODS_DIR/dist}"

# ── Proton / wine prefix ───────────────────────────────────────────────────
# 使用者真正的 prefix——Steam 自己建的，**存檔與設定都在裡面**。
# run.sh 用它，所以從 run.sh 開的遊戲會看到使用者的進度，跟從 Steam 開的是同一份。
ELIN_PREFIX="${ELIN_PREFIX:-$HOME/.local/share/Steam/steamapps/compatdata/$ELIN_APPID}"
# 無頭驗證用**另一個** prefix。兩個理由：
#   1. 靜音只能靠改 prefix 的登錄檔（`HKCU\Software\Wine\Drivers` 的 `Audio`），
#      共用 prefix 的話會把使用者自己玩時的聲音也關掉。
#   2. 順便隔離存檔與 config——verify 是拋棄式的，不該碰使用者的遊戲進度。
ELIN_HEADLESS_PREFIX="${ELIN_HEADLESS_PREFIX:-$HOME/.local/share/elin-modkit/prefix-headless}"
STEAM_ROOT="${STEAM_ROOT:-$HOME/.local/share/Steam}"
# 沒指定就挑 steamapps/common 底下版本號最大的 Proton
ELIN_PROTON="${ELIN_PROTON:-}"
# 遊戲寫日誌的地方（Unity 的 LocalLow），路徑在 prefix 內
elin_player_log() { printf '%s\n' "$ELIN_PREFIX/pfx/drive_c/users/steamuser/AppData/LocalLow/Lafrontier/Elin/Player.log"; }

# ── 工具 ───────────────────────────────────────────────────────────────────
# dotnet SDK 內附的 Roslyn 編譯器（lint.sh 用它對照遊戲組件做編譯檢查）
ELIN_CSC="${ELIN_CSC:-}"

# verify.sh 的 session 暫存
ELIN_VERIFY_STATE="${ELIN_VERIFY_STATE:-/tmp/elin-modkit-verify}"
