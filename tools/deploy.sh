#!/usr/bin/env bash
# 冪等地把 mod 佈署到遊戲的 Package/ 目錄。
# 用法：
#   tools/deploy.sh <mod>              # 複製到 Package/<mod>/
#   tools/deploy.sh <mod> --link       # 改用 symlink（開發用，改檔即生效）
#   tools/deploy.sh <mod> --undeploy   # 移除
#   tools/deploy.sh --list             # 列出目前裝在遊戲裡的非內建 package
#
# 為什麼是 Package/ 而不是別的地方：
#   ModManager.RefreshMods() 依序 LoadLocalPackages() → LoadCustomPackage() → workshop
#   （vendor/elin-decompiled/Elin/ModManager.cs:103-157）
#   BaseModPackage.willActivate 預設就是 true（Plugins.basecore/BaseModPackage.cs:30），
#   所以放進去就會被載入，不必手動 enable。
#
# ⚠️ 但 loadorder.txt 不只是排序快取：LoadLoadOrder() 會覆寫 willActivate
#   （ModManager.cs:96-97），所以曾被使用者關掉的 mod 重新佈署還是關的。
#   完整機制見 docs/knowledge/package-loading.md §4。
#
# --link 的取捨：symlink 讓「改 .cs → 遊戲內 cs.recompile」不用重跑 deploy，開發迴圈最短。
# 但遊戲會把編譯產物（<assembly>.dll / .log）寫回 package 目錄，走 symlink 就是寫進本 repo。
# 所以 .gitignore 有排掉那些產物。要乾淨的驗收就用預設的複製模式。

source "$(dirname "$0")/lib.sh"
handle_help_flag "$@"

[ "$#" -ge 1 ] || die "用法: tools/deploy.sh <mod> [--link] [--undeploy] | --list"

if [ "$1" = "--list" ]; then
    require_game
    for d in "$ELIN_PACKAGE_DIR"/*/; do
        n="$(basename "$d")"
        case "$n" in _*) continue ;; esac
        printf '%s\t%s\t%s\n' "$n" "$(mod_field "$d" id)" "$(mod_field "$d" version)"
    done
    exit 0
fi

dir="$(resolve_mod_dir "$1")"; shift
mode="copy"; action="deploy"
while [ "$#" -gt 0 ]; do
    case "$1" in
        --link) mode="link" ;;
        --copy) mode="copy" ;;
        --undeploy) action="undeploy" ;;
        *) die "未知參數: $1" ;;
    esac
    shift
done

require_game
name="$(basename "$dir")"
dst="$ELIN_PACKAGE_DIR/$name"

if [ "$action" = "undeploy" ]; then
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        rm -rf "$dst"; ok "已移除 $dst"
    else
        warn "$name 本來就沒佈署"
    fi
    exit 0
fi

"$MODKIT_ROOT/tools/lint.sh" "$dir" >/dev/null || die "lint 未通過，拒絕佈署"

# 先清掉舊的，避免 copy 與 symlink 兩種形式混在一起
rm -rf "$dst"

if [ "$mode" = "link" ]; then
    ln -s "$dir" "$dst"
    ok "已 symlink 佈署 $name → $dst"
    info "改 .cs 後在遊戲內主控台打 cs.recompile 即可熱重載"
else
    cp -r "$dir" "$dst"
    # 別把本 repo 的說明與殘留產物帶進遊戲目錄
    rm -f "$dst/README.md" "$dst"/*.dll "$dst"/*.pdb "$dst"/*.log
    ok "已複製佈署 $name → $dst"
fi
