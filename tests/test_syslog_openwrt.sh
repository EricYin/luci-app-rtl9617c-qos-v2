#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Run on OpenWrt with an extracted LuCI + ucode-mod-socket package tree.
# Usage: sh tests/test_syslog_openwrt.sh /tmp/extracted
# No installation, system UCI edits, live audit events or non-loopback traffic.
set -eu
umask 077
pkg=$(cd "${1:?missing extracted package directory}" && pwd)
daemon="$pkg/usr/libexec/rtl9617c-audit-syslog"
test -x "$daemon"
test -f "$pkg/usr/lib/ucode/socket.so"
test -f "$pkg/usr/share/ucode/rtl9617c/qos_v2_syslog.uc"
tmp=$(mktemp -d /tmp/rtl9617c-udp-test.XXXXXXXX)
rx='' tx=''
cleanup() {
	for pid in $tx $rx; do
		kill "$pid" 2>/dev/null || true
		wait "$pid" 2>/dev/null || true
	done
	rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
cd "$tmp"
mkdir config delta
export RTL9617C_RUN_DIR="$tmp" RTL9617C_DPI_PROC="$tmp"
ln -s /usr/lib/ucode/uci.so real_uci.so
cat >uci.uc <<'EOF'
import { cursor as original } from 'real_uci';
export function cursor() {
	let base = getenv('RTL9617C_RUN_DIR');
	return original(base + '/config', base + '/delta');
};
EOF
set -- -L "$tmp/*.uc" -L "$tmp/*.so" -L "$pkg/usr/lib/ucode/*.so" -L "$pkg/usr/share/ucode/*.uc"
echo "config audit 'audit'
	option enabled '1'
	option marker 'isolated-test'" >config/rtl9617c_qos_v2
ucode "$@" -e '
	import { cursor } from "uci";
	if (cursor().get("rtl9617c_qos_v2", "audit", "marker") !== "isolated-test")
		die("UCI isolation failed\n");'
cat >receiver.uc <<'EOF'
import * as net from 'socket';
import { writefile } from 'fs';
let s = net.create(net.AF_INET, net.SOCK_DGRAM);
if (!s || !s.bind({address:'127.0.0.1', port:0})) die('bind failed\n');
writefile('port', '' + s.sockname().port);
for (let n = 0; n <= 4096; n++) {
	let packet = s.recv(2048);
	if (!packet || length(packet) > 1024 || index(packet, '<174>1 ') != 0)
		die('invalid syslog datagram\n');
	let e = json(substr(packet, index(packet, '{')));
	if (!n) {
		if (e.event != 'syslog_test' || length(keys(e)) != 2) die('bad test event\n');
		continue;
	}
	if (e.event != 'dpi_audit' || e.seq != n + 1 || e.bytes_at_event != 1280)
		die('unexpected sequence or payload at event ' + n + '\n');
	for (let k in ['mac', 'src', 'dst', 'host', 'device'])
		if (exists(e, k)) die('unexpected private field ' + k + '\n');
}
writefile('received', '4096');
EOF
ucode "$@" receiver.uc &
rx=$!
wait_file() {
	local count=0
	while [ ! -s "$1" ]; do
		count=$((count + 1))
		[ "$count" -le 12 ] || { echo "timeout waiting for $1" >&2; exit 1; }
		kill -0 "$2" || exit 1
		sleep 1
	done
}
wait_file port "$rx"
port=$(cat port)
test "$port" -gt 0
sed -e "s/option enabled '0'/option enabled '1'/" \
	-e "s/option server ''/option server '127.0.0.1'/" \
	-e "s/option port '514'/option port '$port'/" \
	"$pkg/etc/config/rtl9617c_audit_syslog" >config/rtl9617c_audit_syslog
ucode "$@" -e '
	import { cursor } from "uci";
	let c = cursor().get_all("rtl9617c_audit_syslog", "syslog");
	if (c.server !== "127.0.0.1" || c.port !== ARGV[0]) die("unexpected destination\n");' "$port"
echo test-session >syslog.active
printf '1\t1700000200\t4\t17\t192.0.2.50\t51234\t192.0.2.1\t443\taa:bb:cc:dd:ee:50\t-1\tquic_sni\t7\tcat_04002\tBilibili\tvideo.example\t1280\n' >audit_log
ucode "$@" "$daemon" test
nice -n 10 ucode "$@" "$daemon" &
tx=$!
wait_file syslog.json "$tx"
awk 'BEGIN { FS=OFS="\t" } { for(i=4097; i>1; i--) { $1=i; print } }' audit_log >new
mv new audit_log
wait_file received "$rx"
wait "$rx"
rx=''
sleep 1
ucode -e '
	import { readfile } from "fs";
	let s = json(readfile("syslog.json"));
	if (s.last_seq != 4097 || s.stats.sent != 4096 || s.pending ||
	    s.stats.dropped || s.stats.missed || s.stats.failed || s.stats.malformed ||
	    s.stats.filtered || s.stats.read_errors) die("counter mismatch\n");
	print("Loopback PASS: test packet + 4096 ordered events, private fields omitted\n");'
grep -E '^(VmRSS|VmHWM):' "/proc/$tx/status" || true
ticks() { awk '{print $14 + $15}' "/proc/$tx/stat"; }
before=$(ticks)
sleep 10
echo "Idle CPU ticks over 10s with full simulated ring: $(( $(ticks) - before ))"
rm syslog.active
wait "$tx"
tx=''
