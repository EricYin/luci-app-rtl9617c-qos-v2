#!/usr/bin/ucode
// SPDX-License-Identifier: GPL-2.0-or-later
'use strict';

import { readfile } from 'fs';
import * as q from 'rtl9617c.qos_v2';

let passed = 0, failed = 0;

function assert_eq(name, actual, expected) {
	if (actual === expected) {
		passed++;
	} else {
		failed++;
		warn(`FAIL [${name}]: expected ${sprintf('%J', expected)}, got ${sprintf('%J', actual)}\n`);
	}
}

function assert_true(name, cond) {
	if (cond) {
		passed++;
	} else {
		failed++;
		warn(`FAIL [${name}]: condition false\n`);
	}
}

/* 1. IPv6 dynamic prefix suffix mask & standard IP validation */
let v6s = q.normalize_ip_v2('::1234/::ffff:ffff:ffff:ffff');
assert_true('ipv6_suffix_valid', v6s != null && v6s.family == 'ip6' && v6s.value == '::1234' && v6s.mask == '::ffff:ffff:ffff:ffff');
assert_eq('ipv6_suffix_invalid', q.normalize_ip_v2('::1234/notamask'), null);
let v4s = q.normalize_ip_v2('192.168.2.88/32');
assert_true('ipv4_cidr_valid', v4s != null && v4s.family == 'ip' && v4s.value == '192.168.2.88/32');

/* 2. Port exclusion syntax (!=80,443 & !80) */
let p_excl = q.format_port_expr_v2('!=80,443');
assert_true('port_excl_valid', p_excl != null && p_excl.negate == true && p_excl.expr == '{ 80, 443 }');
let p_excl2 = q.format_port_expr_v2('!53');
assert_true('port_excl_single', p_excl2 != null && p_excl2.negate == true && p_excl2.expr == '53');
let p_inc = q.format_port_expr_v2('3074,27015-27050');
assert_true('port_incl_range', p_inc != null && p_inc.negate == false && p_inc.expr == '{ 3074, 27015-27050 }');
assert_eq('port_invalid', q.format_port_expr_v2('!=99999'), null);

/* 3. OpenAppFilter (feature.cfg) parser & transactional DPI compiler */
let oaf_sample = join('\n', [
	'# class Mobile Games @Q6',
	'20001:HonorOfKings:[udp:10000-10150:::00:33|01:66],[tcp:443::sg.pvp.qq.com:] @Q6',
	'22001:Douyin:[tcp:443:/video:douyinvod.com:] @Q4',
	'29001:Thunder:[tcp:3076-3080:::] @cos=0'
]);
let oaf = q.parse_oaf_config(oaf_sample, 5);
assert_eq('oaf_warnings_zero', length(oaf.warnings), 0);
assert_eq('oaf_doms_count', length(oaf.doms), 2);
assert_eq('oaf_sigs_count', length(oaf.sigs), 3);
assert_eq('oaf_byte_sig_cos', oaf.sigs[0].cos, 6);
assert_eq('oaf_byte_sig_bytes', oaf.sigs[0].bytes, '00:33|01:66');
assert_eq('oaf_uri_hex', oaf.sigs[1].lit_hex, '2f766964656f');
assert_eq('oaf_thunder_cos', oaf.sigs[2].cos, 0);

let dpi_pay = q.build_dpi_rules_payload(true, [], null, oaf_sample, ['192.168.2.88', '2408:8207::1/128']);
assert_true('dpi_begin', index(dpi_pay.payload, 'begin\n') == 0);
assert_true('dpi_commit', index(dpi_pay.payload, '\ncommit\n') > 0);
assert_eq('dpi_dom_count', dpi_pay.dom_count, 2);
assert_eq('dpi_sig_count', dpi_pay.sig_count, 3);
assert_eq('dpi_exempt_count', dpi_pay.exempt_count, 2);
assert_true('dpi_has_sni_dom', index(dpi_pay.payload, 'dom 6 oaf_20001 HonorOfKings sg.pvp.qq.com') >= 0);
assert_true('dpi_has_byte_sig', index(dpi_pay.payload, 'sig 6 oaf_20001 HonorOfKings 17 10000 10150 0 0 00:33|01:66 -') >= 0);

/* 4. v2 nftables generator (DSCP scrub, manual pin, console boost, IPv6 suffix, DPI sync, pure ACK, web jhash) */
let nft = q.build_nft_rules_v2(
	true,
	[{ '.name': 'v6_game', enabled: '1', cos: '6', src_ip: '::1234/::ffff:ffff:ffff:ffff', proto: 'udp', dst_port: '!=80,443' }],
	{ enabled: '1', dscp_scrub_wan: '1', pure_ack_boost: '1', pure_ack_cos: '6', web_jhash: '1', small_pkt_prio: '1', default_cos: '2' },
	[], null, { enabled: '1' },
	[{ '.name': 'ps5', enabled: '1', ip: '192.168.2.88', cos: '6' }]
);
assert_eq('nft_warnings_zero', length(nft.warnings), 0);
assert_true('nft_dscp_scrub', index(nft.content, 'ip dscp set 0') >= 0);
assert_true('nft_manual_q6', index(nft.content, 'ct mark & 0x1f000000 == 0x1e000000') >= 0);
assert_true('nft_console_excl', index(nft.content, 'udp dport != { 80, 443 }') >= 0);
assert_true('nft_ipv6_suffix', index(nft.content, 'ip6 saddr & ::ffff:ffff:ffff:ffff == ::1234') >= 0);
assert_true('nft_dpi_q0', index(nft.content, 'ct mark & 0x0f000000 == 0x08000000') >= 0);
assert_true('nft_pure_ack', index(nft.content, 'tcp flags & (fin | syn | rst | psh | ack) == ack meta length <= 80') >= 0);
assert_true('nft_web_jhash', index(nft.content, 'jhash ip saddr . ip daddr . tcp sport . tcp dport mod 3') >= 0);

/* 5. Conntrack + DPI + MAC merger */
let dpi_fl = q.parse_dpi_flows('4\t6\t192.168.2.129\t51234\t1.2.3.4\t443\t4\ttls_sni\toaf_22001\tDouyin_Video\tdouyinvod.com\t12\t15000\t120\t0x11\t3\n');
let ct_raw = 'ipv4     2 tcp      6 432000 ESTABLISHED src=192.168.2.129 dst=1.2.3.4 sport=51234 dport=443 packets=120 bytes=9000 src=1.2.3.4 dst=192.168.2.129 sport=443 dport=51234 packets=240 bytes=340000 [ASSURED] [OFFLOAD] mark=2348810240 zone=0 use=2\n';
let merged = q.parse_conntrack_lines(ct_raw, dpi_fl.by_key, { '192.168.2.129': 'aa:bb:cc:dd:ee:ff' }, 50);
assert_eq('ct_merged_len', length(merged), 1);
assert_eq('ct_merged_cos', merged[0].cos, 4);
assert_eq('ct_merged_offloaded', merged[0].offloaded, true);
assert_eq('ct_merged_host', merged[0].host, 'douyinvod.com');
assert_eq('ct_merged_app', merged[0].app_name, 'Douyin_Video');
assert_eq('ct_merged_mac', merged[0].mac, 'aa:bb:cc:dd:ee:ff');
assert_eq('ct_merged_bytes', merged[0].bytes_total, 349000);

/* 6. Silicon parity checks (WRED descending curves, DoS syn1024 guard, Host Policing diff) */
let wred_cmds = q.build_wred_commands(true, { wred_enabled: '1', wred_profile: '1', wred_ecn: '1' });
assert_true('wred_ctrl_ecn', index(join('\n', wred_cmds), 'wred-ctrl 1 1') >= 0);
let dos_plan = q.build_dos_plan(true, { dos_enabled: '1' });
assert_true('dos_syn1024_safe_off', index(join('\n', dos_plan.dos_cmds), 'type syn1024 off') >= 0);
let hp_cmds = q.diff_hostpol_commands([], { 'aa:bb:cc:dd:ee:01': { mac: 'aa:bb:cc:dd:ee:01', ingress_kbps: 10000, egress_kbps: 50000 } }, [{ mac: 'aa:bb:cc:dd:ee:01', ingress_kbps: 10000, egress_kbps: 50000 }]);
assert_eq('hostpol_add_cmd', hp_cmds[0], 'add aa:bb:cc:dd:ee:01 10000 50000');

/* 7. App Signature Catalog CRUD, batch import, and UTF-8 Chinese DPI app_name preservation */
let cat_sample = {
	version: 'test-v2',
	source: 'Test',
	categories: [{ id: 'mobile_game', name: 'Mobile Games', default_cos: 6, desc: '', count: 1 }],
	apps: [{ id: '12019', name: '王者荣耀', cat: 'mobile_game', domains: ['pvp.qq.com'], tcp: ['31003'], udp: ['17005'] }],
	by_id: { '12019': { id: '12019', name: '王者荣耀', cat: 'mobile_game', domains: ['pvp.qq.com'], tcp: ['31003'], udp: ['17005'] } },
	by_cat: { 'mobile_game': [{ id: '12019', name: '王者荣耀', cat: 'mobile_game', domains: ['pvp.qq.com'], tcp: ['31003'], udp: ['17005'] }] }
};
let dpi_cn = q.build_dpi_rules_payload(true, [{ enabled: '1', match_type: 'category', category: 'mobile_game', cos: '6' }], cat_sample, '', []);
assert_true('dpi_utf8_cn_name', index(dpi_cn.payload, 'dom 6 cat_12019 王者荣耀 pvp.qq.com') >= 0);

let imp_res = q.parse_batch_import('voice_meeting | 测试会议 | meet.test.cn;rtc.test.cn | 8801 | 8801-8810\n', { format: 'auto', mode: 'merge' }, cat_sample);
assert_true('catalog_batch_import_ok', imp_res.ok === true && imp_res.added == 1 && imp_res.total_apps == 2);
let up_res = q.upsert_catalog_app(imp_res.catalog_doc, { id: 'c_custom1', name: '自定义应用', cat: 'custom', domains: 'DOMAIN-SUFFIX,app.example.cn\n*.cdn.example.cn', tcp: '443', udp: '' }, '');
assert_true('catalog_upsert_ok', up_res.ok === true && length(up_res.catalog_doc.apps) == 3);
let del_res = q.delete_catalog_app(up_res.catalog_doc, 'c_custom1');
assert_true('catalog_delete_ok', del_res.ok === true && length(del_res.catalog_doc.apps) == 2);

print(`test_qos_v2: ${passed} passed, ${failed} failed\n`);
exit(failed > 0 ? 1 : 0);
