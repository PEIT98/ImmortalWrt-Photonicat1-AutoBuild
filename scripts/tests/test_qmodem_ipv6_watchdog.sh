#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
export PWRT_IPV6_STATE_ROOT="$tmp/state" PWRT_IPV6_UPTIME_FILE="$tmp/uptime"
export PWRT_TEST_ACTIONS="$tmp/actions" PWRT_TEST_MODEL=fm350-gl PWRT_TEST_V4=1 PWRT_TEST_V6=0
printf '1000.00 0.00\n' > "$tmp/uptime"
: > "$tmp/actions"

cat > "$tmp/bin/uci" <<'SH'
#!/bin/sh
case "$*" in
    '-q show qmodem') echo 'qmodem.6_1=modem-device' ;;
    '-q get qmodem.6_1.name') echo "$PWRT_TEST_MODEL" ;;
    '-q get network.6_1v6') echo interface ;;
    '-q get qmodem.6_1.photonicat_ipv6_recover') [ -z "${PWRT_TEST_OPT:-}" ] || echo "$PWRT_TEST_OPT" ;;
esac
SH
cat > "$tmp/bin/ubus" <<'SH'
#!/bin/sh
case "$*" in
    *' status') echo '{"up":true,"uptime":120,"l3_device":"eth2"}' ;;
    *' renew') echo "renew $*" >> "$PWRT_TEST_ACTIONS" ;;
esac
SH
cat > "$tmp/bin/jsonfilter" <<'SH'
#!/bin/sh
case "$*" in
    *'@."ipv6-prefix"[0].address'*) [ -z "${PWRT_TEST_PREFIX_0:-}" ] || echo '2001:db8:1::' ;;
    *'@."ipv6-prefix"[0].preferred'*) [ -z "${PWRT_TEST_PREFIX_0:-}" ] || echo "${PWRT_TEST_PREFIX_0%%:*}" ;;
    *'@."ipv6-prefix"[0].valid'*) [ -z "${PWRT_TEST_PREFIX_0:-}" ] || echo "${PWRT_TEST_PREFIX_0#*:}" ;;
    *'@."ipv6-prefix"[1].address'*) [ -z "${PWRT_TEST_PREFIX_1:-}" ] || echo '2001:db8:2::' ;;
    *'@."ipv6-prefix"[1].preferred'*) [ -z "${PWRT_TEST_PREFIX_1:-}" ] || echo "${PWRT_TEST_PREFIX_1%%:*}" ;;
    *'@."ipv6-prefix"[1].valid'*) [ -z "${PWRT_TEST_PREFIX_1:-}" ] || echo "${PWRT_TEST_PREFIX_1#*:}" ;;
    *'@.uptime'*) echo 120 ;;
    *'@.l3_device'*) echo eth2 ;;
    *'@.up'*) echo true ;;
esac
SH
cat > "$tmp/bin/ip" <<'SH'
#!/bin/sh
[ "$PWRT_TEST_V6" = 1 ] || exit 0
case "$*" in
    *' route '*) echo 'default via fe80::1 dev eth2' ;;
    *' addr '*) echo '    inet6 2001:db8::12/64 scope global' ;;
esac
SH
cat > "$tmp/bin/ping6" <<'SH'
#!/bin/sh
[ "$PWRT_TEST_V6" = 1 ]
SH
cat > "$tmp/bin/ping" <<'SH'
#!/bin/sh
[ "$PWRT_TEST_V4" = 1 ]
SH
for tool in ifup ifdown logger; do
    cat > "$tmp/bin/$tool" <<'SH'
#!/bin/sh
echo "${0##*/} $*" >> "$PWRT_TEST_ACTIONS"
SH
done
cat > "$tmp/bin/sleep" <<'SH'
#!/bin/sh
exit 0
SH
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"
check() { sh "$root/files/usr/sbin/photonicat-qmodem-ipv6-watchdog" --once; }
actions() { grep -c "$1" "$tmp/actions" || :; }
expect() { [ "$(actions "$1")" = "$2" ] || { echo "FAIL: $1 expected $2" >&2; exit 1; }; }

PWRT_TEST_V4=0; export PWRT_TEST_V4
check; check; check
expect renew 0
PWRT_TEST_V4=1; export PWRT_TEST_V4
PWRT_TEST_MODEL=rm520n-gl; export PWRT_TEST_MODEL
check; check; check
expect renew 0
# RM520N is monitored by default once it has demonstrated working IPv6.
PWRT_TEST_MODEL=rm520n-gl; export PWRT_TEST_MODEL
check; check; check
expect renew 0
PWRT_TEST_V6=1; export PWRT_TEST_V6
check
[ -f "$tmp/state/6_1/seen_healthy" ]
PWRT_TEST_V6=0; export PWRT_TEST_V6
check; check
expect renew 0
check
expect renew 1
check; check; check
expect ifdown 0
printf '1120.00 0.00\n' > "$tmp/uptime"
check
expect ifdown 1
expect 'ifup 6_1v6' 1
check; check; check
expect renew 1
PWRT_TEST_V6=1; export PWRT_TEST_V6
check
[ "$(cat "$tmp/state/6_1/failures")" = 0 ]
PWRT_TEST_OPT=0; export PWRT_TEST_OPT
PWRT_TEST_V6=0; export PWRT_TEST_V6
check; check; check
expect renew 1

# A delegated prefix nearing expiry is renewed proactively, at most every 300 seconds.
PWRT_TEST_OPT=; PWRT_TEST_V6=1; PWRT_TEST_PREFIX_0='240:1200'
export PWRT_TEST_OPT PWRT_TEST_V6 PWRT_TEST_PREFIX_0
rm -rf "$tmp/state/6_1"
: > "$tmp/actions"
check; check
expect renew 1
printf '1430.00 0.00\n' > "$tmp/uptime"
check
expect renew 2
expect ifdown 0

# A working new prefix makes a deprecated old prefix harmless.
PWRT_TEST_PREFIX_0='0:120'; PWRT_TEST_PREFIX_1='900:1200'
export PWRT_TEST_PREFIX_0 PWRT_TEST_PREFIX_1
: > "$tmp/actions"
check; check; check
expect renew 0
expect ifdown 0

# A deprecated prefix remains valid: renew it, but do not restart a healthy link.
PWRT_TEST_PREFIX_1=; export PWRT_TEST_PREFIX_1
check; check; check
expect renew 1
expect ifdown 0

# When all known prefixes have expired, use the existing failure/renew/restart path.
PWRT_TEST_PREFIX_0='0:0'; export PWRT_TEST_PREFIX_0
check; check; check
expect renew 2
printf '1530.00 0.00\n' > "$tmp/uptime"
check; check; check
expect ifdown 1
expect 'ifup 6_1v6' 1

# The persistent service and --once runs share the same nonblocking lock.
rm -rf "$tmp/state/6_1"
: > "$tmp/actions"
PWRT_TEST_PREFIX_0='240:1200'; export PWRT_TEST_PREFIX_0
exec 8>"$tmp/state/watchdog.lock"
flock -n 8
check
expect renew 0
flock -u 8
exec 8>&-
check
expect renew 1
echo 'PASS multi-modem recovery, prefix lifetimes, duplicate-process lock and opt-out'
