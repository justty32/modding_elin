#!/usr/bin/env bash
# mod 目錄與 package.xml 的解析。由 lib.sh 載入，不要直接執行。
#
#   resolve_mod_dir <名稱|路徑>   把使用者給的三種寫法統一成絕對路徑
#   mod_field <目錄> <欄位>       讀 package.xml 的一個欄位（真的解 XML，不是 grep）
#   mod_names                     列出 mods/ 底下所有 mod
#   mod_assembly_name <id>        遊戲編譯 Script/ 後產出的 DLL 名（規則見下）
#
# package.xml 用 python3 的 ElementTree 解析：欄位可能跨行、可能有屬性、可能帶
# XML entity，grep 全部會讀錯。

# 三種寫法都吃：`selftest`、`elin-selftest`、完整路徑
resolve_mod_dir() {
    local arg="$1" d
    [ -n "$arg" ] || die "沒有指定 mod"
    for d in "$arg" "$ELIN_MODS_DIR/$arg" "$ELIN_MODS_DIR/elin-$arg"; do
        if [ -f "$d/package.xml" ]; then
            (cd "$d" && pwd)
            return 0
        fi
    done
    die "找不到 mod「$arg」（在 $ELIN_MODS_DIR/ 底下找不到含 package.xml 的目錄）"
}

mod_names() {
    local d
    for d in "$ELIN_MODS_DIR"/*/; do
        [ -f "$d/package.xml" ] && basename "$d"
    done
}

mod_field() {
    local dir="$1" field="$2"
    require_python
    python3 - "$dir/package.xml" "$field" <<'PY'
import sys, xml.etree.ElementTree as ET
path, field = sys.argv[1], sys.argv[2]
try:
    root = ET.parse(path).getroot()
except ET.ParseError as e:
    sys.stderr.write(f"package.xml 不是合法 XML: {e}\n"); sys.exit(2)
el = root.find(field)
print("" if el is None or el.text is None else el.text.strip())
PY
}

# 遊戲把 Script/*.cs 編出來的 DLL 叫什麼：
#   EScriptCompiler.GetPackageScriptName(id) = Regex.Replace(id, "[ ._]+", "-")
#   （vendor/game/Package/_ModdingKit/Source/ModdingKit/Scripting/EScriptCompiler.cs:94）
# 產物與同名 .log 都寫在 Package/<Mod>/ 底下，是 verify 的重要證據。
mod_assembly_name() {
    printf '%s\n' "$1" | sed -E 's/[ ._]+/-/g'
}

mod_script_files() {
    local dir="$1"
    [ -d "$dir/Script" ] || return 0
    find "$dir/Script" -name '*.cs' -type f | sort
}
