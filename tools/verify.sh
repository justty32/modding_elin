#!/usr/bin/env bash
# 無頭啟動 Elin，確認 mod **真的被遊戲載入、Script 真的編譯成功、EScriptLoad 真的跑了**。
# 用法：
#   tools/verify.sh <mod>                 # 佈署 + 無頭啟動 + 判讀
#   tools/verify.sh <mod> --no-deploy     # 已經佈署過，只跑啟動與判讀
#   tools/verify.sh <mod> --timeout 300   # 等遊戲跑到 mod 載入階段的秒數（預設 240）
#   tools/verify.sh --log                 # 只把上一次的日誌濾乾淨印出來
#
# 無頭怎麼做到的：`-batchmode -nographics`，Unity 完全不建圖形裝置。
# 理由與其他試過但走不通的路（DXVK / -force-glcore）見 tools/lib/game.sh 檔頭。
#
# ── 判讀依據（三個獨立證據，缺一不可）─────────────────────────────────────
#   ① package 被掃到  — 日誌的 `Loading local Package...` 段落列出這個 mod
#   ② Script 編譯成功 — 遊戲把 <assembly>.log 寫回 Package/<mod>/
#                       （EScriptCompiler.PackageScriptCompiler.Compile()，
#                         vendor/game/Package/_ModdingKit/Source/ModdingKit/Scripting/EScriptCompiler.cs:103-185）
#                       ⚠️ 看 .log 不看 .dll —— .dll 在 Emit 之前就被建好，編譯失敗也會留一個。
#   ③ EScriptLoad 有跑 — mod 自己印的 marker 出現在日誌
#                       （EScriptLoad 丟例外只會變成一行 LogError，不會讓遊戲爆掉）
#
# 只有 ① 沒有 ②③ ＝ 遊戲看到這包但腳本沒跑起來，那是**失敗**，不是成功。
# 完整機制與症狀對照：docs/knowledge/script-compilation.md

source "$(dirname "$0")/lib.sh"
handle_help_flag "$@"

mkdir -p "$ELIN_VERIFY_STATE"
gamelog="$ELIN_VERIFY_STATE/game.log"

if [ "${1:-}" = "--log" ]; then
    [ -f "$gamelog" ] || die "還沒跑過 verify（找不到 $gamelog）"
    elin_log_signal "$gamelog"
    exit 0
fi

[ "$#" -ge 1 ] || die "用法: tools/verify.sh <mod> [--no-deploy] [--timeout <秒>] | --log"

dir="$(resolve_mod_dir "$1")"; shift
do_deploy=1; timeout_s=240
while [ "$#" -gt 0 ]; do
    case "$1" in
        --no-deploy) do_deploy=0 ;;
        --timeout) timeout_s="$2"; shift ;;
        *) die "未知參數: $1" ;;
    esac
    shift
done

name="$(basename "$dir")"
id="$(mod_field "$dir" id)"
asm="$(mod_assembly_name "${id:-$name}")"
has_script="$(mod_script_files "$dir")"

require_game
if [ "$do_deploy" -eq 1 ]; then
    "$MODKIT_ROOT/tools/deploy.sh" "$dir" || die "佈署失敗"
fi

# 先清掉上一輪的編譯產物，否則遊戲會因為 hash 沒變而直接沿用舊 DLL、不重編（早退那條
# 路連 .log 都不寫），我們就分不出「這次編譯成功」與「上次的產物還在」。
# EScriptCompiler.cs:131-139，細節見 docs/knowledge/script-compilation.md §4.3
rm -f "$ELIN_PACKAGE_DIR/$name/$asm.log" "$ELIN_PACKAGE_DIR/$name/$asm.dll" \
      "$ELIN_PACKAGE_DIR/$name/$asm.pdb"

trap 'stop_elin' EXIT INT TERM

info "無頭啟動遊戲（-batchmode -nographics，最多等 ${timeout_s}s）…"
launch_elin_headless "$gamelog"

# ModManager.RefreshMods() 掃完會印總數（vendor/elin-decompiled/Elin/ModManager.cs:138）
if ! wait_for_log "$gamelog" "Total number of mods:" "$timeout_s"; then
    warn "逾時：日誌一直沒出現 'Total number of mods:'"
    [ -s "$gamelog.proton" ] && { echo "--- proton stderr ---" >&2; tail -20 "$gamelog.proton" >&2; }
    [ -s "$gamelog" ] && { echo "--- 遊戲日誌尾端 ---" >&2; elin_log_signal "$gamelog" | tail -30 >&2; }
    die "遊戲沒跑到 mod 載入階段。完整日誌：$gamelog"
fi

# 再等 EScriptLoad 印出 marker。
# ⚠️ 這裡**只能**等 marker，不能加上 `|$asm` 之類的替代條件：組件名在「編譯完成」
# 那行就會出現，比 EScriptLoad 早，等到它就會提早往下走，然後誤判證據 ③ 失敗
# （2026-08-02 踩過，同一個 mod 一次通過一次失敗，差別只在這裡）。
marker="\\[$name\\]"
if [ -n "$has_script" ]; then
    wait_for_log "$gamelog" "$marker" 150 || true
fi
sleep 5
stop_elin

# ── 判讀 ───────────────────────────────────────────────────────────────────
rc=0
echo
if grep -qF "$name" "$gamelog" 2>/dev/null; then
    ok "① package 被掃到"
    grep -F "$name" "$gamelog" | head -3 | sed 's/^/    /' >&2
else
    warn "① package 沒被掃到 —— 日誌裡找不到 $name"
    warn "   遊戲認得的 package："
    sed -n '/Loading local Package/,/Total number of mods/p' "$gamelog" | sed 's/^/    /' >&2
    warn "   常見原因：<version> 低於遊戲的 versionMod，會被 BaseModPackage.IsValidVersion 靜默剔除"
    rc=1
fi

csclog="$ELIN_PACKAGE_DIR/$name/$asm.log"
if [ -z "$has_script" ]; then
    info "② 這個 mod 沒有 Script/，跳過編譯檢查"
elif [ -f "$csclog" ]; then
    if grep -qiE "error CS|^error" "$csclog"; then
        warn "② Script 編譯有錯："; sed 's/^/    /' "$csclog" >&2; rc=1
    else
        ok "② Script 編譯成功"
        sed 's/^/    /' "$csclog" >&2
    fi
else
    # .log 是編譯成功的最後一步才寫的（EScriptCompiler.cs:182），而 Emit 失敗在 :173
    # 就 throw 了 —— 所以「沒有 .log」同時代表「沒編」與「編譯失敗」兩種可能。
    # 編譯失敗的訊息走 ModUtil.LogModError，在遊戲日誌裡以 `#mod/` 開頭
    # （vendor/elin-decompiled/Elin/ModUtil.cs:72-80）。
    warn "② 遊戲沒有產出 $asm.log —— Script/ 沒被編譯，或編譯失敗了"; rc=1
    if grep -q '^#mod/' "$gamelog" 2>/dev/null; then
        warn "   日誌裡的 mod 錯誤："
        grep -A 4 '^#mod/' "$gamelog" | sed 's/^/    /' >&2
    else
        warn "   日誌裡沒有 #mod/ 錯誤 —— 比較像是 ModdingKit 沒起來（檢查 winhttp 注入）"
    fi
fi

if [ -z "$has_script" ]; then
    :
elif grep -qE "$marker" "$gamelog" 2>/dev/null; then
    ok "③ EScriptLoad 有跑"
    grep -E "$marker" "$gamelog" | head -5 | sed 's/^/    /' >&2
else
    warn "③ 沒看到 $marker —— EScriptLoad 沒跑到，或這個 mod 沒印 marker"; rc=1
fi

echo
if [ "$rc" -eq 0 ]; then
    ok "$name verify 通過"
else
    warn "$name verify 失敗。完整日誌：tools/verify.sh --log"
fi
exit "$rc"
