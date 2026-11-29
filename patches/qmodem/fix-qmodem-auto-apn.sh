#!/bin/sh
# Install automatic APN lookup for QModem AT dialing.
set -eu
. "$(dirname "$0")/../../scripts/lib/patch.sh"
feed=${1:?需要 QModem Feed 目录}
fragment="$(dirname "$0")/auto-apn.sh"
target="$feed/application/qmodem/files/usr/share/qmodem/fixes/auto-apn.sh"
test -s "$fragment" || pc_fail '缺少自动 APN 片段'
sh -n "$fragment"
if [ -e "$target" ] && ! cmp -s "$fragment" "$target"; then
    pc_fail '已存在不同版本的自动 APN 片段，请先核对'
fi
pc_init
pc_load "$feed/application/qmodem/files/usr/share/qmodem/modem_dial.sh"
pc_require 'at_dial()'
pc_replace 'at_dial()
{
    if [ -z "$pdp_type" ];then' 'at_dial()
{
    . /usr/share/qmodem/fixes/auto-apn.sh # Pwrt-AUTO-APN
    pwrt_auto_apn
    if [ -z "$pdp_type" ];then' 'QModem 自动 APN 拨号入口'
sh -n "$PC_WORK"
pc_commit
install -Dm644 "$fragment" "$target"
echo 'QModem：自动 APN 模式读取当前 PDP 的 APN，手动设置不变。'
