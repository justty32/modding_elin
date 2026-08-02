#!/usr/bin/env bash
# 共用函式庫的**聚合入口**。用 `source "$(dirname "$0")/lib.sh"` 引入，不要直接執行。
#
# 實作按職責拆在 tools/lib/ 底下，本檔只負責照順序載入（有相依關係，順序不能亂）：
#
#   lib/log.sh    die / info / ok / warn、--help 從檔頭生成
#   lib/paths.sh  MODKIT_ROOT、ELIN_* 所有路徑常數（皆可用同名環境變數覆寫）
#   lib/deps.sh   require_game / require_csc / require_proton / require_headless ...
#   lib/mod.sh    resolve_mod_dir / mod_field / mod_assembly_name
#   lib/game.sh   Proton + Xvfb 啟動遊戲、等日誌、收尾
#
# 分工線：**bash 只做行程與檔案系統編排**；判讀邏輯能交給既有工具就交出去
# （XML 給 python3 的 ElementTree、C# 給 Roslyn），不要在 bash 裡用 grep 硬解格式。

set -euo pipefail

_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/lib" && pwd)"

# shellcheck source=lib/log.sh
source "$_LIB_DIR/log.sh"
# shellcheck source=lib/paths.sh
source "$_LIB_DIR/paths.sh"
# shellcheck source=lib/deps.sh
source "$_LIB_DIR/deps.sh"
# shellcheck source=lib/mod.sh
source "$_LIB_DIR/mod.sh"
# shellcheck source=lib/game.sh
source "$_LIB_DIR/game.sh"
