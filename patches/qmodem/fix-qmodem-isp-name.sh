#!/bin/sh
# Normalize known China carrier identifiers in QModem display fields only.
set -eu
. "$(dirname "$0")/../../scripts/lib/patch.sh"
feed=${1:?需要 QModem Feed 目录}
pc_init
for vendor in fibocom quectel; do
    pc_load "$feed/application/qmodem/files/usr/share/qmodem/vendor/$vendor.sh"
    if [ "$vendor" = fibocom ]; then
        pc_replace '        #SIM Number（SIM卡号码，手机号）' '        # Photonicat: translate known carrier identifiers for display only.
        case "$isp" in
            46000|46002|46004|4E2D56FD79FB52A8) isp="中国移动" ;;
            46001|46009|4E2D56FD8054901A) isp="中国联通" ;;
            46003|46011|4E2D56FD75354FE1) isp="中国电信" ;;
            46015|N-V) isp="中国广电" ;;
        esac

        #SIM Number（SIM卡号码，手机号）' "$vendor 运营商名称显示"
    else
        pc_replace '    #SIM Number（SIM卡号码，手机号）' '    # Photonicat: translate known carrier identifiers for display only.
    case "$isp" in
        46000|46002|46004|4E2D56FD79FB52A8) isp="中国移动" ;;
        46001|46009|4E2D56FD8054901A) isp="中国联通" ;;
        46003|46011|4E2D56FD75354FE1) isp="中国电信" ;;
        46015|N-V) isp="中国广电" ;;
    esac

    #SIM Number（SIM卡号码，手机号）' "$vendor 运营商名称显示"
    fi
    sh -n "$PC_WORK"
done
pc_commit
echo 'QModem：Fibocom / Quectel 已添加运营商名称显示映射。'
