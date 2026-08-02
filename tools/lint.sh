#!/usr/bin/env bash
# 靜態檢查一個 mod：package.xml 欄位語意 + Script/*.cs 對照遊戲組件真的編譯一次。
# 用法：
#   tools/lint.sh <mod>              # 檢查一個
#   tools/lint.sh --all              # 檢查 mods/ 底下全部
#
# 檢查項目：
#   1. package.xml 是合法 XML，且 <title> <id> <version> 都有值
#   2. <id> 不與遊戲內建 package 撞名
#   3. <version> 不低於遊戲的 mod 相容版本
#      （BaseModPackage.IsValidVersion: !Version.Get(version).IsBelow(BaseCore.Instance.versionMod)
#        —— vendor/elin-decompiled/Elin/Plugins.basecore/BaseModPackage.cs:50-53。
#        versionMod 是 Unity Inspector 欄位讀不到，這裡拿 _ModdingKit/package.xml 的版本當代理值，
#        只當警告不當錯誤。）
#   4. Script/**/*.cs 用 Roslyn 對照 Elin_Data/Managed/*.dll 編譯一次
#
# 為什麼 lint 可信、以及它跟遊戲的唯一差異：docs/knowledge/script-compilation.md §4
# 摘要：遊戲內也是 Roslyn（EScriptCompiler.CompileScripts），編譯選項對齊
#   -langversion:latest / -nullable:enable / -define:TRACE / -target:library。
# 差異只在參考組件——遊戲用「執行期已載入的組件」，這裡用磁碟上的超集近似。
#
# 注意：Script/*.cs **沒有** implicit using。ModdingKit 的 DefaultScriptNamespaces
# 只套用在 cs.eval 的腳本上（EScriptOptions.DefaultScriptOptions），檔案編譯走的是
# DefaultCompilationOptions，不含任何 using。每個檔案都要自己寫 using。

source "$(dirname "$0")/lib.sh"
handle_help_flag "$@"

[ "$#" -ge 1 ] || die "用法: tools/lint.sh <mod> | --all"

lint_one() {
    local dir="$1" name id version title failed=0
    name="$(basename "$dir")"

    # ── 1. package.xml ─────────────────────────────────────────────────────
    [ -f "$dir/package.xml" ] || die "$name: 沒有 package.xml"
    title="$(mod_field "$dir" title)"   || die "$name: package.xml 解析失敗"
    id="$(mod_field "$dir" id)"
    version="$(mod_field "$dir" version)"

    [ -n "$title" ]   || { warn "$name: package.xml 缺 <title>"; failed=1; }
    [ -n "$id" ]      || { warn "$name: package.xml 缺 <id>"; failed=1; }
    [ -n "$version" ] || { warn "$name: package.xml 缺 <version>"; failed=1; }

    # ── 2. id 不能撞內建 package ────────────────────────────────────────────
    local builtin_ids
    builtin_ids="$(for p in "$ELIN_PACKAGE_DIR"/_*/package.xml; do
        [ -f "$p" ] && mod_field "$(dirname "$p")" id
    done 2>/dev/null)"
    if [ -n "$id" ] && printf '%s\n' "$builtin_ids" | grep -qxF "$id"; then
        warn "$name: <id> '$id' 與遊戲內建 package 撞名"; failed=1
    fi

    # ── 3. 版本相容 ────────────────────────────────────────────────────────
    local modkit_ver=""
    [ -f "$ELIN_MODKIT_PKG/package.xml" ] && modkit_ver="$(mod_field "$ELIN_MODKIT_PKG" version)"
    if [ -n "$version" ] && [ -n "$modkit_ver" ]; then
        if [ "$(printf '%s\n%s\n' "$version" "$modkit_ver" | sort -V | head -1)" = "$version" ] \
           && [ "$version" != "$modkit_ver" ]; then
            warn "$name: <version> $version 低於 ModdingKit 的 $modkit_ver，遊戲可能判定不相容而不載入"
        fi
    fi

    # ── 4. C# 編譯檢查 ─────────────────────────────────────────────────────
    local scripts
    scripts="$(mod_script_files "$dir")"
    if [ -z "$scripts" ]; then
        info "$name: 沒有 Script/*.cs，跳過編譯檢查"
    else
        require_game; require_csc
        local refs=() d
        for d in "$ELIN_MANAGED_DIR"/*.dll "$ELIN_GAME_DIR"/BepInEx/core/*.dll "$ELIN_MODKIT_PKG"/*.dll; do
            [ -f "$d" ] && refs+=("-r:$d")
        done
        local tmp; tmp="$(mktemp -d)"
        trap 'rm -rf "$tmp"' RETURN
        local out
        # shellcheck disable=SC2086
        if ! out="$(dotnet "$ELIN_CSC" -nostdlib -noconfig -nologo \
                        -langversion:latest -target:library -nullable:enable -define:TRACE \
                        -out:"$tmp/$(mod_assembly_name "${id:-$name}").dll" \
                        "${refs[@]}" $scripts 2>&1)"; then
            printf '%s\n' "$out" >&2
            warn "$name: C# 編譯失敗"
            failed=1
        elif [ -n "$out" ]; then
            printf '%s\n' "$out" >&2
        fi
        [ "$failed" -eq 0 ] && info "$name: $(printf '%s\n' "$scripts" | wc -l) 個 .cs 編譯通過"
    fi

    if [ "$failed" -eq 0 ]; then ok "$name lint 通過"; return 0; else return 1; fi
}

rc=0
if [ "$1" = "--all" ]; then
    while read -r n; do
        [ -n "$n" ] || continue
        lint_one "$ELIN_MODS_DIR/$n" || rc=1
    done < <(mod_names)
else
    lint_one "$(resolve_mod_dir "$1")" || rc=1
fi
exit "$rc"
