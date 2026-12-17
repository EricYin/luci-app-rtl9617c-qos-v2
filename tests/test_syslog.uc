// SPDX-License-Identifier: GPL-2.0-or-later
'use strict';
import * as log from 'rtl9617c.qos_v2_syslog';
import { writefile, unlink } from 'fs';

let checks = 0;
function check(name, ok) {
	if (!ok) die('FAIL: ' + name + '\n');
	checks++;
}
let cfg = log.validate({ enabled: '1', server: '2001:db8::1' }).config;
check('disabled by default', !log.validate({}).config.enabled);
check('IPv6', cfg?.enabled && cfg.port == 514);
check('IPv4', log.validate({ server: '192.0.2.1', enabled: 1 }).config != null);
for (let bad in ['', '0.0.0.0', '::', '::ffff:127.0.0.1', 'ff02::1', 'fe80::1', '224.0.0.1',
	'255.255.255.255', '1.2.3.4/32', '127.0.0.1:514', '1::2::3', 'example.com', '1.1.1.1;echo', '1.2.3.4\nx'])
	check('bad destination ' + bad, !!log.validate({ enabled: true, server: bad }).error);
for (let bad in [{ port: 0 }, { port: 65536 }, { port: '0x200' }, { port: '12.1' },
	{ interval_ms: 0 }, { format: 'tcp' }, { source: [] }, { source: ['oops'] },
	{ facility: 'local8' }, { severity: 'bad' }, { hostname: 'bad\nrouter' }])
	check('reject ' + sprintf('%J', bad), !!log.validate({ ...cfg, ...bad }).error);
let line = '102\t1700000200\t6\t17\t2001:db8::12\t51234\t2001:db8::30\t443\taa:bb:cc:dd:ee:50\t-1\tquic_sni\t7\tcat_04002\tBilibili\tdomain.example\t1280\n';
let ev = log.decode(line);
check('decode IPv6', ev && ev.seq == 102 && ev.cos == -1);
let blocked = log.decode(replace(line, '\t-1\t', '\t-2\t'));
check('DPI_COS_BLOCK is a valid audit record', blocked && blocked.cos === -2);
for (let cos in [-3, -1.5, 8])
	check('reject invalid CoS ' + cos, !log.decode(replace(line, '\t-1\t', '\t' + cos + '\t')));
for (let cos in [0, 7])
	check('accept priority ' + cos, log.decode(replace(line, '\t-1\t', '\t' + cos + '\t'))?.cos === cos);
check('RFC3164 keeps the block marker',
	index(log.message({ ...cfg, format: 'rfc3164' }, 'router', blocked), 'cos=-2 ') >= 0);
check('incomplete row', !log.decode('1\t3'));
check('invalid address', !log.decode(replace(line, '2001:db8::12', 'no-ip')));
check('unknown source', !log.decode(replace(line, 'quic_sni', 'other')));
let msg = log.message(cfg, 'router', ev);
check('RFC5424', index(msg, '<174>1 2023-11-14T22:16:40Z router rtl9617c-audit - DPI - ') == 0);
let obj = json(substr(msg, index(msg, '{')));
check('category and byte semantics', obj.category == 'video_live' && obj.bytes_at_event == 1280 && !exists(obj, 'bytes'));
for (let key in ['mac', 'src', 'dst', 'device', 'host']) check('private by default: ' + key, !exists(obj, key));
for (let k in log.PRIVACY) cfg[k] = true;
let names = { 'aa:bb:cc:dd:ee:50': 'test\r\n"TV"' };
msg = log.message(cfg, 'router', ev, names);
obj = json(substr(msg, index(msg, '{')));
check('escaping', index(msg, '\n') < 0 && obj.device == 'test "TV"');
check('optional fields', obj.host == 'domain.example' && obj.src == ev.src && obj.dst == ev.dst && obj.mac == ev.mac);
names[ev.mac] = sprintf('%1500s', 'X');
msg = log.message(cfg, 'router', ev, names);
check('bounded valid JSON', length(msg) <= 1024 && json(substr(msg, index(msg, '{'))).truncated);
cfg.format = 'rfc3164';
cfg.facility = 'local0';
cfg.severity = 'warning';
msg = log.message(cfg, 'router', ev, names);
check('RFC3164 priority and cap', index(msg, '<132>') == 0 && length(msg) <= 1024 && index(msg, 'seq=102') > 0);
check('test does not include events', index(log.message(cfg, 'router', null), 'domain.example') < 0);

let path = ARGV[0];
if (!path) die('Expected path in a temporary directory\n');
writefile(path, '');
check('empty at start', log.read_delta(path, null).last === 0);
check('clear retains cursor', log.read_delta(path, 123).last == 123);
writefile(path, line + replace(line, '102\t', '101\t') + replace(line, '102\t', '100\t') + 'malformed\n');
check('tail only', length(log.read_delta(path, null).rows) == 0);
let d = log.read_delta(path, 101);
check('early stop before malformed history', d.last == 102 && length(d.rows) == 1 && d.malformed == 0);
d = log.read_delta(path, 96);
check('counts sequence gap', d.missed == 3 && length(d.rows) == 3 && d.malformed == 1);
check('restart after sequence rollback', log.read_delta(path, 120).last == 102);
let lines = [];
for (let i = 4096; i; i--) push(lines, replace(line, '102\t', i + '\t'));
writefile(path, join('', lines));
check('full ring', length(log.read_delta(path, 0).rows) == 4096);
check('no changes', length(log.read_delta(path, 4096).rows) == 0);
check('incremental read', length(log.read_delta(path, 4095).rows) == 1);
unlink(path);
check('missing ring', log.read_delta(path, 1) == null);
print('test_syslog: ' + checks + ' passed\n');
