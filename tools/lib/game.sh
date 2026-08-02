#!/usr/bin/env bash
# 用 Proton 無頭啟動 Elin、等日誌、收尾。由 lib.sh 載入，不要直接執行。
#
#   elin_prefix_ready            確保 wine prefix 存在（Proton 自己會建/升級）
#   launch_elin_headless <log>   無頭開遊戲，PID 放進 ELIN_GAME_PID
#   wait_for_log <檔> <式> <秒>  等日誌出現某個字串
#   stop_elin                    殺掉整個 process group
#   elin_log_signal <檔>         濾掉 crash handler 的符號表雜訊
#
# ── 為什麼是 Proton 而不是純 wine ──────────────────────────────────────────
# Elin 是 Windows Unity build。Proton 帶齊了 DXVK / vkd3d / mono 的相容層設定。
# 而且 Proton 可以在**沒有 Steam 執行**的情況下直接用，只要給兩個環境變數：
# STEAM_COMPAT_DATA_PATH（prefix 放哪）與 STEAM_COMPAT_CLIENT_INSTALL_PATH。
#
# ── 為什麼是 -batchmode -nographics（無頭的關鍵）──────────────────────────
# 2026-08-02 實測，Xvfb 上**任何走圖形裝置的路徑都不通**：
#   * 預設 D3D11/DXVK：device 建得起來（log 裡看得到 NVIDIA），但 present 需要
#     DRI3，Xvfb 沒有 → `<RI> Input initialized.` 之後在 dxgi 裡 Crash。
#     加 `dxgi.deferSurfaceCreation = True` 也一樣。
#   * `-force-glcore`（wined3d → OpenGL）：`InitializeEngineGraphics failed`
#     ——遊戲只有 D3D11 shader，OpenGL 路徑是死路。
# Unity 自己的 `-batchmode -nographics` 則完全**不建 GfxDevice**，一路跑到
# `Scene.Init:Title`。ModManager 掃 package、ModdingKit 用 Roslyn 編 Script、
# `EScriptLoad()` 全都在這之前完成——正好是 verify 要看的東西。
#
# 仍然套一層 xvfb-run：便宜的保險，確保就算某個路徑真的想開視窗，
# 也絕不會彈到使用者的桌面上。
#
# ── 為什麼要讓音效後端連不上（無頭必須靜音）──────────────────────────────
# `-nographics` **不關聲音**。2026-08-02 無頭跑 verify 時 Elin 的 BGM 直接從 Proton
# 送進使用者的喇叭，他正在做別的事，被叫停了兩次。
#
# ⚠️ 2026-08-02 查了半天才知道**聲音的真正來源不是這個實例**：見下面
# 「SteamAppId」那段。當時每次啟動 Steam 都會另外再開一個**完整的**遊戲實例，
# 那個才是有畫面有音樂的。以下三層靜音都保留（成本是零），但要知道
# 哪一層真的有效**尚未單獨驗證過**：
#   1. `WINEDLLOVERRIDES=winepulse.drv,...=d` —— 幾乎確定無效：wine 的音效驅動
#      不是靠 DLL override 選的。已移除。
#   2. `PULSE_SERVER` / `ALSA_CONFIG_PATH` / `SDL_AUDIODRIVER`（下面那三行）
#   3. prefix 登錄檔 `HKCU\Software\Wine\Drivers` 的 `Audio=""`
#      （`elin_mute_headless_prefix`）——這是 wine 選音效驅動的正解。
#      因為是 prefix 層級的設定，無頭才要用**獨立的 prefix**（`ELIN_HEADLESS_PREFIX`），
#      不然會把使用者自己玩時的聲音一起關掉。
#
# **驗證方式不是「用聽的」**：跑的時候 `pactl list sink-inputs` 不該出現 Elin.exe。
#
# ── 為什麼要設 SteamAppId（不設會打擾使用者，而且會多開一個有聲音的實例）──
# Elin 有 Steamworks 整合。直接執行 `Elin.exe` 時，`SteamAPI_RestartAppIfNecessary`
# 發現自己不是被 Steam 叫起來的，就會請 Steam 重新啟動它：
#   * 使用者的 Steam **跳出確認框，要他手動按確定**——自動化根本不是自動的
#   * 他按確定後，**Steam 會再開一個完整實例**：有視窗、有音樂、不帶我們的
#     `-batchmode -nographics`、也不用我們的靜音 prefix
# 2026-08-02 就是這樣：我的無頭實例安靜地在跑，使用者聽到的是 Steam 開的那一個，
# 我還一直以為是自己沒靜音。
#
# `SteamAppId` / `SteamGameId` 正是 Steam 啟動遊戲時會設的環境變數，自己設上去，
# Steamworks 就當作已經是 Steam 啟的，不再要求重啟。
# 使用者選擇**只用環境變數**、不在遊戲目錄放 `steam_appid.txt`
# （那會寫進遊戲安裝，且遊戲更新可能清掉）。
#
# ⚠️ 2026-08-02 更正：Elin 的真實 AppID 是 **2135150**，本檔無頭路徑用的
# `ELIN_HEADLESS_APPID`（3065150）是個**不存在的 appid，而且是刻意的**。
# 假 appid 讓 Steamworks 連不上 Steam —— 無頭日誌 `IsOffline:True`、實機 `IsOffline:False`。
# 對 verify 來說離線正是想要的：不同步 workshop、不跟 Steam client 互動。
# 這個組合已實測（三項證據全綠、無音訊、無第二實例），**不要順手改成真 appid**，
# 那會讓 Steamworks 真的連上 Steam。真 appid 只給 run.sh 用（見 lib/paths.sh）。
#
# ── 為什麼需要 winhttp=n,b（沒有它 mod 根本不會跑）────────────────────────
# Elin 靠 UnityDoorstop 注入 BepInEx：遊戲目錄的 `winhttp.dll` 是 Doorstop 的
# proxy DLL（`doorstop_config.ini` 指向 `BepInEx/core/BepInEx.Preloader.Unity.dll`）。
# wine 預設優先載入**內建**的 winhttp，Doorstop 就被跳過，於是：
#   BepInEx 不啟動 → ModdingKit（`[BepInPlugin("elin.plugins.scripting")]`，
#   vendor/game/Package/_ModdingKit/Source/ModdingKit/Modding/EModdingKit.cs:15）不存在
#   → EScriptLoader.LoadAllPackageScripts() 不會被呼叫 → **Script/*.cs 完全不編譯**。
# 症狀很安靜：ModManager 照樣把 package 掃到、照樣印 `Activating(100) : <你的 mod>`，
# 但 `Plugins:0`、沒有任何 Roslyn 訊息、也不會產出 `<assembly>.dll`。
# `n,b` = native 優先、builtin 後備，也就是 Steam 玩家在啟動選項填的那一行。
# 2026-08-02 就是漏了它，verify 的 ① 過但 ②③ 失敗。

elin_prefix_ready() {
    mkdir -p "${1:-$ELIN_PREFIX}"
}

# 把無頭 prefix 的音效驅動關掉，並確認它真的關成了。
# 冪等：prefix 已經是靜音的就直接返回。
#
# wine 的音效驅動來自 prefix 登錄檔 `HKCU\Software\Wine\Drivers` 的 `Audio` 值，
# 空字串＝不載入任何音效驅動。這**不是**環境變數能蓋掉的東西
# （2026-08-02 用 PULSE_SERVER / ALSA_CONFIG_PATH / SDL_AUDIODRIVER 試過，
#  pactl 照樣抓到 Elin.exe 開了 sink-input）。
#
# 因為要改的是 prefix 本身，所以無頭用**獨立的 prefix**——不能把使用者
# 自己玩時的聲音一起關掉。
elin_mute_headless_prefix() {
    require_proton
    local pfx="$ELIN_HEADLESS_PREFIX"
    local userreg="$pfx/pfx/user.reg"

    if [ -f "$userreg" ] && grep -q '^"Audio"=""' "$userreg"; then
        return 0
    fi

    mkdir -p "$pfx"
    if [ ! -f "$userreg" ]; then
        # prefix 還沒建。先用一個什麼都不做的指令讓 Proton 把它建起來——
        # 絕不能讓「第一次建 prefix」順便就是「第一次開遊戲」，那樣會在靜音生效前出聲。
        info "第一次使用無頭 prefix，建立中（約 1 分鐘）…"
        env STEAM_COMPAT_DATA_PATH="$pfx" \
            STEAM_COMPAT_CLIENT_INSTALL_PATH="$STEAM_ROOT" \
            timeout 180 "$ELIN_PROTON/proton" run cmd /c exit >/dev/null 2>&1 || true
    fi
    [ -f "$userreg" ] || die "Proton 沒有建出 prefix：$pfx"

    # 直接寫 user.reg（純文字格式）。比起跑一次 reg.exe，省掉一輪 Proton 啟動。
    if grep -q '^\[Software\\\\Wine\\\\Drivers\]' "$userreg"; then
        python3 - "$userreg" <<'PY'
import sys, re
p = sys.argv[1]
t = open(p, encoding='utf-8', errors='surrogateescape').read()
sec = re.search(r'^\[Software\\\\Wine\\\\Drivers\][^\n]*\n((?:(?!\[).*\n)*)', t, re.M)
body = sec.group(1)
new = re.sub(r'^"Audio"=.*\n', '', body, flags=re.M) + '"Audio"=""\n'
t = t[:sec.start(1)] + new + t[sec.end(1):]
open(p, 'w', encoding='utf-8', errors='surrogateescape').write(t)
PY
    else
        printf '\n[Software\\\\Wine\\\\Drivers] %s\n"Audio"=""\n' "$(date +%s)" >> "$userreg"
    fi

    grep -q '^"Audio"=""' "$userreg" || die "寫不進靜音設定：$userreg"
    ok "無頭 prefix 已靜音（$userreg 的 Wine\\Drivers\\Audio=\"\"）"
}

# launch_elin_headless <日誌檔> [額外的遊戲參數...]
# 用 -logFile 把 Unity 日誌直接導到我們指定的路徑，不必去 prefix 裡撈 Player.log。
# Proton 把 Linux 的 / 掛在 Z:，所以 Z:<unix 絕對路徑> 直接可用。
launch_elin_headless() {
    local logfile="$1"; shift
    require_game; require_proton; require_headless
    elin_prefix_ready "$ELIN_HEADLESS_PREFIX"
    elin_mute_headless_prefix          # ← 一定要在開遊戲之前
    : > "$logfile"

    info "Proton: $(basename "$ELIN_PROTON")｜prefix: $ELIN_HEADLESS_PREFIX"

    (
        cd "$ELIN_GAME_DIR" || exit 1
        exec setsid env \
            STEAM_COMPAT_DATA_PATH="$ELIN_HEADLESS_PREFIX" \
            STEAM_COMPAT_CLIENT_INSTALL_PATH="$STEAM_ROOT" \
            SteamAppId="$ELIN_HEADLESS_APPID" \
            SteamGameId="$ELIN_HEADLESS_APPID" \
            SteamClientLaunch=1 \
            WINEDLLOVERRIDES="winhttp=n,b" \
            PULSE_SERVER="/nonexistent-elin-modkit-mute" \
            ALSA_CONFIG_PATH=/dev/null \
            SDL_AUDIODRIVER=dummy \
            xvfb-run -a -s "-screen 0 1280x720x24" \
            "$ELIN_PROTON/proton" run "$ELIN_GAME_DIR/Elin.exe" \
            -batchmode -nographics -logFile "Z:$logfile" \
            "$@" >"$logfile.proton" 2>&1
    ) &
    ELIN_GAME_PID=$!
}

# wait_for_log <檔案> <正規式> <逾時秒數>：等到回 0，逾時回 1
wait_for_log() {
    local file="$1" pattern="$2" timeout="${3:-180}" waited=0
    while [ "$waited" -lt "$timeout" ]; do
        if [ -f "$file" ] && grep -qE "$pattern" "$file" 2>/dev/null; then
            return 0
        fi
        # 遊戲自己先死了就別再等
        if [ -n "${ELIN_GAME_PID:-}" ] && ! kill -0 "$ELIN_GAME_PID" 2>/dev/null; then
            sleep 2
            grep -qE "$pattern" "$file" 2>/dev/null && return 0
            return 1
        fi
        sleep 2
        waited=$((waited + 2))
    done
    return 1
}

stop_elin() {
    [ -n "${ELIN_GAME_PID:-}" ] || return 0
    # setsid 讓遊戲自成 process group；殺 group 才不會留下 wineserver / Xvfb 孤兒
    kill -TERM -"$ELIN_GAME_PID" 2>/dev/null || kill -TERM "$ELIN_GAME_PID" 2>/dev/null || true
    sleep 2
    kill -KILL -"$ELIN_GAME_PID" 2>/dev/null || true
    pkill -f "$ELIN_GAME_DIR/Elin.exe" 2>/dev/null || true
    ELIN_GAME_PID=""
}

# Unity 的 crash handler 會吐幾百行符號表，讀之前先濾掉
elin_log_signal() {
    grep -avE "SymType:|SymGetSymFromAddr64|^0x00006FFF|^0x0000000|^C:\\\\windows|^Z:\\\\home" "$1"
}
