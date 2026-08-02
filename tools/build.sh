#!/usr/bin/env bash
# 把 mod 打包成可散布的 zip。
# 用法：
#   tools/build.sh <mod>            # → mods/build/<mod>-<version>.zip（開發暫存，不版控）
#   tools/build.sh <mod> --dist     # → mods/dist/<mod>-<version>.zip（交付成品，帶 SOURCE.md）
#
# zip 內是**一層 mod 目錄**（`<mod>/package.xml` …），解壓進遊戲的 Package/ 就能用。
#
# 排除項：README.md（本 repo 的說明）、遊戲寫回來的編譯產物（*.dll / *.pdb / *.log）、
# 版控與編輯器雜物。這些進了包只會讓使用者的 Package/ 髒掉，還可能讓遊戲載到過期的 DLL。
#
# 注意：Steam Workshop 的正式發佈走遊戲內 Mod Viewer → Publish，不是這個 zip。
# 這個 zip 是給「手動安裝」與「交給別的 agent／機器」用的。

source "$(dirname "$0")/lib.sh"
handle_help_flag "$@"

[ "$#" -ge 1 ] || die "用法: tools/build.sh <mod> [--dist]"

dir="$(resolve_mod_dir "$1")"; shift
to_dist=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --dist) to_dist=1 ;;
        *) die "未知參數: $1" ;;
    esac
    shift
done

require_zip
"$MODKIT_ROOT/tools/lint.sh" "$dir" >/dev/null || die "lint 未通過，拒絕打包"

name="$(basename "$dir")"
version="$(mod_field "$dir" version)"
[ -n "$version" ] || version="0.0.0"

if [ "$to_dist" -eq 1 ]; then
    outdir="$ELIN_DIST_DIR"
else
    outdir="$ELIN_BUILD_DIR"
fi
mkdir -p "$outdir"
out="$outdir/$name-$version.zip"
rm -f "$out"

(
    cd "$(dirname "$dir")"
    zip -rq "$out" "$name" \
        -x "$name/README.md" \
        -x "$name/*.dll" -x "$name/*.pdb" -x "$name/*.log" \
        -x "$name/.git/*" -x "$name/*.swp" -x "$name/*~"
)

if [ "$to_dist" -eq 1 ]; then
    cat > "$outdir/$name-$version.SOURCE.md" <<MD
# $name $version

- 來源：\`mods/$name/\`（本 repo）
- 打包時間：$(date -Iseconds)
- 打包指令：\`tools/build.sh $name --dist\`
- 安裝：解壓到 \`<Elin 安裝目錄>/Package/\`，遊戲重開即生效
MD
fi

ok "$out ($(du -h "$out" | cut -f1))"
