#!/usr/bin/env bash
# 建立一個新 mod 的骨架（package.xml + Script/ + README）。
# 用法：
#   tools/new.sh <short-name> [--title "顯示名稱"] [--no-script]
#
# 例：tools/new.sh relics --title "Relics of Elin"
#     → mods/elin-relics/{package.xml,Script/Main.cs,README.md}
#
# 命名慣例：目錄叫 elin-<short>，<id> 叫 justty32.elin.<short>。
# id 只是唯一識別，但它同時決定遊戲編譯出來的 DLL 檔名
# （[ ._]+ 會被換成 -，見 lib/mod.sh 的 mod_assembly_name）。
#
# <version> 預設抄遊戲 _ModdingKit 的版本：太低會被判定不相容而靜默不載入。

source "$(dirname "$0")/lib.sh"
handle_help_flag "$@"

[ "$#" -ge 1 ] || die "用法: tools/new.sh <short-name> [--title \"顯示名稱\"] [--no-script]"

short="$1"; shift
title=""; want_script=1
while [ "$#" -gt 0 ]; do
    case "$1" in
        --title) title="$2"; shift ;;
        --no-script) want_script=0 ;;
        *) die "未知參數: $1" ;;
    esac
    shift
done

name="elin-$short"
dir="$ELIN_MODS_DIR/$name"
[ -e "$dir" ] && die "$dir 已存在"
id="justty32.elin.$short"
[ -n "$title" ] || title="$short"

require_game
version="$(mod_field "$ELIN_MODKIT_PKG" version 2>/dev/null)"
[ -n "$version" ] || version="0.23.317"

mkdir -p "$dir"
cat > "$dir/package.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<Meta>
  <title>$title</title>
  <id>$id</id>
  <author>justty32</author>
  <loadPriority>100</loadPriority>
  <version>$version</version>
  <tags>Custom</tags>
  <description>$title</description>
  <builtin>false</builtin>
</Meta>
XML

if [ "$want_script" -eq 1 ]; then
    mkdir -p "$dir/Script"
    cat > "$dir/Script/Main.cs" <<CS
// $title — 進入點。
// Script/ 底下的 .cs 由遊戲用 Roslyn 在執行期編譯（EScriptCompiler.PackageScriptCompiler）。
// 注意：檔案編譯**沒有** implicit using，要用什麼就自己 using 什麼。
using UnityEngine;

public static class Main
{
    // 載入時（遊戲啟動、或遊戲內主控台 cs.recompile）
    public static void EScriptLoad()
    {
        Debug.Log("[$name] loaded");
    }

    // 卸載時（可選）
    public static void EScriptUnload()
    {
        Debug.Log("[$name] unloaded");
    }
}
CS
fi

cat > "$dir/README.md" <<MD
# $title

\`$id\`｜Elin mod。

## 這個 mod 做什麼

（一句話）

## 開發迴圈

\`\`\`bash
tools/lint.sh   $short     # 秒級：package.xml + C# 編譯檢查
tools/deploy.sh $short     # 佈署到遊戲的 Package/
tools/verify.sh $short     # 無頭啟動，確認真的被載入
\`\`\`

遊戲已經在跑的話，改完 \`.cs\` 直接在遊戲內主控台打 \`cs.recompile\` 熱重載，不用重開。
MD

ok "已建立 $dir"
info "下一步：tools/lint.sh $short"
