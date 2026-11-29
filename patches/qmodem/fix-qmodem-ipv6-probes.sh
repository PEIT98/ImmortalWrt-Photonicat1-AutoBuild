#!/bin/sh
# Do not start another RA/NDP probe while the same probe is running on this netdev.
set -eu
. "$(dirname "$0")/../../scripts/lib/patch.sh"
feed=${1:?需要 QModem Feed 目录}
pc_init
pc_load "$feed/application/qmodem/files/usr/share/qmodem/modem_dial.sh"
pc_replace '                    [ "$ifup_time" -lt 5 ] && continue
                    rdisc6 $origin_device &
                    ndisc6 fe80::1 $origin_device &' '                    [ "$ifup_time" -lt 5 ] && continue
                    if [ -n "$origin_device" ]; then
                        if ! pgrep -f "(^|/)rdisc6[[:space:]]+$origin_device\$" >/dev/null 2>&1; then
                            rdisc6 "$origin_device" &
                        fi
                        if ! pgrep -f "(^|/)ndisc6[[:space:]]+fe80::1[[:space:]]+$origin_device\$" >/dev/null 2>&1; then
                            ndisc6 fe80::1 "$origin_device" &
                        fi
                    fi' 'QModem IPv6 RA/NDP 探测去重'
sh -n "$PC_WORK"
pc_commit
echo 'QModem：IPv6 RA/NDP 探测按网卡去重。'
