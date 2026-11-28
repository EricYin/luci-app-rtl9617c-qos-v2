// SPDX-License-Identifier: GPL-2.0-or-later
'use strict';

import { readfile, stat } from 'fs';
import * as hw from 'rtl9617c.qos_v2_hw';

/* Re-export full RTL9617C silicon primitives for 100% hardware parity with v1. */
export const HOSTPOL_MAX_ENTRIES = hw.HOSTPOL_MAX_ENTRIES;
export const HOSTPOL_MAX_VMETERS = hw.HOSTPOL_MAX_VMETERS;
export const HOSTPOL_RATE_MAX_KBPS = hw.HOSTPOL_RATE_MAX_KBPS;
export const TBF_MIN_BURST = hw.TBF_MIN_BURST;
export const TBF_MAX_BURST = hw.TBF_MAX_BURST;
export const TBF_DEFAULT_BURST = hw.TBF_DEFAULT_BURST;
export const VOQ_COUNT = hw.VOQ_COUNT;
export const COS_MAX = hw.COS_MAX;
export const L3TE_POL_BURST_MAX = hw.L3TE_POL_BURST_MAX;
export const L3TE_FLOW_SLOTS_MAX = hw.L3TE_FLOW_SLOTS_MAX;
export const L3TE_GROUP_SLOTS_MAX = hw.L3TE_GROUP_SLOTS_MAX;
export const DOS_TYPES = hw.DOS_TYPES;
export const DOS_DEFAULT_ICMP_TH = hw.DOS_DEFAULT_ICMP_TH;
export const DOS_DEFAULT_FIN_TH = hw.DOS_DEFAULT_FIN_TH;
export const DOS_DEFAULT_SYN_TH = hw.DOS_DEFAULT_SYN_TH;
export const DOS_DEFAULT_PORT_MASK = hw.DOS_DEFAULT_PORT_MASK;
export const DSCP_MAP = hw.DSCP_MAP;
export const DEFAULT_APP_CATEGORIES = hw.DEFAULT_APP_CATEGORIES;

export const NFT_INCLUDE_PATH = '/etc/nftables.d/90-rtl9617c-qos-v2.nft';
export const APP_CATALOG_PATH = '/usr/share/rtl9617c-qos-v2/app_signatures.json';
export const APP_CATALOG_CUSTOM_PATH = '/etc/rtl9617c-qos-v2/app_signatures.json';
export const OAF_DEFAULT_PATH = '/usr/share/rtl9617c-qos-v2/custom_oaf.cfg';
export const OAF_CUSTOM_PATH = '/etc/rtl9617c-qos-v2/custom_oaf.cfg';
export const AUTORATE_STATE_PATH = '/tmp/rtl9617c-qos-v2-autorate.json';

/* Conntrack mark upper-byte bit definitions matching kmod/rtl9617c-dpi.h */
export const DPI_MARK_MASK      = 0xff000000;
export const DPI_MARK_DONE      = 0x80000000;
export const DPI_MARK_BT        = 0x40000000;
export const DPI_MARK_EXEMPT    = 0x20000000;
export const DPI_MARK_MANUAL    = 0x10000000;
export const DPI_MARK_COS_VALID = 0x08000000;
export const DPI_MARK_COS_SHIFT = 24;
export const DPI_MARK_COS_MASK  = 0x07000000;

export const QUEUE_ROLES = [
	{ cos: 7, tag: 'Q7', name: 'Control / DNS / ICMP', desc: 'DNS, SSH, ICMP, critical control plane' },
	{ cos: 6, tag: 'Q6', name: 'Games / Voice / ACK', desc: 'Console/PC/mobile gaming, VoIP, pure TCP ACK' },
	{ cos: 5, tag: 'Q5', name: 'Interactive / Remote', desc: 'Meetings, remote desktop, IM, finance' },
	{ cos: 4, tag: 'Q4', name: 'Video / Web Fast', desc: 'Streaming video, live media, Web lane A' },
	{ cos: 3, tag: 'Q3', name: 'Web Balanced', desc: 'General HTTPS/QUIC, Web lane B' },
	{ cos: 2, tag: 'Q2', name: 'Default / Normal', desc: 'Default unclassified flows, Web lane C' },
	{ cos: 1, tag: 'Q1', name: 'Elephant / CDN Bulk', desc: 'Auto-demoted large transfers & game patches' },
	{ cos: 0, tag: 'Q0', name: 'BT / P2P / Scavenger', desc: 'BitTorrent, DHT, uTP, Xunlei, background bulk' }
];

/*
 * 8-VoQ Hardware Weight Presets (applied via tc ets onto L2TE/PUC).
 * Higher VoQ = higher priority (VoQ 7 = highest, VoQ 0 = lowest).
 */
export const QUEUE_PRESETS = {
	smart_default: {
		id: 'smart_default',
		name: 'Smart Default',
		strict_bands: 2,
		quanta: { '5': 10000, '4': 6000, '3': 4000, '2': 3000, '1': 1200, '0': 500 }
	},
	esports: {
		id: 'esports',
		name: 'Esports Ultra-Low Latency',
		strict_bands: 3,
		quanta: { '4': 6000, '3': 4000, '2': 2500, '1': 800, '0': 300 }
	},
	media_priority: {
		id: 'media_priority',
		name: 'Media Priority',
		strict_bands: 1,
		quanta: { '6': 8000, '5': 7000, '4': 6500, '3': 4500, '2': 2500, '1': 1000, '0': 400 }
	},
	fair_all: {
		id: 'fair_all',
		name: 'Fair All-Queue',
		strict_bands: 0,
		quanta: { '7': 6000, '6': 5000, '5': 4500, '4': 4000, '3': 3500, '2': 2500, '1': 1500, '0': 800 }
	}
};

export const te_dir = hw.te_dir;
export const te_file = hw.te_file;
export const sys_net_dir = hw.sys_net_dir;
export const is_truthy = hw.is_truthy;
export const parse_uint = hw.parse_uint;
export const normalize_mac = hw.normalize_mac;
export const valid_netdev_name = hw.valid_netdev_name;
export const discover_ni_ports = hw.discover_ni_ports;
export const normalize_ip = hw.normalize_ip;
export const format_port_expr = hw.format_port_expr;
export const parse_dscp = hw.parse_dscp;
export const parse_hostpol = hw.parse_hostpol;
export const parse_te_flow = hw.parse_te_flow;
export const parse_dos = hw.parse_dos;
export const build_host_desired = hw.build_host_desired;
export const diff_hostpol_commands = hw.diff_hostpol_commands;
export const normalize_domain = hw.normalize_domain;
export const normalize_port_list = hw.normalize_port_list;
export const load_app_catalog = hw.load_app_catalog;
export const app_catalog_custom_path = hw.app_catalog_custom_path;
export const upsert_catalog_app = hw.upsert_catalog_app;
export const delete_catalog_app = hw.delete_catalog_app;
export const parse_batch_import = hw.parse_batch_import;
export const build_port_tc_plan = hw.build_port_tc_plan;
export const parse_mirror = hw.parse_mirror;
export const build_dos_plan = hw.build_dos_plan;
export const diff_policer_commands = hw.diff_policer_commands;
export const build_wred_commands = hw.build_wred_commands;
export const wred_matches_live = hw.wred_matches_live;
export const build_mirror_commands = hw.build_mirror_commands;
export const parse_tunnel = hw.parse_tunnel;

export function dpi_proc_dir() {
	return getenv('RTL9617C_DPI_PROC') || '/proc/rtl9617c_dpi';
};

export function dpi_proc_file(name) {
	return dpi_proc_dir() + '/' + name;
};

export function oaf_custom_path() {
	return getenv('RTL9617C_OAF_CUSTOM') || OAF_CUSTOM_PATH;
};

export function oaf_default_path() {
	return getenv('RTL9617C_OAF_DEFAULT') || OAF_DEFAULT_PATH;
};

export function load_oaf_text() {
	let custom_p = oaf_custom_path();
	let st = stat(custom_p);
	if (st != null && st.size > 0) {
		let txt = readfile(custom_p);
		if (txt != null)
			return { text: txt, custom: true, path: custom_p };
	}
	let def_p = oaf_default_path();
	let txt = readfile(def_p) || '';
	return { text: txt, custom: false, path: def_p };
};

function sanitize_comment(text) {
	let raw = '' + (text ?? '');
	let clean = replace(raw, /[^a-zA-Z0-9_.:-]/g, '_');
	return substr(clean != '' ? clean : 'rule', 0, 48);
}

function sanitize_token(text, max_len) {
	let raw = trim('' + (text ?? ''));
	let clean = replace(raw, /[^a-zA-Z0-9._-]/g, '_');
	if (clean == '')
		clean = 'app';
	return substr(clean, 0, max_len || 31);
}

function sanitize_app_name(text, max_bytes) {
	let lim = max_bytes || 44;
	let raw = trim('' + (text ?? ''));
	let clean = replace(raw, /[[:cntrl:][:space:]]+/g, '_');
	clean = replace(clean, /^_+|_+$/g, '');
	if (clean == '')
		return 'app';
	if (length(clean) <= lim)
		return clean;
	/* Truncate at a valid UTF-8 codepoint boundary */
	let cut = lim;
	while (cut > 0 && (ord(clean, cut) & 0xc0) == 0x80)
		cut--;
	let out = substr(clean, 0, cut);
	return out != '' ? out : 'app';
}

function is_valid_ipv6_bare(s) {
	if (!s || index(s, ':') < 0 || index(s, ':::') >= 0 || index(s, '/') >= 0)
		return false;
	let colons = split(s, '::');
	if (length(colons) > 2)
		return false;
	let groups = 0;
	for (let half in colons) {
		if (half == '')
			continue;
		let parts = split(half, ':');
		for (let g in parts) {
			if (!match(g, /^[0-9a-fA-F]{1,4}$/))
				return false;
		}
		groups += length(parts);
	}
	if (length(colons) == 1 && groups != 8)
		return false;
	if (length(colons) == 2 && groups > 7)
		return false;
	return true;
}

/**
 * Enhanced IP/CIDR/IPv6-suffix-mask normalizer.
 * Supports:
 *   - IPv4 & IPv4/CIDR (e.g. 192.168.2.50, 192.168.2.0/24)
 *   - IPv6 & IPv6/CIDR (e.g. 2408:8207::/48)
 *   - IPv6 dynamic prefix suffix mask: "::1234/::ffff:ffff:ffff:ffff"
 * Returns { family: 'ip'|'ip6', value: str, mask?: str } or null.
 */
export function normalize_ip_v2(v) {
	if (v == null)
		return null;
	let s = trim('' + v);
	if (s == '')
		return null;

	let slash = index(s, '/');
	if (slash > 0) {
		let left = trim(substr(s, 0, slash));
		let right = trim(substr(s, slash + 1));
		if (index(right, ':') >= 0) {
			if (is_valid_ipv6_bare(left) && is_valid_ipv6_bare(right))
				return { family: 'ip6', value: lc(left), mask: lc(right) };
			return null;
		}
	}

	let std = hw.normalize_ip(s);
	if (std != null)
		return std;
	return null;
};

/**
 * Enhanced port matcher supporting negation ("!=80,443" or "!80,443").
 * Returns { expr: str, negate: bool } or null.
 */
export function format_port_expr_v2(v) {
	if (v == null)
		return null;
	let raw = trim('' + v);
	if (raw == '')
		return null;
	let negate = false;
	if (substr(raw, 0, 2) == '!=') {
		negate = true;
		raw = trim(substr(raw, 2));
	} else if (substr(raw, 0, 1) == '!') {
		negate = true;
		raw = trim(substr(raw, 1));
	}
	let expr = hw.format_port_expr(raw);
	if (expr == null)
		return null;
	return { expr, negate };
};

function render_ip_match(fam, dir_kw, ip_obj) {
	if (ip_obj == null)
		return null;
	if (ip_obj.mask != null)
		return `${fam} ${dir_kw} & ${ip_obj.mask} == ${ip_obj.value}`;
	return `${fam} ${dir_kw} ${ip_obj.value}`;
}

function render_port_match(l4, dir_kw, p_obj) {
	if (p_obj == null)
		return null;
	return p_obj.negate ? `${l4} ${dir_kw} != ${p_obj.expr}` : `${l4} ${dir_kw} ${p_obj.expr}`;
}

function str_to_hex(s) {
	let out = '';
	for (let i = 0; i < length(s); i++)
		out += sprintf('%02x', ord(s, i));
	return out;
}

/**
 * Parse OpenAppFilter (feature.cfg) syntax into structured kernel DPI rules.
 * Supports:
 *   # class <name> [@Q<0..7>]
 *   <id>:<name>:[<proto>:<port_range>:<uri_lit>:<host>:<bytes>],[...] [@Q<0..7>]
 */
export function parse_oaf_config(text, default_cos) {
	let doms = [];
	let sigs = [];
	let apps = [];
	let warnings = [];
	let cur_cos = parse_uint(default_cos ?? '5', 0, COS_MAX) ?? 5;
	let cur_class = 'custom';
	let app_seen = {};

	if (text == null || trim('' + text) == '')
		return { doms, sigs, apps, warnings };

	let lines = split('' + text, /\r?\n/);
	for (let ln = 0; ln < length(lines); ln++) {
		let raw = trim(lines[ln]);
		if (raw == '')
			continue;

		if (substr(raw, 0, 1) == '#') {
			let cm = match(raw, /^#\s*class\s+(.+)$/i);
			if (cm != null) {
				let cname = trim(cm[1]);
				let qm = match(cname, /@Q([0-7])\b/i);
				if (qm != null) {
					cur_cos = +qm[1];
					cname = trim(replace(cname, /@Q[0-7]\b/i, ''));
				} else if (match(lc(cname), /game|voice|meet|call/)) {
					cur_cos = 6;
				} else if (match(lc(cname), /video|stream|live|media/)) {
					cur_cos = 4;
				} else if (match(lc(cname), /bulk|download|p2p|bt|thunder/)) {
					cur_cos = 0;
				} else {
					cur_cos = 5;
				}
				cur_class = cname != '' ? cname : 'custom';
			}
			continue;
		}

		let line_cos = cur_cos;
		let qm = match(raw, /\s*@Q([0-7])\s*$/i);
		if (qm != null) {
			line_cos = +qm[1];
			raw = trim(substr(raw, 0, length(raw) - length(qm[0])));
		} else {
			let cm2 = match(raw, /\s*@cos=([0-7])\s*$/i);
			if (cm2 != null) {
				line_cos = +cm2[1];
				raw = trim(substr(raw, 0, length(raw) - length(cm2[0])));
			}
		}

		let hdr = match(raw, /^([^:\s]+):([^:]+):(.+)$/);
		if (hdr == null) {
			push(warnings, `Line ${ln + 1}: invalid OAF rule format`);
			continue;
		}

		let aid = sanitize_token('oaf_' + hdr[1], 30);
		let aname = sanitize_app_name(hdr[2], 44);
		let rest = trim(hdr[3]);

		let block_matches = [];
		let pos = 0;
		while (pos < length(rest)) {
			let lb = index(rest, '[', pos);
			if (lb < 0)
				break;
			let rb = index(rest, ']', lb + 1);
			if (rb < 0) {
				push(warnings, `Line ${ln + 1}: unclosed '[' bracket`);
				break;
			}
			push(block_matches, substr(rest, lb + 1, rb - lb - 1));
			pos = rb + 1;
		}

		if (!length(block_matches)) {
			push(warnings, `Line ${ln + 1}: no [...] feature spec found`);
			continue;
		}

		if (!exists(app_seen, aid)) {
			app_seen[aid] = true;
			push(apps, { id: aid, name: aname, cos: line_cos, class_name: cur_class });
		}

		for (let spec in block_matches) {
			let f = split(spec, ':');
			/*
			 * OAF spec: proto:port:uri:host:bytes
			 * Note: byte_expr itself contains colons like "00:33|01:66", so join f[4..] back!
			 */
			let proto_str = lc(trim(f[0] ?? ''));
			let port_str = trim(f[1] ?? '');
			let uri_str = trim(f[2] ?? '');
			let host_str = trim(f[3] ?? '');
			let bytes_str = length(f) > 4 ? trim(join(':', slice(f, 4))) : '';
			/* Tolerate trailing empty OpenAppFilter fields like "::" */
			bytes_str = replace(bytes_str, /^:+|:+$/g, '');

			let proto_num = 0;
			if (proto_str == 'tcp')
				proto_num = 6;
			else if (proto_str == 'udp')
				proto_num = 17;
			else if (proto_str != '' && proto_str != 'any' && proto_str != '0') {
				push(warnings, `Line ${ln + 1}: unknown proto '${proto_str}'`);
				continue;
			}

			let pmin = 0, pmax = 0;
			if (port_str != '' && port_str != '0') {
				let rm = match(port_str, /^([0-9]+)-([0-9]+)$/);
				if (rm != null) {
					pmin = parse_uint(rm[1], 1, 65535) ?? 0;
					pmax = parse_uint(rm[2], 1, 65535) ?? 0;
					if (pmin == 0 || pmax == 0 || pmin > pmax) {
						push(warnings, `Line ${ln + 1}: invalid port range '${port_str}'`);
						continue;
					}
				} else {
					let p = parse_uint(port_str, 1, 65535);
					if (p == null) {
						push(warnings, `Line ${ln + 1}: invalid port '${port_str}'`);
						continue;
					}
					pmin = p;
					pmax = p;
				}
			}

			if (host_str != '') {
				for (let dtok in split(host_str, /[|,]+/)) {
					let nd = hw.normalize_domain(dtok);
					if (nd != null) {
						push(doms, {
							cos: line_cos,
							app_id: aid,
							app_name: aname,
							domain: nd
						});
					} else if (trim(dtok) != '') {
						push(warnings, `Line ${ln + 1}: invalid host '${dtok}'`);
					}
				}
			}

			let has_sig_criteria = (bytes_str != '' || uri_str != '' || (host_str == '' && pmin > 0));
			if (has_sig_criteria) {
				let byte_tok = '-';
				if (bytes_str != '') {
					let ok_b = true;
					let bparts = split(bytes_str, /[|,]+/);
					let norm_b = [];
					for (let bp in bparts) {
						let bm = match(trim(bp), /^([0-9a-fA-F]{1,3}):([0-9a-fA-F]{1,2})$/);
						if (bm == null) {
							ok_b = false;
							break;
						}
						push(norm_b, lc(bm[1]) + ':' + lc(bm[2]));
					}
					if (!ok_b || !length(norm_b)) {
						push(warnings, `Line ${ln + 1}: invalid byte offset syntax '${bytes_str}'`);
						continue;
					}
					byte_tok = join('|', slice(norm_b, 0, 8));
				}

				let lit_hex = '-';
				if (uri_str != '') {
					if (length(uri_str) > 48)
						uri_str = substr(uri_str, 0, 48);
					lit_hex = str_to_hex(uri_str);
				}

				push(sigs, {
					cos: line_cos,
					app_id: aid,
					app_name: aname,
					proto: proto_num,
					pmin,
					pmax,
					min_len: 0,
					max_len: 0,
					bytes: byte_tok,
					lit_hex
				});
			}
		}
	}

	return { doms, sigs, apps, warnings };
};

/**
 * Compile both UCI app_rules (from catalog) + custom_oaf.cfg + exempt IPs
 * into a transactional /proc/rtl9617c_dpi/rules payload.
 */
export function build_dpi_rules_payload(enabled, app_sections, catalog, oaf_text, exempt_ips) {
	let lines = ['begin'];
	let warnings = [];
	let dom_seen = {};
	let dom_count = 0;
	let sig_count = 0;
	let exempt_count = 0;

	if (!enabled) {
		push(lines, 'commit');
		return { payload: join('\n', lines) + '\n', dom_count: 0, sig_count: 0, exempt_count: 0, warnings };
	}

	/* 1. Native OAF custom rules take highest priority for domains & byte offsets */
	let oaf = parse_oaf_config(oaf_text || '', 5);
	for (let w in oaf.warnings)
		push(warnings, w);

	for (let d in oaf.doms) {
		if (dom_count >= 4000 || exists(dom_seen, d.domain))
			continue;
		dom_seen[d.domain] = true;
		push(lines, `dom ${d.cos} ${d.app_id} ${d.app_name} ${d.domain}`);
		dom_count++;
	}
	for (let s in oaf.sigs) {
		if (sig_count >= 500)
			break;
		push(lines, `sig ${s.cos} ${s.app_id} ${s.app_name} ${s.proto} ${s.pmin} ${s.pmax} ${s.min_len} ${s.max_len} ${s.bytes} ${s.lit_hex}`);
		sig_count++;
	}

	/* 2. Active UCI app_rule entries feed TLS SNI / HTTP Host kernel dictionary */
	if (catalog == null)
		catalog = hw.load_app_catalog();
	for (let sec in (app_sections || [])) {
		if (!hw.is_truthy(sec.enabled ?? '1'))
			continue;
		let cos = hw.parse_uint(sec.cos, 0, COS_MAX);
		if (cos == null)
			continue;
		let mtype = sec.match_type == 'app' ? 'app' : 'category';
		let matched = [];
		if (mtype == 'app') {
			let aid = trim('' + (sec.app_id ?? ''));
			if (aid != '' && exists(catalog.by_id, aid))
				push(matched, catalog.by_id[aid]);
		} else {
			let cid = trim('' + (sec.category ?? ''));
			if (cid != '' && exists(catalog.by_cat, cid))
				matched = catalog.by_cat[cid];
		}

		for (let app in matched) {
			let aid = sanitize_token('cat_' + app.id, 30);
			let aname = sanitize_app_name(app.name || app.id, 44);
			for (let dom in (app.domains || [])) {
				let nd = hw.normalize_domain(dom);
				if (nd == null || exists(dom_seen, nd) || dom_count >= 4000)
					continue;
				dom_seen[nd] = true;
				push(lines, `dom ${cos} ${aid} ${aname} ${nd}`);
				dom_count++;
			}
		}
	}

	/* 3. Exempt CIDRs (console game devices / explicit allowlist from bulk demotion) */
	for (let raw_ip in (exempt_ips || [])) {
		if (exempt_count >= 64)
			break;
		let n = hw.normalize_ip(raw_ip);
		if (n == null)
			continue;
		let slash = index(n.value, '/');
		let ip_part = slash >= 0 ? substr(n.value, 0, slash) : n.value;
		let pfx = slash >= 0 ? +substr(n.value, slash + 1) : (n.family == 'ip' ? 32 : 128);
		let fam_num = n.family == 'ip' ? 4 : 6;
		push(lines, `exempt ${fam_num} ${ip_part} ${pfx}`);
		exempt_count++;
	}

	push(lines, 'commit');
	return {
		payload: join('\n', lines) + '\n',
		dom_count,
		sig_count,
		exempt_count,
		warnings
	};
};

function build_single_nft_stmt_v2(fam, l4proto, src_ip, dst_ip, sport, dport, dscp, dscp_set, mac, cos, tag, extra_mark_hex) {
	let parts = [];

	if (fam == 'ip' || fam == 'ip6')
		push(parts, `meta nfproto ${fam == 'ip' ? 'ipv4' : 'ipv6'}`);
	if (mac != null)
		push(parts, `ether saddr ${mac}`);
	if (dscp != null)
		push(parts, `${fam} dscp ${dscp}`);
	if (src_ip != null)
		push(parts, render_ip_match(fam, 'saddr', src_ip));
	if (dst_ip != null)
		push(parts, render_ip_match(fam, 'daddr', dst_ip));

	if (l4proto == 'icmp') {
		push(parts, `meta l4proto ${fam == 'ip6' ? 'ipv6-icmp' : 'icmp'}`);
	} else if (l4proto == 'tcp' || l4proto == 'udp') {
		push(parts, `meta l4proto ${l4proto}`);
		if (sport != null)
			push(parts, render_port_match(l4proto, 'sport', sport));
		if (dport != null)
			push(parts, render_port_match(l4proto, 'dport', dport));
	}

	if (!length(parts))
		return null;

	if (dscp_set != null)
		push(parts, `${fam} dscp set ${dscp_set}`);

	/* Lock DPI_MARK_DONE + CoS into upper ct mark byte while preserving lower 24 bits */
	let m_bits = DPI_MARK_DONE | DPI_MARK_COS_VALID | ((cos & 7) << DPI_MARK_COS_SHIFT);
	if (extra_mark_hex)
		m_bits |= extra_mark_hex;
	push(parts, sprintf('ct mark set ct mark & 0x00ffffff | 0x%08x', m_bits));
	push(parts, `counter meta priority set 0:${cos} return`);
	push(parts, `comment "${tag}"`);
	return '\t\t' + join(' ', parts);
}

/**
 * Render v2 fw4-includable nftables chain snippet (rtl9617c_qos_v2_mangle).
 * Full pipeline precedence:
 *   0. Optional Global WAN DSCP Scrubbing
 *   1. Manual Cockpit Override (DPI_MARK_MANUAL)
 *   2. Console Game One-Click Boost (UDP != 80,443 + EXEMPT)
 *   3. User Custom Classify Rules (IPv6 suffix mask + != port exclusion)
 *   4. Kernel DPI Classification Sync (TLS SNI / HTTP / OAF / BT / Elephant / PPS Guard)
 *   5. App Signature Catalog (dnsmasq nftsets + ports)
 *   6. Pure TCP ACK Boost
 *   7. Web Multi-Queue jhash Balancing (Q4 / Q3 / Q2)
 *   8. Small-Packet Interactive Priority
 *   9. Baseline Default CoS
 */
export function build_nft_rules_v2(enabled, classify_sections, global_sec, app_sections, catalog, dpi_sec, console_sections) {
	let warnings = [];
	let stmts = [];
	let seen = {};
	global_sec = global_sec || {};
	dpi_sec = dpi_sec || {};

	if (!enabled) {
		return {
			content: '# Managed by luci-app-rtl9617c-qos-v2 (disabled)\n',
			rule_count: 0,
			warnings,
			dnsmasq_conf: '',
			active_cos_sets: [],
			app_domain_count: 0,
			app_port_count: 0
		};
	}

	/* 0. Optional Global WAN DSCP Scrubbing (wash untrusted ISP DSCP to CS0) */
	if (hw.is_truthy(global_sec.dscp_scrub_wan ?? '0')) {
		let wan_if = trim('' + (global_sec.wan_ifname ?? 'pppoe-wan'));
		if (!hw.valid_netdev_name(wan_if))
			wan_if = 'pppoe-wan';
		push(stmts, `\t\tiifname "${wan_if}" meta nfproto ipv4 ip dscp != 0 counter ip dscp set 0 comment "rtl9617c-qos-v2:__dscp_scrub"`);
		push(stmts, `\t\tiifname "${wan_if}" meta nfproto ipv6 ip6 dscp != 0 counter ip6 dscp set 0 comment "rtl9617c-qos-v2:__dscp_scrub"`);
	}

	/* 1. Manual Cockpit Reclassify Override (highest precedence) */
	for (let c = 7; c >= 0; c--) {
		let val = DPI_MARK_MANUAL | DPI_MARK_COS_VALID | (c << DPI_MARK_COS_SHIFT);
		push(stmts, sprintf('\t\tct mark & 0x1f000000 == 0x%08x counter meta priority set 0:%d return comment "rtl9617c-qos-v2:__manual_q%d"', val, c, c));
	}

	/* 2. Console Game One-Click Boost (UDP != 80,443 -> Q6 + Exempt) */
	for (let csec in (console_sections || [])) {
		if (!hw.is_truthy(csec.enabled ?? '1'))
			continue;
		let cname = sanitize_comment(csec['.name'] || 'console');
		let cos = hw.parse_uint(csec.cos ?? '6', 0, COS_MAX) ?? 6;
		let mac = trim('' + (csec.mac ?? '')) != '' ? hw.normalize_mac(csec.mac) : null;
		let ip_obj = trim('' + (csec.ip ?? '')) != '' ? normalize_ip_v2(csec.ip) : null;
		if (mac == null && ip_obj == null)
			continue;
		let excl = format_port_expr_v2(csec.exclude_ports ?? '!=80,443') || { expr: '{ 80, 443 }', negate: true };
		let fams = ip_obj != null ? [ip_obj.family] : ['ip', 'ip6'];
		let tag = 'rtl9617c-qos-v2:__console_' + cname;
		for (let fam in fams) {
			let s1 = build_single_nft_stmt_v2(fam, 'udp', ip_obj, null, null, excl, null, null, mac, cos, tag, DPI_MARK_EXEMPT);
			if (s1 && !exists(seen, s1)) { seen[s1] = true; push(stmts, s1); }
			if (ip_obj != null) {
				let s2 = build_single_nft_stmt_v2(fam, 'udp', null, ip_obj, excl, null, null, null, null, cos, tag, DPI_MARK_EXEMPT);
				if (s2 && !exists(seen, s2)) { seen[s2] = true; push(stmts, s2); }
			}
		}
	}

	/* 3. User Custom Classify Rules (IPv6 suffix mask + != port exclusion) */
	for (let sec in (classify_sections || [])) {
		if (!hw.is_truthy(sec.enabled ?? '1'))
			continue;
		let sec_name = sanitize_comment(sec['.name'] || 'cls');
		let cos = hw.parse_uint(sec.cos, 0, COS_MAX);
		if (cos == null) {
			push(warnings, `Classify rule '${sec_name}' skipped: invalid CoS`);
			continue;
		}
		let req_fam = sec.family ?? 'any';
		let sip = null, dip = null, ip_fam = null;
		if (trim('' + (sec.src_ip ?? '')) != '') {
			sip = normalize_ip_v2(sec.src_ip);
			if (sip == null) {
				push(warnings, `Classify rule '${sec_name}' skipped: invalid src_ip '${sec.src_ip}'`);
				continue;
			}
			ip_fam = sip.family;
		}
		if (trim('' + (sec.dst_ip ?? '')) != '') {
			dip = normalize_ip_v2(sec.dst_ip);
			if (dip == null || (ip_fam != null && ip_fam != dip.family)) {
				push(warnings, `Classify rule '${sec_name}' skipped: invalid dst_ip`);
				continue;
			}
			ip_fam = dip.family;
		}
		if (ip_fam != null && req_fam != 'any' && req_fam != ip_fam) {
			push(warnings, `Classify rule '${sec_name}' skipped: family mismatch`);
			continue;
		}

		let sport = null, dport = null;
		if (trim('' + (sec.src_port ?? '')) != '') {
			sport = format_port_expr_v2(sec.src_port);
			if (sport == null) {
				push(warnings, `Classify rule '${sec_name}' skipped: invalid src_port`);
				continue;
			}
		}
		if (trim('' + (sec.dst_port ?? '')) != '') {
			dport = format_port_expr_v2(sec.dst_port);
			if (dport == null) {
				push(warnings, `Classify rule '${sec_name}' skipped: invalid dst_port`);
				continue;
			}
		}

		let dscp = trim('' + (sec.dscp ?? '')) != '' ? hw.parse_dscp(sec.dscp) : null;
		let dscp_set = trim('' + (sec.dscp_set ?? '')) != '' ? hw.parse_dscp(sec.dscp_set) : null;
		let mac = trim('' + (sec.src_mac ?? '')) != '' ? hw.normalize_mac(sec.src_mac) : null;
		let proto = sec.proto ?? 'any';
		if ((sport != null || dport != null) && proto == 'any')
			proto = 'tcp_udp';
		let direction = sec.direction ?? 'both';
		let fams = ip_fam != null ? [ip_fam] : (req_fam == 'any' ? ['ip', 'ip6'] : [req_fam]);
		let l4_list = proto == 'tcp_udp' ? ['tcp', 'udp'] : [proto];
		let dirs = ['fwd'];
		if (direction == 'both' && (sip != dip || sport != dport))
			push(dirs, 'rev');
		let extra_mark = hw.is_truthy(sec.exempt ?? '0') ? DPI_MARK_EXEMPT : 0;
		let tag = 'rtl9617c-qos-v2:' + sec_name;

		for (let fam in fams) {
			for (let l4 in l4_list) {
				for (let d in dirs) {
					let s = build_single_nft_stmt_v2(
						fam, l4,
						d == 'fwd' ? sip : dip,
						d == 'fwd' ? dip : sip,
						d == 'fwd' ? sport : dport,
						d == 'fwd' ? dport : sport,
						dscp, dscp_set,
						d == 'fwd' ? mac : null,
						cos, tag, extra_mark
					);
					if (s && !exists(seen, s)) {
						seen[s] = true;
						push(stmts, s);
					}
				}
			}
		}
	}

	/* 4. Kernel First-Packet DPI Classification Sync (TLS SNI / HTTP / OAF / BT / Elephant) */
	if (hw.is_truthy(dpi_sec.enabled ?? '1')) {
		for (let c = 7; c >= 0; c--) {
			let val = DPI_MARK_COS_VALID | (c << DPI_MARK_COS_SHIFT);
			push(stmts, sprintf('\t\tct mark & 0x0f000000 == 0x%08x counter meta priority set 0:%d return comment "rtl9617c-qos-v2:__dpi_q%d"', val, c, c));
		}
	}

	/* 5. App Signature Catalog (dnsmasq nftsets + port rules) */
	let app_plan = hw.build_app_plan(enabled, app_sections, catalog);
	for (let w in app_plan.warnings)
		push(warnings, w);
	for (let s in app_plan.rule_stmts) {
		let s2 = replace(s, 'rtl9617c-qos:', 'rtl9617c-qos-v2:');
		s2 = replace(s2, 'rtl9617c_qos_app_', 'rtl9617c_qos_v2_app_');
		s2 = replace(s2, ' counter meta priority set ', ' ct mark set ct mark | 0x80000000 counter meta priority set ');
		if (!exists(seen, s2)) {
			seen[s2] = true;
			push(stmts, s2);
		}
	}

	/* 6. Pure TCP ACK Boost (uplink ACK protection during saturated downloads) */
	if (hw.is_truthy(global_sec.pure_ack_boost ?? '1')) {
		let ack_cos = hw.parse_uint(global_sec.pure_ack_cos ?? '6', 0, COS_MAX) ?? 6;
		push(stmts, `\t\tmeta l4proto tcp tcp flags & (fin | syn | rst | psh | ack) == ack meta length <= 80 counter meta priority set 0:${ack_cos} return comment "rtl9617c-qos-v2:__pure_ack"`);
	}

	/* 7. Web Multi-Queue Hash Balancing (spread unclassified 80/443 across Q4/Q3/Q2) */
	if (hw.is_truthy(global_sec.web_jhash ?? '1')) {
		push(stmts, '\t\tmeta nfproto ipv4 tcp dport { 80, 443 } counter meta priority set jhash ip saddr . ip daddr . tcp sport . tcp dport mod 3 map { 0 : 0:4, 1 : 0:3, 2 : 0:2 } return comment "rtl9617c-qos-v2:__web_jhash"');
		push(stmts, '\t\tmeta nfproto ipv4 tcp sport { 80, 443 } counter meta priority set jhash ip saddr . ip daddr . tcp sport . tcp dport mod 3 map { 0 : 0:4, 1 : 0:3, 2 : 0:2 } return comment "rtl9617c-qos-v2:__web_jhash"');
		push(stmts, '\t\tmeta nfproto ipv6 tcp dport { 80, 443 } counter meta priority set jhash ip6 saddr . ip6 daddr . tcp sport . tcp dport mod 3 map { 0 : 0:4, 1 : 0:3, 2 : 0:2 } return comment "rtl9617c-qos-v2:__web_jhash"');
		push(stmts, '\t\tmeta nfproto ipv6 tcp sport { 80, 443 } counter meta priority set jhash ip6 saddr . ip6 daddr . tcp sport . tcp dport mod 3 map { 0 : 0:4, 1 : 0:3, 2 : 0:2 } return comment "rtl9617c-qos-v2:__web_jhash"');
	}

	/* 8. Small-Packet Interactive Priority */
	if (hw.is_truthy(global_sec.small_pkt_prio ?? '1')) {
		let sp_bytes = hw.parse_uint(global_sec.small_pkt_bytes ?? '256', 64, 1024) ?? 256;
		let sp_cos = hw.parse_uint(global_sec.small_pkt_cos ?? '6', 0, COS_MAX) ?? 6;
		let sp_mode = (global_sec.small_pkt_mode == 'all') ? 'all' : 'udp_icmp';
		if (sp_mode == 'all') {
			push(stmts, `\t\tmeta l4proto != tcp meta length <= ${sp_bytes} counter meta priority set 0:${sp_cos} return comment "rtl9617c-qos-v2:__small_pkt"`);
			push(stmts, `\t\tmeta l4proto tcp tcp flags & psh != 0 meta length <= ${sp_bytes} counter meta priority set 0:${sp_cos} return comment "rtl9617c-qos-v2:__small_pkt"`);
		} else {
			push(stmts, `\t\tmeta l4proto { icmp, ipv6-icmp, udp } meta length <= ${sp_bytes} counter meta priority set 0:${sp_cos} return comment "rtl9617c-qos-v2:__small_pkt"`);
			push(stmts, `\t\ttcp dport { 22, 53, 853 } meta length <= ${sp_bytes} counter meta priority set 0:${sp_cos} return comment "rtl9617c-qos-v2:__small_pkt"`);
		}
	}

	/* 9. Baseline Default CoS */
	let def_cos = hw.parse_uint(global_sec.default_cos ?? '2', 0, COS_MAX) ?? 2;
	if (def_cos > 0)
		push(stmts, `\t\tcounter meta priority set 0:${def_cos} return comment "rtl9617c-qos-v2:__default"`);

	let body = ['# Managed by luci-app-rtl9617c-qos-v2 — do not edit manually'];
	for (let sb in app_plan.sets_nft)
		push(body, replace(sb, 'rtl9617c_qos_app_', 'rtl9617c_qos_v2_app_'));
	push(body, 'chain rtl9617c_qos_v2_mangle {');
	push(body, '\ttype filter hook forward priority mangle + 5; policy accept;');
	push(body, join('\n', stmts));
	push(body, '}');
	push(body, '');

	let dnsmasq_v2 = replace(app_plan.dnsmasq_conf || '', 'rtl9617c_qos_app_', 'rtl9617c_qos_v2_app_');
	dnsmasq_v2 = replace(dnsmasq_v2, 'luci-app-rtl9617c-qos', 'luci-app-rtl9617c-qos-v2');

	return {
		content: join('\n', body),
		rule_count: length(stmts),
		warnings,
		dnsmasq_conf: dnsmasq_v2,
		active_cos_sets: app_plan.active_cos_sets,
		app_domain_count: app_plan.domain_count,
		app_port_count: app_plan.port_count
	};
};

export function parse_dpi_status(text) {
	if (text == null || text == '')
		return { available: false };
	let out = { available: true };
	for (let line in split(text, '\n')) {
		let m = match(trim(line), /^([a-z0-9_]+)=(-?[0-9]+)$/);
		if (m != null)
			out[m[1]] = +m[2];
	}
	return out;
};

export function parse_dpi_apps(text) {
	let items = [];
	if (text == null || text == '')
		return items;
	for (let line in split(text, '\n')) {
		let s = trim(line);
		if (s == '')
			continue;
		let f = split(s, '\t');
		if (length(f) < 7)
			continue;
		push(items, {
			slot: +f[0],
			app_id: f[1],
			app_name: f[2],
			cos: +f[3],
			source: f[4],
			hits: +f[5],
			bytes: +f[6]
		});
	}
	sort(items, (a, b) => b.hits != a.hits ? (b.hits - a.hits) : (b.bytes - a.bytes));
	return items;
};

export function parse_dpi_flows(text) {
	let map_by_key = {};
	let items = [];
	if (text == null || text == '')
		return { items, by_key: map_by_key };
	for (let line in split(text, '\n')) {
		let s = trim(line);
		if (s == '')
			continue;
		let f = split(s, '\t');
		if (length(f) < 16)
			continue;
		let rec = {
			family: +f[0],
			proto: +f[1],
			src: f[2],
			sport: +f[3],
			dst: f[4],
			dport: +f[5],
			cos: +f[6],
			source: f[7],
			app_id: f[8] == '-' ? '' : f[8],
			app_name: f[9] == '-' ? '' : f[9],
			host: f[10] == '-' ? '' : f[10],
			pkts: +f[11],
			bytes: +f[12],
			peak_pps: +f[13],
			flags: hex(replace(f[14], /^0x/, '')),
			age_s: +f[15]
		};
		let k = `${rec.family}|${rec.proto}|${rec.src}|${rec.sport}|${rec.dst}|${rec.dport}`;
		map_by_key[k] = rec;
		push(items, rec);
	}
	return { items, by_key: map_by_key };
};

export function parse_conntrack_lines(ct_text, dpi_map, ip_to_mac, limit) {
	let all_flows = [];
	let max_n = limit || 120;
	if (ct_text == null || ct_text == '')
		return all_flows;

	for (let line in split(ct_text, '\n')) {
		let s = trim(line);
		if (s == '')
			continue;

		let parts = split(s, /\s+/);
		if (length(parts) < 10)
			continue;
		let fam_str = parts[0];
		let proto_str = parts[2];
		if (proto_str != 'tcp' && proto_str != 'udp')
			continue;
		let fam = fam_str == 'ipv6' ? 6 : 4;
		let proto = proto_str == 'tcp' ? 6 : 17;
		let state = (proto == 6 && index(parts[5], '=') < 0) ? parts[5] : '';

		let src1 = null, dst1 = null, sp1 = 0, dp1 = 0;
		let pkts1 = 0, bytes1 = 0, pkts2 = 0, bytes2 = 0;
		let mark = 0, offloaded = false;
		let seen_src = 0, seen_pkts = 0, seen_bytes = 0;

		for (let i = 5; i < length(parts); i++) {
			let tok = parts[i];
			if (tok == '[OFFLOAD]') { offloaded = true; continue; }
			if (substr(tok, 0, 4) == 'src=') {
				if (seen_src == 0) src1 = substr(tok, 4);
				seen_src++;
			} else if (substr(tok, 0, 4) == 'dst=') {
				if (seen_src == 1 && dst1 == null) dst1 = substr(tok, 4);
			} else if (substr(tok, 0, 6) == 'sport=') {
				if (seen_src == 1 && sp1 == 0) sp1 = +substr(tok, 6);
			} else if (substr(tok, 0, 6) == 'dport=') {
				if (seen_src == 1 && dp1 == 0) dp1 = +substr(tok, 6);
			} else if (substr(tok, 0, 8) == 'packets=') {
				if (seen_pkts == 0) pkts1 = +substr(tok, 8);
				else if (seen_pkts == 1) pkts2 = +substr(tok, 8);
				seen_pkts++;
			} else if (substr(tok, 0, 6) == 'bytes=') {
				if (seen_bytes == 0) bytes1 = +substr(tok, 6);
				else if (seen_bytes == 1) bytes2 = +substr(tok, 6);
				seen_bytes++;
			} else if (substr(tok, 0, 5) == 'mark=') {
				mark = +substr(tok, 5);
			}
		}

		if (!src1 || !dst1)
			continue;
		if (src1 == '127.0.0.1' || dst1 == '127.0.0.1' || src1 == '::1' || dst1 == '::1')
			continue;

		let k = `${fam}|${proto}|${src1}|${sp1}|${dst1}|${dp1}`;
		let drec = dpi_map ? dpi_map[k] : null;
		let cos_valid = (mark & DPI_MARK_COS_VALID) != 0;
		let cos = cos_valid ? ((mark & DPI_MARK_COS_MASK) >> DPI_MARK_COS_SHIFT) : (drec ? drec.cos : -1);
		let is_manual = (mark & DPI_MARK_MANUAL) != 0 || (drec != null && (drec.flags & 4) != 0);
		let is_bt = (mark & DPI_MARK_BT) != 0 || (drec != null && (drec.flags & 2) != 0);

		/* Skip closed/draining TCP flows unless manually pinned or BT-flagged */
		if ((state == 'TIME_WAIT' || state == 'CLOSE' || state == 'LAST_ACK') && !is_manual && !is_bt)
			continue;

		let client_mac = (ip_to_mac && (ip_to_mac[src1] || ip_to_mac[dst1])) || '';
		let rec = {
			family: fam,
			proto: proto_str,
			proto_num: proto,
			src: src1,
			sport: sp1,
			dst: dst1,
			dport: dp1,
			bytes_total: bytes1 + bytes2,
			pkts_total: pkts1 + pkts2,
			cos,
			offloaded,
			source: drec ? drec.source : (is_manual ? 'manual' : (cos_valid ? 'nft_rule' : 'none'))
		};
		if (is_manual) rec.manual = true;
		if (is_bt) rec.bt = true;
		if (drec && drec.app_id != '') rec.app_id = drec.app_id;
		if (drec && drec.app_name != '') rec.app_name = drec.app_name;
		if (drec && drec.host != '') rec.host = drec.host;
		if (client_mac != '') rec.mac = client_mac;

		push(all_flows, rec);
	}

	sort(all_flows, (a, b) => {
		let sa = (a.manual ? 4 : 0) + (a.host || a.app_name ? 2 : 0) + (a.offloaded ? 1 : 0);
		let sb = (b.manual ? 4 : 0) + (b.host || b.app_name ? 2 : 0) + (b.offloaded ? 1 : 0);
		if (b.bytes_total != a.bytes_total)
			return b.bytes_total - a.bytes_total;
		return sb - sa;
	});

	return length(all_flows) > max_n ? slice(all_flows, 0, max_n) : all_flows;
};

export function parse_autorate_state(text) {
	if (text == null || text == '')
		return { running: false };
	try {
		let obj = json(text);
		if (type(obj) == 'object')
			return obj;
	} catch (e) {}
	return { running: false };
};

/**
 * Parse `nft -j list set inet fw4 <set>` JSON into { total, items: [{ ip, expires }] },
 * sorted by largest remaining TTL (most recently DNS-refreshed first).
 */
export function parse_nft_set_elements(raw_json, limit) {
	let max_n = limit || 50;
	let out = { total: 0, items: [] };
	if (raw_json == null || raw_json == '')
		return out;
	let parsed;
	try { parsed = json(raw_json); } catch (e) { return out; }
	if (type(parsed) != 'object' || type(parsed.nftables) != 'array')
		return out;

	let all = [];
	for (let entry in parsed.nftables) {
		if (type(entry.set) != 'object' || type(entry.set.elem) != 'array')
			continue;
		for (let el in entry.set.elem) {
			if (type(el) == 'string') {
				push(all, { ip: el, expires: null });
			} else if (type(el) == 'object' && type(el.elem) == 'object' && el.elem.val != null) {
				push(all, {
					ip: '' + el.elem.val,
					expires: el.elem.expires != null ? +el.elem.expires : null
				});
			}
		}
	}
	out.total = length(all);
	sort(all, (a, b) => {
		let ea = a.expires != null ? a.expires : -1;
		let eb = b.expires != null ? b.expires : -1;
		if (eb != ea) return eb - ea;
		return a.ip < b.ip ? -1 : (a.ip > b.ip ? 1 : 0);
	});
	out.items = length(all) > max_n ? slice(all, 0, max_n) : all;
	return out;
};

/**
 * Parse `nft list chain inet fw4 rtl9617c_qos_v2_mangle` text into a map:
 *   comment_key -> [ { expr, packets, bytes }, ... ] (sorted by packets desc).
 */
export function parse_nft_mangle_rules_detail(text) {
	let by_key = {};
	if (text == null || text == '')
		return by_key;
	for (let line in split(text, '\n')) {
		let s = trim(line);
		if (s == '' || index(s, 'comment "rtl9617c-qos-v2:') < 0)
			continue;
		let m = match(s, /^(.*?)\s*counter\s+packets\s+([0-9]+)\s+bytes\s+([0-9]+)\s+.*comment\s+"rtl9617c-qos-v2:([^"]+)"$/);
		if (m == null)
			continue;
		let expr = trim(m[1]);
		expr = trim(replace(expr, /\s*ct mark set\b.*$/, ''));
		if (expr == '')
			expr = '(any)';
		let pkts = +m[2];
		let bytes = +m[3];
		let key = m[4];
		if (!exists(by_key, key))
			by_key[key] = [];
		push(by_key[key], { expr, packets: pkts, bytes });
	}
	for (let k in keys(by_key)) {
		sort(by_key[k], (a, b) => b.packets != a.packets ? (b.packets - a.packets) : (b.bytes - a.bytes));
	}
	return by_key;
};

function domain_matches_suffix(host, dom) {
	if (!host || !dom)
		return false;
	let h = lc(host);
	let d = lc(dom);
	if (h == d)
		return true;
	let hlen = length(h), dlen = length(d);
	if (hlen <= dlen)
		return false;
	return substr(h, hlen - dlen) == d && substr(h, hlen - dlen - 1, 1) == '.';
}

function parse_port_ranges(spec_list) {
	let out = [];
	if (type(spec_list) == 'string') {
		let s = trim(spec_list);
		if (substr(s, 0, 2) == '!=') s = trim(substr(s, 2));
		else if (substr(s, 0, 1) == '!') s = trim(substr(s, 1));
		spec_list = split(s, /[\s,;]+/);
	}
	for (let tok in (spec_list || [])) {
		let t = trim('' + tok);
		if (t == '') continue;
		let rm = match(t, /^([0-9]+)-([0-9]+)$/);
		if (rm != null) {
			let lo = +rm[1], hi = +rm[2];
			if (lo >= 1 && hi <= 65535 && lo <= hi)
				push(out, [lo, hi]);
		} else if (match(t, /^[0-9]+$/)) {
			let p = +t;
			if (p >= 1 && p <= 65535)
				push(out, [p, p]);
		}
	}
	return out;
}

function port_in_ranges(port, ranges) {
	if (!port || !length(ranges))
		return false;
	for (let r in ranges) {
		if (port >= r[0] && port <= r[1])
			return true;
	}
	return false;
}

function ip_matches_rule_str(ip_str, rule_ip_str) {
	if (!ip_str || !rule_ip_str)
		return true;
	let ip_l = lc(trim(ip_str));
	let r_l = lc(trim(rule_ip_str));
	let slash = index(r_l, '/');
	if (slash < 0)
		return ip_l == r_l;
	let base = trim(substr(r_l, 0, slash));
	let mask = trim(substr(r_l, slash + 1));
	if (mask == '32' || mask == '128')
		return ip_l == base;
	/* For IPv6 suffix masks like ::1234/::ffff:ffff:ffff:ffff, match suffix token */
	if (index(mask, ':') >= 0 && substr(base, 0, 2) == '::') {
		let suf = substr(base, 2);
		return suf != '' && index(ip_l, suf) >= 0;
	}
	/* Simple IPv4 /24 or /16 prefix check */
	if (mask == '24') {
		let p1 = split(ip_l, '.'), p2 = split(base, '.');
		return length(p1) == 4 && length(p2) == 4 && p1[0] == p2[0] && p1[1] == p2[1] && p1[2] == p2[2];
	}
	if (mask == '16') {
		let p1 = split(ip_l, '.'), p2 = split(base, '.');
		return length(p1) == 4 && length(p2) == 4 && p1[0] == p2[0] && p1[1] == p2[1];
	}
	return ip_l == base;
}

function merge_unified_flows(ct_flows, dpi_flows_obj, ip_to_mac) {
	let merged = [];
	let seen = {};
	let by_key = (dpi_flows_obj && dpi_flows_obj.by_key) || {};

	for (let f in (ct_flows || [])) {
		let k = `${f.family}|${f.proto_num}|${f.src}|${f.sport}|${f.dst}|${f.dport}`;
		seen[k] = true;
		let d = by_key[k];
		push(merged, {
			family: f.family,
			proto: f.proto,
			proto_num: f.proto_num,
			src: f.src,
			sport: f.sport,
			dst: f.dst,
			dport: f.dport,
			mac: f.mac || '',
			cos: f.cos,
			source: f.source || 'none',
			app_id: f.app_id || (d ? d.app_id : ''),
			app_name: f.app_name || (d ? d.app_name : ''),
			host: f.host || (d ? d.host : ''),
			pkts: f.pkts_total || 0,
			bytes: f.bytes_total || 0,
			offloaded: !!f.offloaded,
			active: true,
			age_s: d ? d.age_s : 0,
			bt: !!f.bt,
			manual: !!f.manual
		});
	}

	for (let d in ((dpi_flows_obj && dpi_flows_obj.items) || [])) {
		let k = `${d.family}|${d.proto}|${d.src}|${d.sport}|${d.dst}|${d.dport}`;
		if (exists(seen, k))
			continue;
		if (d.app_id == '' && d.host == '' && d.source == 'none')
			continue;
		seen[k] = true;
		let mac = (ip_to_mac && (ip_to_mac[d.src] || ip_to_mac[d.dst])) || '';
		push(merged, {
			family: d.family,
			proto: d.proto == 17 ? 'udp' : 'tcp',
			proto_num: d.proto,
			src: d.src,
			sport: d.sport,
			dst: d.dst,
			dport: d.dport,
			mac,
			cos: d.cos,
			source: d.source || 'none',
			app_id: d.app_id || '',
			app_name: d.app_name || '',
			host: d.host || '',
			pkts: d.pkts || 0,
			bytes: d.bytes || 0,
			offloaded: false,
			active: false,
			age_s: d.age_s || 0,
			bt: (d.flags & 2) != 0,
			manual: (d.flags & 4) != 0
		});
	}

	return merged;
}

/**
 * Pure drill-down builder for the Rules page ("Active App & Classification Rules").
 *
 * Supported kinds:
 *   - 'app_dom'     : queue domain set (__app_dom_c<cos> + __dpi_q<cos> + DNS IPs + DPI apps)
 *   - 'app_rule'    : UCI app_rule section (category or single app)
 *   - 'oaf'         : OpenAppFilter custom_oaf.cfg engine (oaf_* apps + matched flows)
 *   - 'dpi_dynamic' : Kernel dynamic protections (Anti-BT / Elephant / PPS Guard / Manual)
 *   - 'console'     : UCI console_game section
 *   - 'classify'    : UCI classify section
 */
export function build_rule_hits_detail(req, ctx) {
	let kind = '' + (req.kind || '');
	let id = '' + (req.id || '');
	let req_cos = req.cos != null ? +req.cos : -1;

	let dpi_status = ctx.dpi_status || {};
	let dpi_apps = ctx.dpi_apps || [];
	let nft_by_key = ctx.nft_by_key || {};
	let set_elems = ctx.set_elems || null;
	let catalog = ctx.catalog || { categories: [], apps: [], by_id: {}, by_cat: {} };
	let oaf_parsed = ctx.oaf_parsed || { doms: [], sigs: [], apps: [] };
	let unified = merge_unified_flows(ctx.ct_flows || [], ctx.dpi_flows || { items: [], by_key: {} }, ctx.ip_to_mac || {});

	let dpi_app_by_id = {};
	for (let a in dpi_apps)
		dpi_app_by_id[a.app_id] = a;

	/* Map OAF app_id -> { domains[], sig_count, cos, name } for overlap correlation */
	let oaf_doms_by_app = {};
	let oaf_sigs_by_app = {};
	let oaf_meta_by_id = {};
	for (let oa in (oaf_parsed.apps || []))
		oaf_meta_by_id[oa.id] = oa;
	for (let od in (oaf_parsed.doms || [])) {
		if (!exists(oaf_doms_by_app, od.app_id))
			oaf_doms_by_app[od.app_id] = [];
		push(oaf_doms_by_app[od.app_id], od.domain);
	}
	for (let os in (oaf_parsed.sigs || []))
		oaf_sigs_by_app[os.app_id] = (oaf_sigs_by_app[os.app_id] || 0) + 1;

	let title = id;
	let cos = req_cos;
	let matched_apps = [];
	let catalog_apps = [];
	let matched_flows = [];
	let nft_rules = [];
	let dpi_hits_total = 0;
	let dpi_bytes_total = 0;
	let nft_packets = 0;
	let nft_bytes = 0;
	let apps_total = 0;

	let push_nft_key = (k) => {
		for (let r in (nft_by_key[k] || [])) {
			nft_packets += r.packets;
			nft_bytes += r.bytes;
			if (length(nft_rules) < 40)
				push(nft_rules, r);
		}
	};

	let sort_and_cap_flows = (list) => {
		sort(list, (a, b) => {
			if (a.active != b.active) return a.active ? -1 : 1;
			if (b.bytes != a.bytes) return b.bytes - a.bytes;
			return (a.age_s || 0) - (b.age_s || 0);
		});
		return length(list) > 60 ? slice(list, 0, 60) : list;
	};

	if (kind == 'app_dom') {
		let c = parse_uint(id, 0, COS_MAX);
		if (c == null) c = parse_uint('' + req_cos, 0, COS_MAX);
		if (c == null)
			return { ok: false, error: 'invalid queue cos' };
		cos = c;
		title = `Q${c}`;
		push_nft_key('__app_dom_c' + c);
		push_nft_key('__dpi_q' + c);

		let set_ip_map = {};
		if (set_elems) {
			for (let e in (set_elems.v4 || [])) set_ip_map[lc(e.ip)] = 'v4';
			for (let e in (set_elems.v6 || [])) set_ip_map[lc(e.ip)] = 'v6';
		}

		for (let a in dpi_apps) {
			if (a.cos != c) continue;
			let is_oaf = substr(a.app_id, 0, 4) == 'oaf_';
			let is_cat = substr(a.app_id, 0, 4) == 'cat_';
			let raw_id = (is_cat || is_oaf) ? substr(a.app_id, 4) : a.app_id;
			let cap = is_cat ? catalog.by_id[raw_id] : null;
			dpi_hits_total += a.hits;
			dpi_bytes_total += a.bytes;
			push(matched_apps, {
				app_id: a.app_id,
				raw_id,
				app_name: a.app_name || (cap ? cap.name : a.app_id),
				cat: cap ? cap.cat : (is_oaf ? 'oaf' : ''),
				cos: a.cos,
				source: a.source,
				hits: a.hits,
				bytes: a.bytes,
				origin: is_oaf ? 'oaf' : (is_cat ? 'catalog' : 'dpi'),
				domains: cap ? slice(cap.domains || [], 0, 5) : slice(oaf_doms_by_app[a.app_id] || [], 0, 5)
			});
		}
		apps_total = length(matched_apps);

		/* Also mark which cached DNS IPs currently have active connections */
		let active_ip_hits = {};
		for (let f in unified) {
			let d_hit = (f.cos == c && (f.app_id != '' || f.source == 'tls_sni' || f.source == 'http_host' || f.source == 'oaf_bytes' || f.source == 'port_sig'));
			let s_hit = exists(set_ip_map, lc(f.dst)) || exists(set_ip_map, lc(f.src));
			if (!d_hit && !s_hit)
				continue;
			if (exists(set_ip_map, lc(f.dst))) active_ip_hits[lc(f.dst)] = (active_ip_hits[lc(f.dst)] || 0) + 1;
			if (exists(set_ip_map, lc(f.src))) active_ip_hits[lc(f.src)] = (active_ip_hits[lc(f.src)] || 0) + 1;
			let rec = { ...f, match_via: d_hit ? (f.source || 'dpi') : 'dns_set' };
			push(matched_flows, rec);
		}
		if (set_elems) {
			for (let e in (set_elems.v4 || [])) e.flows = active_ip_hits[lc(e.ip)] || 0;
			for (let e in (set_elems.v6 || [])) e.flows = active_ip_hits[lc(e.ip)] || 0;
		}
	} else if (kind == 'app_rule') {
		let sec = ctx.section;
		if (!sec)
			return { ok: false, error: 'app_rule section not found' };
		let sec_key = sec['.name'] || id;
		let mtype = sec.match_type == 'app' ? 'app' : 'category';
		cos = parse_uint(sec.cos ?? '6', 0, COS_MAX) ?? 6;
		push_nft_key('__app_' + sec_key);

		let target_apps = [];
		if (mtype == 'app') {
			let ap = catalog.by_id[sec.app_id || ''];
			title = ap ? ap.name : (sec.app_id || id);
			if (ap) push(target_apps, ap);
		} else {
			let cat_id = sec.category || '';
			title = cat_id;
			for (let cobj in (catalog.categories || [])) {
				if (cobj.id == cat_id) { title = cobj.name || cat_id; break; }
			}
			target_apps = catalog.by_cat[cat_id] || [];
		}
		apps_total = length(target_apps);

		/* Build domain & port reverse indexes for this rule's apps */
		let rule_doms = {};
		let rule_app_ids = {};
		let tcp_port_apps = [];
		let udp_port_apps = [];
		let port_flow_hits = {}; /* raw app.id -> active port-matched flow count */

		for (let ap in target_apps) {
			let dpi_id = sanitize_token('cat_' + ap.id, 30);
			rule_app_ids[dpi_id] = ap;
			for (let d in (ap.domains || [])) {
				let nd = hw.normalize_domain(d);
				if (nd != null) rule_doms[nd] = ap;
			}
			let tr = parse_port_ranges(ap.tcp || []);
			if (length(tr)) push(tcp_port_apps, { app: ap, ranges: tr });
			let ur = parse_port_ranges(ap.udp || []);
			if (length(ur)) push(udp_port_apps, { app: ap, ranges: ur });
		}

		/* Check OAF rules whose domains overlap with this rule's catalog domains (OAF takes priority in DPI) */
		let overlap_oaf_ids = {};
		for (let oaid in keys(oaf_doms_by_app)) {
			let od_list = oaf_doms_by_app[oaid];
			let overlapped = false;
			for (let od in od_list) {
				if (exists(rule_doms, od)) { overlapped = true; break; }
				for (let rd in keys(rule_doms)) {
					if (domain_matches_suffix(od, rd) || domain_matches_suffix(rd, od)) {
						overlapped = true;
						break;
					}
				}
				if (overlapped) break;
			}
			if (overlapped)
				overlap_oaf_ids[oaid] = true;
		}

		/* 1. Collect matching live flows (DPI app_id, OAF overlap, SNI domain, or port rule) */
		for (let f in unified) {
			let via = null;
			let port_app_names = [];

			if (f.app_id != '' && exists(rule_app_ids, f.app_id)) {
				via = f.source || 'tls_sni';
			} else if (f.app_id != '' && exists(overlap_oaf_ids, f.app_id)) {
				via = 'oaf_overlap';
			} else if (f.host != '') {
				for (let rd in keys(rule_doms)) {
					if (domain_matches_suffix(f.host, rd)) {
						via = 'sni_dom';
						break;
					}
				}
			}

			if (via == null && f.cos == cos) {
				let plist = f.proto_num == 17 ? udp_port_apps : tcp_port_apps;
				for (let pa in plist) {
					if (port_in_ranges(f.dport, pa.ranges) || port_in_ranges(f.sport, pa.ranges)) {
						via = 'port_rule';
						port_flow_hits[pa.app.id] = (port_flow_hits[pa.app.id] || 0) + 1;
						if (length(port_app_names) < 3)
							push(port_app_names, pa.app.name || pa.app.id);
					}
				}
			}

			if (via != null) {
				let rec = { ...f, match_via: via };
				if (length(port_app_names))
					rec.port_apps = port_app_names;
				push(matched_flows, rec);
			}
		}

		/* 2. Collect per-app DPI hits + port-active apps + full compact catalog list */
		let cat_rows = [];
		for (let ap in target_apps) {
			let dpi_id = sanitize_token('cat_' + ap.id, 30);
			let st = dpi_app_by_id[dpi_id];
			let p_flows = port_flow_hits[ap.id] || 0;
			let hits = st ? st.hits : 0;
			let bytes = st ? st.bytes : 0;
			if (hits > 0 || bytes > 0 || p_flows > 0) {
				dpi_hits_total += hits;
				dpi_bytes_total += bytes;
				push(matched_apps, {
					app_id: dpi_id,
					raw_id: ap.id,
					app_name: ap.name || ap.id,
					cat: ap.cat || '',
					cos: st ? st.cos : cos,
					source: st ? st.source : 'port_rule',
					hits,
					bytes,
					port_flows: p_flows,
					origin: 'catalog',
					domains: slice(ap.domains || [], 0, 5),
					tcp: slice(ap.tcp || [], 0, 4),
					udp: slice(ap.udp || [], 0, 4)
				});
			}
			push(cat_rows, {
				id: ap.id,
				name: ap.name || ap.id,
				hits,
				bytes,
				port_flows: p_flows,
				d_cnt: length(ap.domains || []),
				p_cnt: length(ap.tcp || []) + length(ap.udp || []),
				domains: slice(ap.domains || [], 0, 3)
			});
		}

		/* Include overlapping OAF apps that hit (with clear origin='oaf_overlap' tag) */
		for (let oaid in keys(overlap_oaf_ids)) {
			let st = dpi_app_by_id[oaid];
			if (!st || (st.hits <= 0 && st.bytes <= 0))
				continue;
			dpi_hits_total += st.hits;
			dpi_bytes_total += st.bytes;
			push(matched_apps, {
				app_id: oaid,
				raw_id: substr(oaid, 4),
				app_name: st.app_name || oaid,
				cat: 'oaf',
				cos: st.cos,
				source: st.source,
				hits: st.hits,
				bytes: st.bytes,
				origin: 'oaf_overlap',
				domains: slice(oaf_doms_by_app[oaid] || [], 0, 5)
			});
		}

		sort(matched_apps, (a, b) => {
			if (b.hits != a.hits) return b.hits - a.hits;
			if ((b.port_flows || 0) != (a.port_flows || 0)) return (b.port_flows || 0) - (a.port_flows || 0);
			return b.bytes - a.bytes;
		});
		sort(cat_rows, (a, b) => {
			let sa = a.hits * 1000 + (a.port_flows || 0);
			let sb = b.hits * 1000 + (b.port_flows || 0);
			if (sb != sa) return sb - sa;
			return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0);
		});
		catalog_apps = length(cat_rows) > 140 ? slice(cat_rows, 0, 140) : cat_rows;
	} else if (kind == 'oaf') {
		title = 'OpenAppFilter (feature.cfg)';
		apps_total = length(oaf_parsed.apps || []);
		let seen_oaf = {};
		for (let oa in (oaf_parsed.apps || [])) {
			seen_oaf[oa.id] = true;
			let st = dpi_app_by_id[oa.id];
			let hits = st ? st.hits : 0;
			let bytes = st ? st.bytes : 0;
			dpi_hits_total += hits;
			dpi_bytes_total += bytes;
			if (hits > 0 || bytes > 0) {
				push(matched_apps, {
					app_id: oa.id,
					raw_id: substr(oa.id, 4),
					app_name: oa.name || oa.id,
					cat: oa.class_name || 'oaf',
					cos: st ? st.cos : oa.cos,
					source: st ? st.source : 'oaf_bytes',
					hits,
					bytes,
					origin: 'oaf',
					domains: slice(oaf_doms_by_app[oa.id] || [], 0, 5),
					sig_cnt: oaf_sigs_by_app[oa.id] || 0
				});
			}
			push(catalog_apps, {
				id: oa.id,
				name: oa.name || oa.id,
				cos: oa.cos,
				hits,
				bytes,
				d_cnt: length(oaf_doms_by_app[oa.id] || []),
				p_cnt: oaf_sigs_by_app[oa.id] || 0,
				domains: slice(oaf_doms_by_app[oa.id] || [], 0, 4)
			});
		}
		for (let a in dpi_apps) {
			if (substr(a.app_id, 0, 4) == 'oaf_' && !exists(seen_oaf, a.app_id)) {
				dpi_hits_total += a.hits;
				dpi_bytes_total += a.bytes;
				push(matched_apps, {
					app_id: a.app_id, raw_id: substr(a.app_id, 4),
					app_name: a.app_name || a.app_id, cat: 'oaf',
					cos: a.cos, source: a.source, hits: a.hits, bytes: a.bytes,
					origin: 'oaf', domains: []
				});
			}
		}
		sort(matched_apps, (a, b) => b.hits != a.hits ? (b.hits - a.hits) : (b.bytes - a.bytes));
		sort(catalog_apps, (a, b) => b.hits != a.hits ? (b.hits - a.hits) : (a.name < b.name ? -1 : 1));

		for (let f in unified) {
			if (substr(f.app_id, 0, 4) == 'oaf_' || f.source == 'oaf_bytes' || f.source == 'port_sig')
				push(matched_flows, { ...f, match_via: f.source || 'oaf' });
		}
	} else if (kind == 'dpi_dynamic') {
		title = 'Dynamic DPI Protection';
		for (let c = 7; c >= 0; c--)
			push_nft_key('__dpi_q' + c);

		let dyn_defs = [
			{ id: 'bt_dpi', name: 'BitTorrent / DHT / uTP', cos: dpi_status.bt_cos ?? 0, source: 'bt_dpi', hits: dpi_status.bt_hits || 0 },
			{ id: 'elephant', name: 'Elephant Flow Auto-Demotion', cos: dpi_status.elephant_cos ?? 1, source: 'elephant', hits: dpi_status.elephant_hits || 0 },
			{ id: 'pps_guard', name: 'Game Queue PPS Guard', cos: dpi_status.pps_guard_cos ?? 2, source: 'pps_guard', hits: dpi_status.pps_guard_hits || 0 },
			{ id: 'manual', name: 'Manual Cockpit Pin', cos: -1, source: 'manual', hits: dpi_status.manual_overrides || 0 }
		];
		apps_total = length(dyn_defs);
		for (let dd in dyn_defs) {
			dpi_hits_total += dd.hits;
			push(matched_apps, {
				app_id: dd.id, raw_id: dd.id, app_name: dd.name,
				cat: 'dynamic', cos: dd.cos, source: dd.source,
				hits: dd.hits, bytes: 0, origin: 'dynamic', domains: []
			});
		}
		for (let f in unified) {
			if (f.bt || f.manual || f.source == 'bt_dpi' || f.source == 'elephant' || f.source == 'pps_guard' || f.source == 'manual')
				push(matched_flows, { ...f, match_via: f.bt ? 'bt_dpi' : (f.manual ? 'manual' : f.source) });
		}
	} else if (kind == 'console') {
		let sec = ctx.section;
		if (!sec)
			return { ok: false, error: 'console_game section not found' };
		let sec_key = sec['.name'] || id;
		cos = parse_uint(sec.cos ?? '6', 0, COS_MAX) ?? 6;
		title = sec.name || sec.ip || sec.mac || id;
		push_nft_key('__console_' + sec_key);

		let excl_str = trim('' + (sec.exclude_ports ?? '!=80,443'));
		let negate = substr(excl_str, 0, 1) == '!';
		let pranges = parse_port_ranges(excl_str);
		let want_mac = sec.mac ? lc(sec.mac) : '';
		let want_ip = sec.ip || '';

		for (let f in unified) {
			if (f.proto_num != 17) continue;
			let host_ok = false;
			if (want_ip != '' && (ip_matches_rule_str(f.src, want_ip) || ip_matches_rule_str(f.dst, want_ip)))
				host_ok = true;
			if (want_mac != '' && f.mac != '' && lc(f.mac) == want_mac)
				host_ok = true;
			if (!host_ok) continue;
			if (length(pranges)) {
				let in_p = port_in_ranges(f.dport, pranges) || port_in_ranges(f.sport, pranges);
				if (negate ? in_p : !in_p) continue;
			}
			push(matched_flows, { ...f, match_via: 'nft_rule' });
		}
	} else if (kind == 'classify') {
		let sec = ctx.section;
		if (!sec)
			return { ok: false, error: 'classify section not found' };
		let sec_key = sec['.name'] || id;
		cos = parse_uint(sec.cos ?? '6', 0, COS_MAX) ?? 6;
		title = sec.name || id;
		push_nft_key(sec_key);

		let proto = lc(sec.proto || 'any');
		let dp_raw = trim('' + (sec.dst_port ?? ''));
		let dp_neg = substr(dp_raw, 0, 1) == '!';
		let dp_ranges = parse_port_ranges(dp_raw);
		let sp_raw = trim('' + (sec.src_port ?? ''));
		let sp_neg = substr(sp_raw, 0, 1) == '!';
		let sp_ranges = parse_port_ranges(sp_raw);
		let want_mac = sec.src_mac ? lc(sec.src_mac) : '';

		for (let f in unified) {
			if (proto == 'tcp' && f.proto_num != 6) continue;
			if (proto == 'udp' && f.proto_num != 17) continue;
			if (proto == 'icmp') continue;
			if (sec.src_ip && !ip_matches_rule_str(f.src, sec.src_ip) && !ip_matches_rule_str(f.dst, sec.src_ip))
				continue;
			if (sec.dst_ip && !ip_matches_rule_str(f.dst, sec.dst_ip) && !ip_matches_rule_str(f.src, sec.dst_ip))
				continue;
			if (want_mac != '' && lc(f.mac || '') != want_mac)
				continue;
			if (length(dp_ranges)) {
				let hit = port_in_ranges(f.dport, dp_ranges) || port_in_ranges(f.sport, dp_ranges);
				if (dp_neg ? hit : !hit) continue;
			}
			if (length(sp_ranges)) {
				let hit = port_in_ranges(f.sport, sp_ranges) || port_in_ranges(f.dport, sp_ranges);
				if (sp_neg ? hit : !hit) continue;
			}
			push(matched_flows, { ...f, match_via: 'nft_rule' });
		}
	} else {
		return { ok: false, error: 'unknown drill-down kind: ' + kind };
	}

	let flows_total = length(matched_flows);
	matched_flows = sort_and_cap_flows(matched_flows);
	let dpi_apps_hit = 0;
	for (let ma in matched_apps) {
		if ((ma.hits || 0) > 0 || (ma.port_flows || 0) > 0)
			dpi_apps_hit++;
	}
	if (length(matched_apps) > 80)
		matched_apps = slice(matched_apps, 0, 80);

	return {
		ok: true,
		kind,
		id,
		title,
		cos,
		summary: {
			dpi_hits: dpi_hits_total,
			dpi_bytes: dpi_bytes_total,
			dpi_apps_hit,
			dpi_apps_total: apps_total,
			nft_packets,
			nft_bytes,
			set_v4_total: set_elems ? (set_elems.v4_total || 0) : 0,
			set_v6_total: set_elems ? (set_elems.v6_total || 0) : 0,
			flows_total,
			subrules_count: length(nft_rules)
		},
		matched_apps,
		catalog_apps,
		flows: matched_flows,
		nft_rules,
		set_elems
	};
};
