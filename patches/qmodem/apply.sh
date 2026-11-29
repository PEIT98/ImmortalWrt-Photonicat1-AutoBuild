#!/bin/sh
# QM 计时、USB 扫描、自动 APN 与运营商显示的统一构建入口。
set -eu
directory=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
feed=${1:?需要 QModem Feed 目录}
sh "$directory/fix-qmodem-monotonic-clock.sh" "$feed"
sh "$directory/fix-qmodem-usb.sh" "$feed"
sh "$directory/fix-qmodem-auto-apn.sh" "$feed"
sh "$directory/fix-qmodem-ipv6-probes.sh" "$feed"
sh "$directory/fix-qmodem-isp-name.sh" "$feed"
