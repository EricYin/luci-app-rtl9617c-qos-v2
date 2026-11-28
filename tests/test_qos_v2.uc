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

/* 8. Fast domain normalizer, te_flow prefix parser, and WRED idempotency matcher */
assert_eq('dom_basic', q.normalize_domain('GAME.SteamPowered.COM.'), 'game.steampowered.com');
assert_eq('dom_clash', q.normalize_domain('DOMAIN-SUFFIX,*.pvp.qq.com'), 'pvp.qq.com');
assert_eq('dom_url', q.normalize_domain('https://api.example.com:8443/v1'), 'api.example.com');
assert_eq('dom_short', q.normalize_domain('a.b'), 'a.b');
assert_eq('dom_bad_dash', q.normalize_domain('-bad.example.com'), null);
assert_eq('dom_bad_dash2', q.normalize_domain('bad-.example.com'), null);
assert_eq('dom_bad_dots', q.normalize_domain('a..b.com'), null);
assert_eq('dom_bad_char', q.normalize_domain('bad_host.example.com'), null);
assert_eq('dom_ok_63', q.normalize_domain('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.com'), 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.com');
assert_eq('dom_bad_64', q.normalize_domain('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.com'), null);

let tf_lines = [
	'te_flow: dev=4f4300000.ethernet',
	'group64_ready=1 group_cfg_depth=0',
	'flow_slots=97/256 group_slots=1/64',
	'pie_wred_port_en= ffffffff ffffffff ffffffff ffffffff',
	'l3_glb_ctrl=0x0000000c (wred_en=1 ecn=0)',
	'wred_ctrl=0x00000120 (fast_decay=0 weight=2 sel_worst=1 mark_ecn=0 arb_ecn=0)',
	'te_pm: pkts=100 pol_drop=1 tail_drop=2 wred_y_drop=3 wred_g_drop=4 ce_mark=5',
	'flow[5] cir=10000kbps pir=20000kbps cbs=2048 pbs=4095',
	'flow[160] cir=32768523kbps pir=32768523kbps cbs=4095 pbs=4095',
	'group[2] cir=5000kbps pir=10000kbps cbs=1024 pbs=2048'
];
for (let qid = 0; qid < 64; qid++) {
	let off = (qid < 16) ? 0 : ((qid < 24) ? 3 : 6);
	let b = off + 2;
	let p = off + 1;
	push(tf_lines, `wred-sel[${qid}] 00000000 00000000 fields=${b},${b},${p},${p},${p},0,0,0`);
}
push(tf_lines, 'dos_enabled=1 dos_flood_l3=12 dos_flood_l2=3');
let tf_parsed = q.parse_te_flow(join('\n', tf_lines));
assert_eq('tf_flow_slots', tf_parsed.flow_slots_used, 1);
assert_eq('tf_flow_len', length(tf_parsed.flow_policers), 1);
assert_eq('tf_group_len', length(tf_parsed.group_policers), 1);
assert_eq('tf_wred_len', length(tf_parsed.wred_queues), 64);
assert_eq('tf_dos_en', tf_parsed.dos_enabled, true);
assert_eq('wred_match_yes', q.wred_matches_live(tf_parsed, true, { wred_enabled: '1', wred_profile: '1', wred_ecn: '0' }), true);
assert_eq('wred_match_no_prof', q.wred_matches_live(tf_parsed, true, { wred_enabled: '1', wred_profile: '2', wred_ecn: '0' }), false);
assert_eq('wred_match_no_ecn', q.wred_matches_live(tf_parsed, true, { wred_enabled: '1', wred_profile: '1', wred_ecn: '1' }), false);
assert_eq('wred_match_no_off', q.wred_matches_live(tf_parsed, false, { wred_enabled: '1' }), false);

/* 9. Rule Hit Drill-Down parsers & builder (all 6 rule kinds + OAF overlap + port match) */
let nft_set_raw = '{"nftables":[{"set":{"name":"rtl9617c_qos_v2_app_c4_v4","elem":[{"elem":{"val":"111.63.135.42","expires":43100}},{"elem":{"val":"36.152.44.95","expires":1200}}]}}]}';
let set_p = q.parse_nft_set_elements(nft_set_raw, 10);
assert_eq('set_elem_total', set_p.total, 2);
assert_eq('set_elem_top_ip', set_p.items[0].ip, '111.63.135.42');
assert_eq('set_elem_top_exp', set_p.items[0].expires, 43100);

let nft_chain_raw = join('\n', [
	'table inet fw4 {',
	'\tchain rtl9617c_qos_v2_mangle {',
	'\t\tip daddr @rtl9617c_qos_v2_app_c4_v4 ct mark set ct mark | 0x80000000 counter packets 15 bytes 12000 meta priority set 0:4 return comment "rtl9617c-qos-v2:__app_dom_c4"',
	'\t\tct mark & 0x0f000000 == 0x0c000000 counter packets 42 bytes 88000 meta priority set 0:4 return comment "rtl9617c-qos-v2:__dpi_q4"',
	'\t\tudp dport { 17005, 10000-10150 } ct mark set ct mark | 0x80000000 counter packets 99 bytes 45000 meta priority set 0:6 return comment "rtl9617c-qos-v2:__app_cfg_mg"',
	'\t\tip saddr 192.168.2.88 udp dport != { 80, 443 } ct mark set ct mark | 0x80000000 counter packets 34 bytes 11000 meta priority set 0:6 return comment "rtl9617c-qos-v2:__console_ps5"',
	'\t\ttcp dport 22 ct mark set ct mark | 0x80000000 counter packets 21 bytes 3200 meta priority set 0:5 return comment "rtl9617c-qos-v2:cfg_ssh"',
	'\t}',
	'}'
]);
let nft_det = q.parse_nft_mangle_rules_detail(nft_chain_raw);
assert_eq('nft_det_dom_c4_cnt', length(nft_det['__app_dom_c4'] || []), 1);
assert_eq('nft_det_dom_c4_pkts', nft_det['__app_dom_c4'][0].packets, 15);
assert_eq('nft_det_app_mg_pkts', nft_det['__app_cfg_mg'][0].packets, 99);

let drill_cat = {
	categories: [
		{ id: 'video_live', name: 'Video & Live', default_cos: 4, desc: '', count: 2 },
		{ id: 'mobile_game', name: 'Mobile Games', default_cos: 6, desc: '', count: 1 }
	],
	apps: [
		{ id: '04001', name: '抖音', cat: 'video_live', domains: ['douyinvod.com', 'byteimg.com'], tcp: [], udp: [] },
		{ id: '04002', name: '哔哩哔哩', cat: 'video_live', domains: ['bilibili.com'], tcp: [], udp: [] },
		{ id: '12019', name: '王者荣耀', cat: 'mobile_game', domains: ['pvp.qq.com'], tcp: ['31003'], udp: ['17005'] }
	],
	by_id: {
		'04001': { id: '04001', name: '抖音', cat: 'video_live', domains: ['douyinvod.com', 'byteimg.com'], tcp: [], udp: [] },
		'04002': { id: '04002', name: '哔哩哔哩', cat: 'video_live', domains: ['bilibili.com'], tcp: [], udp: [] },
		'12019': { id: '12019', name: '王者荣耀', cat: 'mobile_game', domains: ['pvp.qq.com'], tcp: ['31003'], udp: ['17005'] }
	},
	by_cat: {
		'video_live': [
			{ id: '04001', name: '抖音', cat: 'video_live', domains: ['douyinvod.com', 'byteimg.com'], tcp: [], udp: [] },
			{ id: '04002', name: '哔哩哔哩', cat: 'video_live', domains: ['bilibili.com'], tcp: [], udp: [] }
		],
		'mobile_game': [
			{ id: '12019', name: '王者荣耀', cat: 'mobile_game', domains: ['pvp.qq.com'], tcp: ['31003'], udp: ['17005'] }
		]
	}
};
let drill_dpi_apps = [
	{ app_id: 'oaf_22001', app_name: 'Douyin', cos: 4, source: 'tls_sni', hits: 35, bytes: 27908 },
	{ app_id: 'cat_04001', app_name: '抖音', cos: 4, source: 'tls_sni', hits: 32, bytes: 34648 },
	{ app_id: 'oaf_29001', app_name: 'Thunder', cos: 0, source: 'oaf_bytes', hits: 2, bytes: 900 }
];
let drill_dpi_flows = q.parse_dpi_flows(join('\n', [
	'4\t6\t192.168.2.129\t51234\t111.63.135.42\t443\t4\ttls_sni\toaf_22001\tDouyin\tv13.douyinvod.com\t12\t15000\t120\t0x11\t3',
	'4\t6\t192.168.2.129\t51235\t111.63.135.43\t443\t4\ttls_sni\tcat_04001\t抖音\tp3.byteimg.com\t20\t22000\t140\t0x11\t5',
	'4\t17\t192.168.2.88\t40001\t8.8.8.8\t17005\t6\tnone\t-\t-\t-\t50\t40000\t200\t0x01\t1',
	'4\t6\t192.168.2.10\t55555\t1.1.1.1\t22\t5\tnone\t-\t-\t-\t10\t2000\t10\t0x01\t2',
	'4\t17\t192.168.2.20\t60000\t5.5.5.5\t6881\t0\tbt_dpi\t-\t-\t-\t80\t90000\t50\t0x03\t4'
]));
let drill_ct = [
	{ family: 4, proto: 'udp', proto_num: 17, src: '192.168.2.88', sport: 40001, dst: '8.8.8.8', dport: 17005, mac: 'aa:bb:cc:dd:ee:88', cos: 6, source: 'none', app_id: '', app_name: '', host: '', pkts_total: 50, bytes_total: 40000, offloaded: true, bt: false, manual: false },
	{ family: 4, proto: 'tcp', proto_num: 6, src: '192.168.2.10', sport: 55555, dst: '1.1.1.1', dport: 22, mac: 'aa:bb:cc:dd:ee:10', cos: 5, source: 'none', app_id: '', app_name: '', host: '', pkts_total: 10, bytes_total: 2000, offloaded: false, bt: false, manual: false }
];
let drill_ctx = {
	dpi_status: { bt_hits: 3, bt_cos: 0, elephant_hits: 1, elephant_cos: 1, pps_guard_hits: 0, pps_guard_cos: 2, manual_overrides: 0 },
	dpi_apps: drill_dpi_apps,
	dpi_flows: drill_dpi_flows,
	ct_flows: drill_ct,
	ip_to_mac: { '192.168.2.129': 'aa:bb:cc:dd:ee:29' },
	nft_by_key: nft_det,
	catalog: drill_cat,
	oaf_parsed: oaf
};

/* 9a. app_dom Q4 */
let d_dom = q.build_rule_hits_detail({ kind: 'app_dom', id: '4', cos: 4 }, { ...drill_ctx, set_elems: { v4: set_p.items, v6: [], v4_total: 2, v6_total: 0 } });
assert_eq('drill_dom_ok', d_dom.ok, true);
assert_eq('drill_dom_dpi_hits', d_dom.summary.dpi_hits, 67);
assert_eq('drill_dom_nft_pkts', d_dom.summary.nft_packets, 57);
assert_eq('drill_dom_set_ip_active', d_dom.set_elems.v4[0].flows, 1);

/* 9b. app_rule category (video_live): detects cat_04001 AND overlapping OAF oaf_22001 */
let d_cat = q.build_rule_hits_detail({ kind: 'app_rule', id: 'cfg_vl', cos: 4 }, { ...drill_ctx, section: { '.name': 'cfg_vl', match_type: 'category', category: 'video_live', cos: '4' } });
assert_eq('drill_cat_ok', d_cat.ok, true);
assert_eq('drill_cat_apps_hit', d_cat.summary.dpi_apps_hit, 2);
assert_eq('drill_cat_dpi_hits', d_cat.summary.dpi_hits, 67);
assert_eq('drill_cat_oaf_overlap', d_cat.matched_apps[0].origin, 'oaf_overlap');
assert_eq('drill_cat_flows', d_cat.summary.flows_total, 2);

/* 9c. app_rule category (mobile_game): detects port-matched UDP/17005 flow */
let d_mg = q.build_rule_hits_detail({ kind: 'app_rule', id: 'cfg_mg', cos: 6 }, { ...drill_ctx, section: { '.name': 'cfg_mg', match_type: 'category', category: 'mobile_game', cos: '6' } });
assert_eq('drill_mg_ok', d_mg.ok, true);
assert_eq('drill_mg_port_apps', d_mg.summary.dpi_apps_hit, 1);
assert_eq('drill_mg_port_flows', d_mg.matched_apps[0].port_flows, 1);
assert_eq('drill_mg_nft_pkts', d_mg.summary.nft_packets, 99);

/* 9d. oaf */
let d_oaf = q.build_rule_hits_detail({ kind: 'oaf', id: 'oaf', cos: -1 }, drill_ctx);
assert_eq('drill_oaf_ok', d_oaf.ok, true);
assert_eq('drill_oaf_hits', d_oaf.summary.dpi_hits, 37);
assert_eq('drill_oaf_apps_hit', d_oaf.summary.dpi_apps_hit, 2);

/* 9e. dpi_dynamic */
let d_dyn = q.build_rule_hits_detail({ kind: 'dpi_dynamic', id: 'dpi_dynamic', cos: -1 }, drill_ctx);
assert_eq('drill_dyn_ok', d_dyn.ok, true);
assert_eq('drill_dyn_hits', d_dyn.summary.dpi_hits, 4);
assert_eq('drill_dyn_apps_hit', d_dyn.summary.dpi_apps_hit, 2);
assert_eq('drill_dyn_flows', d_dyn.summary.flows_total, 1);

/* 9f. console & classify */
let d_con = q.build_rule_hits_detail({ kind: 'console', id: 'ps5', cos: 6 }, { ...drill_ctx, section: { '.name': 'ps5', name: 'PS5', ip: '192.168.2.88', cos: '6', exclude_ports: '!=80,443' } });
assert_eq('drill_con_ok', d_con.ok, true);
assert_eq('drill_con_flows', d_con.summary.flows_total, 1);
assert_eq('drill_con_nft_pkts', d_con.summary.nft_packets, 34);

let d_cls = q.build_rule_hits_detail({ kind: 'classify', id: 'cfg_ssh', cos: 5 }, { ...drill_ctx, section: { '.name': 'cfg_ssh', name: 'SSH', proto: 'tcp', dst_port: '22', cos: '5' } });
assert_eq('drill_cls_ok', d_cls.ok, true);
assert_eq('drill_cls_flows', d_cls.summary.flows_total, 1);
assert_eq('drill_cls_nft_pkts', d_cls.summary.nft_packets, 21);

print(`test_qos_v2: ${passed} passed, ${failed} failed\n`);
exit(failed > 0 ? 1 : 0);
