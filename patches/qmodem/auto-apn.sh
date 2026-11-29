#!/bin/sh
# Use the active PDP context when QModem has no manually configured APN.
pwrt_pick_apn() {
    awk -F '"' -v pdp="$pdp_index" -v column="$1" '
        /^\+CGDCONT:[[:space:]]*|^\+CGCONTRDP:[[:space:]]*/ {
            cid=$1
            sub(/^[^:]*:[[:space:]]*/, "", cid)
            sub(/,.*/, "", cid)
            gsub(/[[:space:]]/, "", cid)
            if (cid != pdp) next
            value=$column
            if (tolower(value) ~ /^(ims|sos|xcap|emergency)$/) next
            if (value ~ /^[A-Za-z0-9][A-Za-z0-9_.-]*$/) {
                print value
                exit
            }
        }'
}
pwrt_auto_apn() {
    local selected imsi
    [ "$(uci -q get "qmodem.$modem_config.photonicat_auto_apn")" != 0 ] || return 0
    case "$apn" in ''|auto|AUTO) ;; *) return 0 ;; esac
    case "$pdp_index" in ''|*[!0-9]*) return 0 ;; esac
    [ -n "$at_port" ] || return 0
    selected=$(at "$at_port" 'AT+CGDCONT?' 2>/dev/null | pwrt_pick_apn 4)
    if [ -z "$selected" ]; then
        selected=$(at "$at_port" 'AT+CGCONTRDP' 2>/dev/null | pwrt_pick_apn 2)
    fi
    if [ -z "$selected" ]; then
        imsi=$(at "$at_port" 'AT+CIMI' 2>/dev/null | tr -d '\r' |
            awk '/^[0-9]+$/ && length($0)>=14 && length($0)<=15 {print; exit}')
        case "$imsi" in
            46000*|46002*|46007*|46008*|46013*) selected=cmnet ;;
            46001*) selected=3gnet ;;
            46011*) selected=ctnet ;;
        esac
    fi
    if [ -n "$selected" ]; then
        apn=$selected
        m_debug "auto APN: modem=$modem_config pdp=$pdp_index apn=$apn"
    else
        m_debug "auto APN: modem=$modem_config no usable APN found; QModem fallback remains"
    fi
    return 0
}
