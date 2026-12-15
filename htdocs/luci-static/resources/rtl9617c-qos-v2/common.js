'use strict';
'require baseclass';
'require poll';
'require rpc';
'require ui';

function decl(method, params, reject) {
	var spec = {
		object: 'luci.rtl9617c-qos-v2',
		method: method,
		expect: { '': {} },
		reject: reject !== false
	};
	if (params)
		spec.params = params;
	return rpc.declare(spec);
}

var callStatusRpc = decl('status');
var callConntrackRpc = decl('conntrack_flows', ['limit']);
var callRuleHitsDetailRpc = decl('rule_hits_detail', ['kind', 'id', 'cos']);
var callReclassifyRpc = decl('reclassify_flow', ['family', 'proto', 'src', 'sport', 'dst', 'dport', 'cos']);
var callQuickHostLimitRpc = decl('quick_host_limit', ['mac', 'name', 'ingress_kbps', 'egress_kbps', 'remove']);
var callQuickConsoleBoostRpc = decl('quick_console_boost', ['ip', 'mac', 'name', 'cos', 'remove']);
var callApplyQueuePresetRpc = decl('apply_queue_preset', ['preset', 'strict_bands', 'ports']);
var callResetCountersRpc = decl('reset_counters');
var callOafGetRpc = decl('oaf_get');
var callOafSaveRpc = decl('oaf_save', ['text']);
var callOafResetRpc = decl('oaf_reset');
var callApplyRpc = decl('apply');
var callApplyPresetRpc = decl('apply_preset', ['preset']);
var callClearHostMibRpc = decl('clear_host_mib', ['mac']);
var callClearDosFloodRpc = decl('clear_dos_flood', ['scope']);
var callAppCatalogRpc = decl('app_catalog', null, false);
var callAppCatalogFullRpc = decl('app_catalog_full', ['offset', 'limit']);
var callAppCatalogSaveAppRpc = decl('app_catalog_save_app', ['id', 'orig_id', 'name', 'cat', 'domains', 'tcp', 'udp']);
var callAppCatalogDeleteAppRpc = decl('app_catalog_delete_app', ['id']);
var callAppCatalogImportRpc = decl('app_catalog_import', ['format', 'mode', 'payload', 'default_cat', 'target_app_id', 'target_app_name']);
var callAppCatalogResetRpc = decl('app_catalog_reset');
var callApplyCatalogRulesRpc = decl('apply_catalog_rules', ['mode', 'match_type', 'target_id', 'cos']);
var callAuditStatusRpc = decl('audit_status');
var callAuditEventsRpc = decl('audit_events', ['q', 'device', 'grp', 'source', 'window_sec', 'limit', 'offset', 'ts_from', 'ts_to']);
var callAuditClearRpc = decl('audit_clear', ['scope']);
var callAuditSaveConfigRpc = decl('audit_save_config', ['enabled', 'quic_sni', 'dns_audit', 'storage_mode', 'usb_path', 'retain_days']);
var callAuditSetDeviceNameRpc = decl('audit_set_device_name', ['mac', 'name']);
var callAuditSetGroupRateRpc = decl('audit_set_group_rate', ['grp', 'label', 'ul_kbps', 'dl_kbps']);
var callApplimitStatusRpc = decl('applimit_status');
var callApplimitSaveRpc = decl('applimit_save', ['id', 'enabled', 'name', 'match_type', 'app_ids', 'domains', 'category', 'dynamic_type', 'ul_kbps', 'dl_kbps', 'action', 'proto', 'ports']);
var callApplimitToggleRpc = decl('applimit_toggle', ['id', 'enabled']);
var callApplimitDeleteRpc = decl('applimit_delete', ['id']);
var callApplimitClearMibRpc = decl('applimit_clear_mib');

var callHostHintsRpc = rpc.declare({
	object: 'luci-rpc',
	method: 'getHostHints',
	expect: { '': {} },
	reject: false
});

function ensureCss() {
	var id = 'rtl9617c-qos-v2-css';
	if (document.getElementById(id))
		return;
	document.head.appendChild(E('link', {
		id: id,
		rel: 'stylesheet',
		href: L.resource('rtl9617c-qos-v2/common.css') + '?v=20261215a'
	}));
}

function badge(text, tone) {
	return E('span', { class: 'rq-badge ' + (tone ? 'rq-' + tone : '') }, [text]);
}

function queueTag(cos) {
	var c = Number(cos);
	if (c === -2) {
		return E('span', {
			class: 'rq-q-tag q-block',
			title: _('Blocked by App / Domain Blacklist (dropped by kernel DPI)')
		}, [_('Blocked')]);
	}
	if (!isFinite(c) || c < 0 || c > 7) {
		return E('span', {
			class: 'rq-q-tag q-audit',
			title: _('Audit only (tracked for hardware POL2 traffic & logs without overriding VoQ priority)')
		}, [_('Audit')]);
	}
	return E('span', { class: 'rq-q-tag q' + c }, ['Q' + c]);
}

function sourceLabel(src) {
	var map = {
		tls_sni: _('TLS SNI'),
		quic_sni: _('QUIC SNI'),
		http_host: _('HTTP Host'),
		audit_sni: _('Audit SNI'),
		audit_dns: _('DNS Query'),
		oaf_bytes: _('OAF Bytes'),
		oaf_overlap: _('OAF Priority'),
		oaf: _('OAF'),
		bt_dpi: _('Anti-BT DPI'),
		port_sig: _('Port Sig'),
		port_rule: _('Port Rule'),
		dns_set: _('DNS Set'),
		sni_dom: _('SNI Domain'),
		elephant: _('Elephant'),
		pps_guard: _('PPS Guard'),
		manual: _('Manual Pin'),
		exempt: _('Exempt'),
		nft_rule: _('Rule'),
		none: _('Default')
	};
	return map[src] || src || _('Default');
}

function card(title, badgeNode, body, extraClass) {
	return E('section', { class: 'rq-card' + (extraClass ? ' ' + extraClass : '') }, [
		E('div', { class: 'rq-card-head' }, [
			E('h3', {}, [title]),
			badgeNode || E('span')
		]),
		E('div', { class: 'rq-card-body' }, body)
	]);
}

function meterBar(used, total, noAlert) {
	var u = Number(used || 0);
	var t = Math.max(1, Number(total || 1));
	var pct = Math.min(100, Math.round((u / t) * 100));
	var cls = 'rq-meter' + (noAlert ? '' : (pct >= 90 ? ' is-danger' : pct >= 70 ? ' is-warn' : ''));
	return E('div', { class: cls, title: u + ' / ' + t }, [
		E('span', { style: 'width:' + pct + '%' })
	]);
}

function activeFlowSummary(count, total, note) {
	var c = Number(count || 0);
	var t = Number(total || 0);
	var pct = t > 0 ? Math.min(100, Math.round((c / t) * 100)) : 0;
	return [
		E('div', { class: 'rq-kpi' }, [
			_('%d active flows (%d%%)').format(c, pct)
		]),
		meterBar(c, Math.max(1, t), true),
		E('p', { class: 'rq-note' }, [note])
	];
}

function formatBytes(v) {
	if (v == null || !isFinite(Number(v)))
		return '—';
	var n = Number(v);
	var units = ['B', 'KiB', 'MiB', 'GiB', 'TiB'];
	var i = 0;
	while (n >= 1024 && i < units.length - 1) { n /= 1024; i++; }
	return n.toFixed(i ? 2 : 0) + ' ' + units[i];
}

function formatBps(bps) {
	if (bps == null || !isFinite(Number(bps)) || bps < 0)
		return '—';
	var n = Number(bps);
	if (n === 0)
		return '0 bps';
	var units = ['bps', 'Kbps', 'Mbps', 'Gbps'];
	var i = 0;
	while (n >= 1000 && i < units.length - 1) { n /= 1000; i++; }
	return n.toFixed(i ? 2 : 0) + ' ' + units[i];
}

function formatKbpsLimit(kbps) {
	var n = Number(kbps || 0);
	if (!isFinite(n) || n <= 0)
		return _('Unlimited (stats only)');
	if (n >= 1000000)
		return (n / 1000000).toFixed(2).replace(/\.00$/, '') + ' Gbps (' + n + ' kbps)';
	if (n >= 1000)
		return (n / 1000).toFixed(1).replace(/\.0$/, '') + ' Mbps (' + n + ' kbps)';
	return n + ' kbps';
}

function guideCard(title, tips) {
	return card(title || _('User Guide'), badge(_('Guide'), 'muted'), [
		E('ul', { class: 'rq-note', style: 'margin:0;padding-left:18px;line-height:1.8' },
			(tips || []).map(function(t) { return E('li', {}, [t]); }))
	]);
}

function validUnicastMac(val) {
	if (val == null || val === '')
		return _('Please enter a MAC address');
	var s = String(val).trim().toLowerCase();
	if (!/^([0-9a-f]{2}:){5}[0-9a-f]{2}$/.test(s))
		return _('MAC address must be in xx:xx:xx:xx:xx:xx format');
	if (s === '00:00:00:00:00:00' || s === 'ff:ff:ff:ff:ff:ff')
		return _('All-zero or broadcast MAC address is not allowed');
	if (parseInt(s.slice(0, 2), 16) & 1)
		return _('Multicast MAC address is not allowed');
	return true;
}

function normalizeHints(raw) {
	var out = {};
	var byIp = {};
	raw = raw || {};
	Object.keys(raw).forEach(function(mac) {
		var item = raw[mac] || {};
		var norm = String(mac).toLowerCase();
		var ips = L.toArray(item.ipaddrs || item.ipv4).concat(L.toArray(item.ip6addrs || item.ipv6));
		var rec = {
			mac: norm,
			name: item.name || '',
			ips: ips,
			label: norm + (item.name ? (' (' + item.name + (ips.length ? ' · ' + ips[0] : '') + ')') :
				(ips.length ? (' (' + ips[0] + ')') : ''))
		};
		out[norm] = rec;
		ips.forEach(function(ip) { byIp[String(ip).toLowerCase()] = rec; });
	});
	Object.defineProperty(out, '_byIp', { value: byIp, enumerable: false });
	return out;
}

function setupLivePage(title, subtitle, liveMount, onData, formNode, opts) {
	ensureCss();
	opts = opts || {};
	var interval = opts.interval || 3;
	var fetcher = opts.fetcher || callStatusRpc;
	var updatedEl = E('span', { class: 'rq-updated' }, [_('Loading…')]);
	var paused = false;
	var prevState = null;

	function refresh() {
		return fetcher().then(function(next) {
			var t = new Date();
			updatedEl.textContent = _('Updated at %s').format(t.toTimeString().slice(0, 8));
			onData(next, prevState);
			prevState = next;
		}).catch(function(err) {
			updatedEl.textContent = _('Read failed: %s').format(err && err.message ? err.message : err);
		});
	}

	var toggleBtn = E('button', {
		type: 'button',
		class: 'btn cbi-button',
		click: function() {
			paused = !paused;
			toggleBtn.textContent = paused ? _('Resume refresh') : _('Pause refresh');
			if (paused) poll.stop();
			else { poll.start(); refresh(); }
		}
	}, [_('Pause refresh')]);

	var applyBtn = opts.hideApply ? null : E('button', {
		type: 'button',
		class: 'btn cbi-button cbi-button-apply',
		click: function() {
			applyBtn.disabled = true;
			callApplyRpc().then(function(res) {
				applyBtn.disabled = false;
				if (!res || !res.ok)
					ui.addNotification(null, E('p', {}, [_('Applying QoS v2 rules returned error code: %s').format(String(res ? res.code : 'unknown'))]), 'warning');
				return refresh();
			}).catch(function(err) {
				applyBtn.disabled = false;
				ui.addNotification(null, E('p', {}, [_('Apply failed: %s').format(err.message || String(err))]), 'error');
			});
		}
	}, [_('Apply Rules Now')]);

	var extraBtns = (opts.extraControls || []).map(function(fn) { return fn(refresh); });

	poll.add(refresh, interval);
	refresh();

	return E('div', { class: 'rtlqos' }, [
		E('div', { class: 'rq-header' }, [
			E('div', {}, [
				E('p', { class: 'rq-eyebrow' }, [opts.eyebrow || _('RTL9617C Smart Hardware SQM v2 · First-Packet DPI + Full ASIC Offload')]),
				E('h2', {}, [title]),
				E('p', { class: 'rq-note' }, [subtitle])
			]),
			E('div', { class: 'rq-controls' }, [updatedEl, toggleBtn].concat(extraBtns).concat([applyBtn && L.hasViewPermission() ? applyBtn : null]))
		]),
		liveMount,
		formNode ? E('div', { class: 'rq-form' }, [formNode]) : null
	]);
}

return baseclass.extend({
	callStatus: callStatusRpc,
	callConntrack: callConntrackRpc,
	callRuleHitsDetail: callRuleHitsDetailRpc,
	callReclassify: callReclassifyRpc,
	callQuickHostLimit: callQuickHostLimitRpc,
	callQuickConsoleBoost: callQuickConsoleBoostRpc,
	callApplyQueuePreset: callApplyQueuePresetRpc,
	callResetCounters: callResetCountersRpc,
	callOafGet: callOafGetRpc,
	callOafSave: callOafSaveRpc,
	callOafReset: callOafResetRpc,
	callApply: callApplyRpc,
	callApplyPreset: callApplyPresetRpc,
	callClearHostMib: callClearHostMibRpc,
	callClearDosFlood: callClearDosFloodRpc,
	callAppCatalog: callAppCatalogRpc,
	callAppCatalogFull: callAppCatalogFullRpc,
	callAppCatalogSaveApp: callAppCatalogSaveAppRpc,
	callAppCatalogDeleteApp: callAppCatalogDeleteAppRpc,
	callAppCatalogImport: callAppCatalogImportRpc,
	callAppCatalogReset: callAppCatalogResetRpc,
	callApplyCatalogRules: callApplyCatalogRulesRpc,
	callAuditStatus: callAuditStatusRpc,
	callAuditEvents: callAuditEventsRpc,
	callAuditClear: callAuditClearRpc,
	callAuditSaveConfig: callAuditSaveConfigRpc,
	callAuditSetDeviceName: callAuditSetDeviceNameRpc,
	callAuditSetGroupRate: callAuditSetGroupRateRpc,
	callApplimitStatus: callApplimitStatusRpc,
	callApplimitSave: callApplimitSaveRpc,
	callApplimitToggle: callApplimitToggleRpc,
	callApplimitDelete: callApplimitDeleteRpc,
	callApplimitClearMib: callApplimitClearMibRpc,
	callHostHints: callHostHintsRpc,
	ensureCss: ensureCss,
	badge: badge,
	queueTag: queueTag,
	sourceLabel: sourceLabel,
	card: card,
	guideCard: guideCard,
	meterBar: meterBar,
	activeFlowSummary: activeFlowSummary,
	formatBytes: formatBytes,
	formatBps: formatBps,
	formatKbpsLimit: formatKbpsLimit,
	validUnicastMac: validUnicastMac,
	normalizeHints: normalizeHints,
	setupLivePage: setupLivePage
});
