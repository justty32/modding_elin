#!/usr/bin/env bash
# 訊息輸出與 --help 產生。由 lib.sh 載入，不要直接執行。
#
#   die / info / ok / warn   統一格式的訊息（都印到 stderr，stdout 留給資料）
#   handle_help_flag "$@"    看到 -h / --help 就把呼叫者的檔頭註解印出來後結束
#
# 「說明從檔頭生成」是刻意的：說明與實作在同一個檔案裡，改實作時說明就在眼前，
# 不會像另開一份 usage 字串那樣默默過期。

_c_red=$'\033[31m'; _c_green=$'\033[32m'; _c_yellow=$'\033[33m'; _c_dim=$'\033[2m'; _c_off=$'\033[0m'
[ -t 2 ] || { _c_red=""; _c_green=""; _c_yellow=""; _c_dim=""; _c_off=""; }

die()  { printf '%s\n' "${_c_red}✗ $*${_c_off}" >&2; exit 1; }
info() { printf '%s\n' "${_c_dim}· $*${_c_off}" >&2; }
ok()   { printf '%s\n' "${_c_green}✓ $*${_c_off}" >&2; }
warn() { printf '%s\n' "${_c_yellow}! $*${_c_off}" >&2; }

# 把呼叫者（$0）檔頭的連續 # 註解區塊（跳過 shebang）印出來當說明
print_header_help() {
    local f="${1:-$0}"
    sed -n '2,/^[^#]/p' "$f" | sed -e '/^[^#]/d' -e 's/^# \{0,1\}//'
}

handle_help_flag() {
    local a
    for a in "$@"; do
        case "$a" in
            -h|--help) print_header_help "$0"; exit 0 ;;
        esac
    done
}
