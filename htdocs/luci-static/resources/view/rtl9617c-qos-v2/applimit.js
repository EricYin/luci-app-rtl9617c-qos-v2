'use strict';
'require dom';
'require rpc';
'require ui';
'require view';
'require rtl9617c-qos-v2.common as qos';

/* Resilient RPC fallbacks so a stale browser-cached common.js after sysupgrade never breaks the page. */
function alDecl(method, params) {
	var spec = { object: 'luci.rtl9617c-qos-v2', method: method, expect: { '': {} }, reject: true };
	if (params) spec.params = params;
	return rpc.declare(spec);
}
var callApplimitStatus = (qos && typeof qos.callApplimitStatus === 'function')
	? qos.callApplimitStatus : alDecl('applimit_status');
var callApplimitSave = (qos && typeof qos.callApplimitSave === 'function')
	? qos.callApplimitSave : alDecl('applimit_save', ['id', 'enabled', 'name', 'match_type', 'app_ids', 'domains', 'category', 'dynamic_type', 'ul_kbps', 'dl_kbps']);
var callApplimitToggle = (qos && typeof qos.callApplimitToggle === 'function')
	? qos.callApplimitToggle : alDecl('applimit_toggle', ['id', 'enabled']);
var callApplimitDelete = (qos && typeof qos.callApplimitDelete === 'function')
	? qos.callApplimitDelete : alDecl('applimit_delete', ['id']);
var callApplimitClearMib = (qos && typeof qos.callApplimitClearMib === 'function')
	? qos.callApplimitClearMib : alDecl('applimit_clear_mib');

var QUICK_PRESETS = [
	{
		key: 'aiyouteng',
		icon: '🎬',
		btnLabel: 'iQiyi / Youku / Tencent Video UL 2M',
		name: '爱优腾上行限速',
		match_type: 'apps',
		app_ids: ['04079', '04062', '04057'],
		domains: '71.am\niq.com\nqiyi.com\ncibntv.net\nv.smtcdns.com',
		ul_kbps: 2000,
		dl_kbps: 0
	},
	{
		key: 'shortvideo',
		icon: '📱',
		btnLabel: 'Short Video (Douyin / Kuaishou / Bilibili)',
		name: '短视频应用限速',
		match_type: 'apps',
		app_ids: ['04001', '04087', '04056'],
		domains: 'douyinvod.com\nbytevcloudcdn.com\nbilivideo.com\nhdslb.com',
		ul_kbps: 2000,
		dl_kbps: 20000
	},
	{
		key: 'cloudbulk',
		icon: '☁️',
		btnLabel: 'Cloud Drive & Xunlei Bulk Limit',
		name: '网盘与迅雷限速',
		match_type: 'apps',
		app_ids: ['22001', '21001'],
		domains: 'sandai.net\npcsdata.baidu.com',
		ul_kbps: 5000,
		dl_kbps: 50000
	},
	{
		key: 'btdpi',
		icon: '🧲',
		btnLabel: 'BitTorrent / P2P Limit',
		name: 'BT / P2P 硬件限速',
		match_type: 'dynamic',
		dynamic_type: 'bt_dpi',
		ul_kbps: 2000,
		dl_kbps: 20000
	},
	{
		key: 'single_domain',
		icon: '🌐',
		btnLabel: 'Custom Domain Limit',
		name: '',
		match_type: 'domain',
		domains: '',
		ul_kbps: 2000,
		dl_kbps: 0
	}
];

function fmtKbpsCompact(kbps) {
	var n = Number(kbps || 0);
	if (!isFinite(n) || n <= 0) return '';
	if (n >= 1000000) return (n / 1000000).toFixed(2).replace(/\.?0+$/, '') + ' Gbps';
	if (n >= 1000) return (n / 1000).toFixed(2).replace(/\.?0+$/, '') + ' Mbps';
	return Math.round(n) + ' kbps';
}

function parseDomainsClient(raw) {
	var out = [];
	var seen = {};
	String(raw || '').split(/[\r\n,;\s]+/).forEach(function(tok) {
		var s = tok.trim();
		if (!s || s.charAt(0) === '#') return;
		s = s.replace(/^(DOMAIN-SUFFIX|DOMAIN-KEYWORD|DOMAIN|HOST-SUFFIX|HOST),/i, '');
		s = s.replace(/^https?:\/\//i, '');
		var slash = s.indexOf('/');
		if (slash >= 0) s = s.slice(0, slash);
		var colon = s.indexOf(':');
		if (colon >= 0) s = s.slice(0, colon);
		s = s.replace(/^(\*\.|\+\.|\.)+/, '').toLowerCase();
		if (s.length >= 3 && s.indexOf('.') > 0 && /^[a-z0-9._-]+$/.test(s) && !seen[s]) {
			seen[s] = true;
			out.push(s);
		}
	});
	return out;
}

function matchTypeLabel(mt) {
	if (mt === 'domain') return _('Custom Domain');
	if (mt === 'apps') return _('App / Combo');
	if (mt === 'category') return _('App Category');
	if (mt === 'dynamic') return _('Dynamic DPI');
	return _('POL2 Group');
}

function computeRuleRates(next, prev) {
	var out = {};
	var totUl = 0, totDl = 0;
	if (!next || !prev)
		return { byGrp: out, totalUl: 0, totalDl: 0 };
	var dtMs = Number(next.uptime_ms || 0) - Number(prev.uptime_ms || 0);
	if (!isFinite(dtMs) || dtMs < 500 || dtMs > 60000)
		return { byGrp: out, totalUl: 0, totalDl: 0 };

	var prevByGrp = (prev.audit_mib && prev.audit_mib.by_grp) || {};
	var curGroups = (next.audit_mib && next.audit_mib.groups) || [];
	var dtSec = dtMs / 1000;

	curGroups.forEach(function(g) {
		var p = prevByGrp[String(g.grp)];
		if (!p) return;
		var dUl = Math.max(0, Number(g.ul_bytes || 0) - Number(p.ul_bytes || 0));
		var dDl = Math.max(0, Number(g.dl_bytes || 0) - Number(p.dl_bytes || 0));
		var ulBps = (dUl * 8) / dtSec;
		var dlBps = (dDl * 8) / dtSec;
		out[String(g.grp)] = { ul: ulBps, dl: dlBps };
		if (Number(g.ul_kbps || 0) > 0 || Number(g.dl_kbps || 0) > 0) {
			totUl += ulBps;
			totDl += dlBps;
		}
	});
	return { byGrp: out, totalUl: totUl, totalDl: totDl };
}

return view.extend({
	load: function() {
		return Promise.all([
			callApplimitStatus().catch(function() { return null; }),
			qos.callAppCatalog().catch(function() { return { categories: [], apps: [] }; })
		]);
	},

	render: function(loaded) {
		var initData = loaded[0] || {};
		var catalog = loaded[1] || { categories: [], apps: [] };
		var categories = catalog.categories || [];
		var apps = catalog.apps || [];
		var catById = {};
		var appById = {};
		categories.forEach(function(c) { catById[c.id] = c; });
		apps.forEach(function(a) { appById[a.id] = a; });

		var state = {
			data: initData,
			prevData: null,
			rates: { byGrp: {}, totalUl: 0, totalDl: 0 },
			busy: false
		};
		var canWrite = L.hasViewPermission();
		var liveMount = E('div');
		var triggerRefresh = null;

		function openRuleModal(initial, isEdit) {
			if (!canWrite) return;
			var draft = {
				id: isEdit ? String(initial.id || '') : '',
				enabled: initial && initial.enabled !== false,
				name: String((initial && initial.name) || ''),
				match_type: (initial && initial.match_type) || 'domain',
				app_ids: Array.isArray(initial && initial.app_ids) ? initial.app_ids.slice() : [],
				domains: Array.isArray(initial && initial.domains) ? initial.domains.join('\n') : String((initial && initial.domains) || ''),
				category: (initial && initial.category) || 'video_live',
				dynamic_type: (initial && initial.dynamic_type) || 'bt_dpi',
				ul_mbps: (initial && Number(initial.ul_kbps || 0) > 0) ? String(Number((Number(initial.ul_kbps) / 1000).toFixed(3))) : '0',
				dl_mbps: (initial && Number(initial.dl_kbps || 0) > 0) ? String(Number((Number(initial.dl_kbps) / 1000).toFixed(3))) : '0',
				appQuery: '',
				appCat: '',
				saving: false,
				error: ''
			};
			if (draft.match_type === 'legacy')
				draft.match_type = 'domain';

			var modalBody = E('div', { class: 'rq-cat-modal rq-applim-modal' });

			function renderModalBody() {
				var nameInp = E('input', {
					type: 'text',
					maxlength: '48',
					value: draft.name,
					placeholder: _('e.g., iQiyi/Youku/Tencent UL 2M, or Baidu Cloud Limit'),
					input: function(ev) { draft.name = ev.target.value; }
				});

				/* Segmented match mode selector (reuses native .rq-cat-tabs/.rq-cat-tab) */
				var modeBtns = [
					{ id: 'domain', label: _('Custom Domain(s)') },
					{ id: 'apps', label: _('Select Apps (Multi-Select)') },
					{ id: 'category', label: _('App Category') },
					{ id: 'dynamic', label: _('Dynamic (BT / Elephant)') }
				].map(function(m) {
					return E('button', {
						type: 'button',
						class: 'rq-cat-tab' + (draft.match_type === m.id ? ' is-active' : ''),
						click: function() {
							draft.match_type = m.id;
							draft.error = '';
							renderModalBody();
						}
					}, [m.label]);
				});

				/* Mode-specific target section */
				var targetSection = null;
				if (draft.match_type === 'domain') {
					var domCountEl = E('div', { class: 'rq-applim-hint' });
					var updateDomCount = function() {
						var parsed = parseDomainsClient(draft.domains);
						domCountEl.textContent = parsed.length
							? _('Parsed %d valid domain suffixes (auto-matches all subdomains).').format(parsed.length)
							: _('Enter one or more domains (e.g., iqiyi.com, youku.com, v.qq.com, mirrors.tuna.tsinghua.edu.cn).');
					};
					updateDomCount();
					var domArea = E('textarea', {
						rows: '4',
						placeholder: _('One per line or space/comma separated, e.g.:\niqiyi.com\nyouku.com\nv.qq.com'),
						input: function(ev) {
							draft.domains = ev.target.value;
							updateDomCount();
						}
					}, [draft.domains]);
					targetSection = E('div', { class: 'rq-cat-field' }, [
						E('label', {}, [_('Target Domains (TLS SNI / QUIC SNI / HTTP Host Suffix)')]),
						domArea,
						domCountEl
					]);
				} else if (draft.match_type === 'apps') {
					var selSet = {};
					draft.app_ids.forEach(function(id) { selSet[id] = true; });

					var selectedChips = E('div', { class: 'rq-applim-chips' });
					var pickerList = E('div', { class: 'rq-applim-picker' });
					var composing = false;

					function toggleAppId(aid) {
						if (selSet[aid]) {
							delete selSet[aid];
							draft.app_ids = draft.app_ids.filter(function(x) { return x !== aid; });
						} else {
							selSet[aid] = true;
							draft.app_ids.push(aid);
						}
						refreshChipsAndList();
					}

					function refreshChipsAndList() {
						/* Selected chips */
						var chipNodes = draft.app_ids.map(function(aid) {
							var a = appById[aid];
							var lbl = a ? _(a.name) : aid;
							return E('span', { class: 'rq-applim-chip' }, [
								lbl,
								E('button', {
									type: 'button',
									title: _('Remove'),
									click: function() { toggleAppId(aid); }
								}, ['×'])
							]);
						});
						if (!chipNodes.length)
							chipNodes.push(E('span', { class: 'rq-applim-hint' }, [_('No apps selected yet. Check one or more apps below (e.g., iQiyi + Youku + Tencent Video).')]));
						dom.content(selectedChips, chipNodes);

						/* Filter catalog apps (checked apps pinned to top so selections stay visible) */
						var q = (draft.appQuery || '').trim().toLowerCase();
						var filtered = apps.filter(function(a) {
							if (draft.appCat && a.cat !== draft.appCat) return false;
							if (!q) return true;
							var cname = (catById[a.cat] && catById[a.cat].name) ? _(catById[a.cat].name) : (a.cat || '');
							return String(a.name || '').toLowerCase().indexOf(q) >= 0 ||
								String(_(a.name || '')).toLowerCase().indexOf(q) >= 0 ||
								String(a.id || '').toLowerCase().indexOf(q) >= 0 ||
								String(cname).toLowerCase().indexOf(q) >= 0;
						});
						if (draft.app_ids.length) {
							filtered.sort(function(a, b) {
								var sa = selSet[a.id] ? 0 : 1;
								var sb = selSet[b.id] ? 0 : 1;
								return sa - sb;
							});
						}

						var rows = filtered.slice(0, 80).map(function(a) {
							var checked = !!selSet[a.id];
							var cname = (catById[a.cat] && catById[a.cat].name) ? _(catById[a.cat].name) : a.cat;
							var cb = E('input', {
								type: 'checkbox',
								checked: checked ? 'checked' : null,
								click: function(ev) { ev.stopPropagation(); },
								change: function() { toggleAppId(a.id); }
							});
							return E('div', {
								class: 'rq-applim-pick-row' + (checked ? ' is-sel' : ''),
								click: function() { toggleAppId(a.id); }
							}, [
								cb,
								E('span', { class: 'rq-applim-pick-name' }, [a.name ? _(a.name) : a.id]),
								E('span', { class: 'rq-applim-pick-meta' }, [
									_('%s · %d domains / %d ports').format(cname, a.d_cnt || 0, (a.t_cnt || 0) + (a.u_cnt || 0))
								])
							]);
						});
						if (!rows.length)
							rows.push(E('div', { class: 'rq-applim-pick-empty' }, [_('No matching applications found.')]));
						else if (filtered.length > 80)
							rows.push(E('div', { class: 'rq-applim-pick-empty' }, [_('Showing first 80 of %d matches — type to narrow down.').format(filtered.length)]));
						dom.content(pickerList, rows);
					}

					var catFilter = E('select', {
						change: function(ev) { draft.appCat = ev.target.value; refreshChipsAndList(); }
					}, [E('option', { value: '' }, [_('All Categories (%d)').format(apps.length)])].concat(categories.map(function(c) {
						return E('option', { value: c.id, selected: draft.appCat === c.id ? 'selected' : null }, [
							(c.name ? _(c.name) : c.id) + ' (' + (c.count || 0) + ')'
						]);
					})));

					var searchInp = E('input', {
						type: 'search',
						value: draft.appQuery,
						placeholder: _('Search apps, e.g., 爱奇艺 / 优酷 / 腾讯视频 / 抖音 / 百度网盘…'),
						compositionstart: function() { composing = true; },
						compositionend: function(ev) { composing = false; draft.appQuery = ev.target.value; refreshChipsAndList(); },
						input: function(ev) { if (composing) return; draft.appQuery = ev.target.value; refreshChipsAndList(); }
					});

					var extraDomInp = E('textarea', {
						rows: '2',
						style: 'min-height:54px',
						placeholder: _('Optional: add extra CDN/PCDN domains to share the same rate-limit pool (e.g., 71.am, v.smtcdns.com)'),
						input: function(ev) { draft.domains = ev.target.value; }
					}, [draft.domains]);

					refreshChipsAndList();
					targetSection = E('div', { class: 'rq-applim-apps-box' }, [
						E('div', { class: 'rq-cat-field' }, [
							E('label', {}, [_('Selected Apps (Share One Hardware POL2 Rate Pool)')]),
							selectedChips
						]),
						E('div', { class: 'rq-cat-toolbar' }, [catFilter, searchInp]),
						pickerList,
						E('div', { class: 'rq-cat-field' }, [
							E('label', {}, [_('Extra Custom Domains (Optional)')]),
							extraDomInp
						])
					]);
				} else if (draft.match_type === 'category') {
					var catSel = E('select', {
						change: function(ev) { draft.category = ev.target.value; }
					}, categories.map(function(c) {
						return E('option', { value: c.id, selected: draft.category === c.id ? 'selected' : null }, [
							_('%s (%d apps)').format(c.name ? _(c.name) : c.id, c.count || 0)
						]);
					}).concat([
						E('option', { value: 'custom', selected: draft.category === 'custom' ? 'selected' : null }, [_('Custom Category')])
					]));
					targetSection = E('div', { class: 'rq-cat-field' }, [
						E('label', {}, [_('Target Application Category (Uses Built-in POL2 Slots 1–10)')]),
						catSel,
						E('div', { class: 'rq-applim-hint' }, [_('Applies a shared hardware cap to all apps in this category without consuming any of the 14 custom app/domain slots.')])
					]);
				} else {
					var dynSel = E('select', {
						change: function(ev) { draft.dynamic_type = ev.target.value; }
					}, [
						E('option', { value: 'bt_dpi', selected: draft.dynamic_type === 'bt_dpi' ? 'selected' : null }, [_('BitTorrent / DHT / uTP Auto-Detection (POL2 #25)')]),
						E('option', { value: 'elephant', selected: draft.dynamic_type === 'elephant' ? 'selected' : null }, [_('Elephant Bulk Transfers Auto-Detection (POL2 #26)')])
					]);
					targetSection = E('div', { class: 'rq-cat-field' }, [
						E('label', {}, [_('Target Kernel Dynamic DPI Engine')]),
						dynSel,
						E('div', { class: 'rq-applim-hint' }, [_('Rate-limits dynamically detected BT/P2P or large bulk flows directly in hardware (does not consume the 14 custom slots).')])
					]);
				}

				/* Rate inputs + crisp pill presets (sync active state live without losing input focus) */
				var ulPillSpecs = [0, 1, 2, 5, 10, 20, 50];
				var dlPillSpecs = [0, 2, 5, 10, 20, 50, 100];
				var ulPresets = [];
				var dlPresets = [];
				function syncPills(btns, specs, valStr) {
					var cur = String(Number(valStr || 0));
					btns.forEach(function(b, idx) {
						if (b && b.classList)
							b.classList.toggle('is-active', String(specs[idx]) === cur);
					});
				}
				var ulInp = E('input', {
					type: 'number', min: '0', max: '32767', step: 'any',
					value: draft.ul_mbps,
					placeholder: _('0 = unlimited (e.g. 2)'),
					input: function(ev) { draft.ul_mbps = ev.target.value; syncPills(ulPresets, ulPillSpecs, draft.ul_mbps); }
				});
				var dlInp = E('input', {
					type: 'number', min: '0', max: '32767', step: 'any',
					value: draft.dl_mbps,
					placeholder: _('0 = unlimited (e.g. 20)'),
					input: function(ev) { draft.dl_mbps = ev.target.value; syncPills(dlPresets, dlPillSpecs, draft.dl_mbps); }
				});

				ulPresets = ulPillSpecs.map(function(m) {
					var isCur = String(Number(draft.ul_mbps || 0)) === String(m);
					return E('button', {
						type: 'button',
						class: 'rq-applim-pill' + (isCur ? ' is-active' : ''),
						click: function() { draft.ul_mbps = String(m); ulInp.value = String(m); syncPills(ulPresets, ulPillSpecs, draft.ul_mbps); }
					}, [m === 0 ? _('Unlimited') : (m + 'M')]);
				});
				dlPresets = dlPillSpecs.map(function(m) {
					var isCur = String(Number(draft.dl_mbps || 0)) === String(m);
					return E('button', {
						type: 'button',
						class: 'rq-applim-pill' + (isCur ? ' is-active' : ''),
						click: function() { draft.dl_mbps = String(m); dlInp.value = String(m); syncPills(dlPresets, dlPillSpecs, draft.dl_mbps); }
					}, [m === 0 ? _('Unlimited') : (m + 'M')]);
				});

				var errBox = draft.error ? E('div', { class: 'rq-cat-result is-error' }, [draft.error]) : null;

				var saveBtn = E('button', {
					type: 'button',
					class: 'btn cbi-button cbi-button-apply',
					disabled: draft.saving ? 'disabled' : null,
					click: function() {
						if (draft.saving) return;
						var ulK = Math.max(0, Math.min(32767999, Math.round((parseFloat(draft.ul_mbps) || 0) * 1000)));
						var dlK = Math.max(0, Math.min(32767999, Math.round((parseFloat(draft.dl_mbps) || 0) * 1000)));

						if (draft.match_type === 'domain' && parseDomainsClient(draft.domains).length === 0) {
							draft.error = _('Please enter at least one valid domain (e.g., iqiyi.com).');
							renderModalBody();
							return;
						}
						if (draft.match_type === 'apps' && draft.app_ids.length === 0 && parseDomainsClient(draft.domains).length === 0) {
							draft.error = _('Please select at least one application or enter a custom domain.');
							renderModalBody();
							return;
						}

						draft.saving = true;
						draft.error = '';
						renderModalBody();

						callApplimitSave(
							draft.id,
							draft.enabled,
							draft.name.trim(),
							draft.match_type,
							draft.app_ids.join(' '),
							draft.domains,
							draft.category,
							draft.dynamic_type,
							ulK,
							dlK
						).then(function(res) {
							draft.saving = false;
							if (!res || !res.ok) {
								draft.error = (res && res.error) ? _(res.error) : _('Failed to save rate-limit rule');
								renderModalBody();
								return;
							}
							ui.hideModal();
							ui.addNotification(null, E('p', {}, [
								res.fast_path
									? _('Hardware rate limit updated live in ASIC (<5 ms, zero disconnection).')
									: _('App/domain hardware rate-limit rule saved and synced to kernel DPI + L3TE POL2 ASIC.')
							]), 'info');
							if (triggerRefresh) triggerRefresh();
						}).catch(function(err) {
							draft.saving = false;
							draft.error = _('Save failed: %s').format(err && err.message ? err.message : String(err));
							renderModalBody();
						});
					}
				}, [draft.saving ? _('Applying…') : _('Save & Apply to ASIC')]);

				dom.content(modalBody, [
					E('div', { class: 'rq-cat-field' }, [
						E('label', {}, [_('Rule Name (Optional — auto-generated if empty)')]),
						nameInp
					]),
					E('div', { class: 'rq-cat-tabs' }, modeBtns),
					targetSection,
					E('div', { class: 'rq-applim-rate-grid' }, [
						E('div', { class: 'rq-cat-field' }, [
							E('label', {}, [_('Upload Limit (Mbps) · 0 = Unlimited')]),
							ulInp,
							E('div', { class: 'rq-applim-pills' }, ulPresets)
						]),
						E('div', { class: 'rq-cat-field' }, [
							E('label', {}, [_('Download Limit (Mbps) · 0 = Unlimited')]),
							dlInp,
							E('div', { class: 'rq-applim-pills' }, dlPresets)
						])
					]),
					E('div', { class: 'rq-applim-hint' }, [
						_('Enforced directly by the RTL9617C L3TE POL2 hardware token bucket at 0% steady-state CPU. Active connections are seamlessly re-bound without dropping TCP/QUIC sessions.')
					]),
					errBox,
					E('div', { class: 'rq-cat-footer' }, [
						E('span'),
						E('div', { style: 'display:flex;gap:8px;flex-wrap:wrap' }, [
							E('button', { type: 'button', class: 'btn cbi-button', click: function() { ui.hideModal(); } }, [_('Cancel')]),
							saveBtn
						])
					])
				]);
			}

			renderModalBody();
			ui.showModal(isEdit ? _('Edit App / Domain Hardware Rate Limit') : _('Add App / Domain Hardware Rate Limit'), [modalBody]);
		}

		function renderLive() {
			var d = state.data || {};
			var mib = d.audit_mib || {};
			var dpi = d.dpi || {};
			var fe = d.fe_summary || {};
			var rules = d.rules || [];
			var activeLimitedCnt = 0;
			var totalDrops = 0;
			rules.forEach(function(r) {
				if (r.enabled && (r.ul_kbps > 0 || r.dl_kbps > 0))
					activeLimitedCnt++;
				totalDrops += Number(r.drop_pkts || 0);
			});

			var qosPausedBanner = (d.qos_enabled === false) ? E('div', { class: 'rq-cat-result is-error', style: 'margin-bottom:14px' }, [
				E('strong', {}, [_('Master QoS Service is Disabled: ')]),
				_('App & domain hardware rate limits are paused while Master Smart SQM v2 is off. Enable it in Live SQM Cockpit or Per-Device Rate Limiting.')
			]) : null;

			/* KPI Row */
			var engineTone = !mib.available ? 'danger' : (mib.enabled ? 'good' : 'warn');
			var engineBadge = !mib.available ? _('Kernel POL2 Offline') : (mib.enabled ? _('POL2 ASIC Ready') : _('Standby'));
			var k1 = qos.card(_('Active App & Domain Limits'), qos.badge(engineBadge, engineTone), [
				E('div', { class: 'rq-kpi' }, [
					_('%d active (%d total)').format(activeLimitedCnt, rules.length)
				]),
				E('p', { class: 'rq-note' }, [
					_('DPI rules loaded: %d domains · %d port/byte sigs · QUIC SNI: %s').format(
						dpi.dom_rules || 0,
						dpi.sig_rules || 0,
						dpi.audit_quic ? _('On') : _('Off')
					)
				])
			]);

			var slotsUsed = Number(d.custom_slots_used || 0);
			var slotsMax = Number(d.custom_slots_max || 14);
			var k2 = qos.card(_('Custom App / Domain Hardware Slots'), qos.badge(_('POL2 #11 – #24'), slotsUsed >= 12 ? 'warn' : 'good'), [
				E('div', { class: 'rq-kpi' }, [_('%d / %d slots used').format(slotsUsed, slotsMax)]),
				qos.meterBar(slotsUsed, slotsMax),
				E('p', { class: 'rq-note' }, [
					_('Each custom domain or multi-app combo rule gets 1 dedicated bidirectional POL2 pool (UL + DL). Category & BT/Elephant rules use separate built-in slots.')
				])
			]);

			var clearBtn = (canWrite && mib.available) ? E('button', {
				type: 'button',
				class: 'btn cbi-button rq-btn-sm',
				click: function() {
					callApplimitClearMib().then(function() {
						ui.addNotification(null, E('p', {}, [_('Cleared POL2 hardware traffic and drop counters.')]), 'info');
						if (triggerRefresh) triggerRefresh();
					});
				}
			}, [_('Clear Counters')]) : null;

			var k3 = qos.card(_('Throttled Traffic & ASIC Drops'), clearBtn || qos.badge(_('0% Steady CPU'), 'good'), [
				E('div', { class: 'rq-kpi' }, [
					'↑ ' + qos.formatBps(state.rates.totalUl) + ' / ↓ ' + qos.formatBps(state.rates.totalDl)
				]),
				E('p', { class: 'rq-note' }, [
					_('Hardware rate-limit drops: %d pkts · Offloaded POL2 flows: %d / %d').format(
						totalDrops || mib.total_drop_pkts || 0,
						fe.pol2_bound || 0,
						fe.total || 0
					)
				])
			]);

			/* Quick Scenario Presets + Add Button */
			var presetBtns = QUICK_PRESETS.map(function(p) {
				return E('button', {
					type: 'button',
					class: 'btn cbi-button rq-btn-sm',
					click: function() { openRuleModal(p, false); }
				}, [p.icon + ' ' + _(p.btnLabel)]);
			});

			var addBtn = canWrite ? E('button', {
				type: 'button',
				class: 'btn cbi-button cbi-button-apply rq-btn-sm',
				click: function() { openRuleModal({ match_type: 'domain', ul_kbps: 2000, dl_kbps: 0 }, false); }
			}, [_('+ Add App / Domain Limit')]) : null;

			var presetCard = canWrite ? qos.card(_('Quick Rate-Limit Presets'), addBtn, [
				E('div', { class: 'rq-applim-presets' }, presetBtns),
				E('p', { class: 'rq-note', style: 'margin:8px 0 0' }, [
					_('Click any preset to pre-fill apps/domains & speed cap (editable before applying), or click "+ Add App / Domain Limit" for any custom domain or multi-app combo.')
				])
			]) : null;

			/* Rules Table */
			var rows = rules.map(function(r) {
				var grpRate = r.grp > 0 ? (state.rates.byGrp[String(r.grp)] || { ul: 0, dl: 0 }) : { ul: 0, dl: 0 };
				var ulText = fmtKbpsCompact(r.ul_kbps);
				var dlText = fmtKbpsCompact(r.dl_kbps);
				var chips = [];
				if (r.match_type === 'apps') {
					(r.app_names || []).slice(0, 4).forEach(function(an) {
						chips.push(E('span', { class: 'rq-cat-chip' }, [_(an)]));
					});
					if ((r.app_names || []).length > 4)
						chips.push(E('span', { class: 'rq-cat-chip' }, ['+' + (r.app_names.length - 4)]));
					if (r.resolved_domain_count > 0 || r.port_count > 0)
						chips.push(E('span', { class: 'rq-cat-chip rq-mono' }, [_('%d domains · %d ports').format(r.resolved_domain_count || 0, r.port_count || 0)]));
				} else if (r.match_type === 'domain') {
					(r.resolved_domains_preview || r.domains || []).slice(0, 4).forEach(function(dm) {
						chips.push(E('span', { class: 'rq-cat-chip rq-mono' }, [dm]));
					});
					if ((r.resolved_domain_count || 0) > 4)
						chips.push(E('span', { class: 'rq-cat-chip' }, [_('+%d domains').format(r.resolved_domain_count - 4)]));
				} else {
					chips.push(E('span', { class: 'rq-cat-chip' }, [_(r.target_summary || r.category || r.dynamic_type || r.legacy_label || '—')]));
				}

				var toggleCb = E('input', {
					type: 'checkbox',
					checked: r.enabled ? 'checked' : null,
					disabled: !canWrite ? 'disabled' : null,
					change: function(ev) {
						var want = !!ev.target.checked;
						toggleCb.disabled = true;
						callApplimitToggle(r.id, want).then(function(res) {
							toggleCb.disabled = false;
							if (!res || !res.ok) {
								ev.target.checked = !want;
								ui.addNotification(null, E('p', {}, [_('Toggle failed: %s').format((res && res.error) || '')]), 'error');
								return;
							}
							if (triggerRefresh) triggerRefresh();
						}).catch(function(err) {
							toggleCb.disabled = false;
							ev.target.checked = !want;
							ui.addNotification(null, E('p', {}, [err.message || String(err)]), 'error');
						});
					}
				});

				var hwSlotEl = (r.enabled && r.grp > 0)
					? E('div', { class: 'rq-mono' }, [
						E('strong', {}, ['POL2 #' + r.grp]),
						E('div', { class: 'rq-note', style: 'margin:2px 0 0;font-size:11px' }, [
							'UL ' + r.pol2_ul + ' / DL ' + r.pol2_dl
						])
					])
					: E('span', { class: 'rq-note', style: 'margin:0' }, [r.enabled ? _('Waiting Apply') : _('Disabled')]);

				var dropTot = Number(r.drop_pkts || 0);
				var dropNote = dropTot > 0
					? E('div', { class: 'rq-applim-drop' }, [
						_('HW dropped: %d pkts (↑%d / ↓%d)').format(dropTot, r.ul_drop || 0, r.dl_drop || 0)
					])
					: null;

				return E('tr', { style: r.enabled ? '' : 'opacity:0.58' }, [
					E('td', { style: 'text-align:center' }, [toggleCb]),
					E('td', { class: 'rq-wrap' }, [
						E('div', { style: 'display:flex;align-items:center;gap:6px;flex-wrap:wrap' }, [
							E('strong', {}, [r.name || r.id]),
							E('span', { class: 'rq-dev-src' + (r.match_type === 'domain' ? ' is-dhcp' : (r.match_type === 'apps' ? ' is-alias' : '')) }, [matchTypeLabel(r.match_type)])
						]),
						E('div', { class: 'rq-cat-chips', style: 'margin-top:4px' }, chips)
					]),
					E('td', {}, [hwSlotEl]),
					E('td', { class: 'rq-mono' }, [
						ulText ? E('span', { class: 'rq-limit-tag' }, ['↑ ' + ulText]) : E('span', { class: 'rq-note', style: 'margin:0' }, [_('Unlimited')])
					]),
					E('td', { class: 'rq-mono' }, [
						dlText ? E('span', { class: 'rq-limit-tag' }, ['↓ ' + dlText]) : E('span', { class: 'rq-note', style: 'margin:0' }, [_('Unlimited')])
					]),
					E('td', { class: 'rq-mono' }, [
						E('div', { style: grpRate.ul > 0 ? 'color:var(--rq-accent);font-weight:600' : 'color:var(--rq-muted)' }, ['↑ ' + qos.formatBps(grpRate.ul)]),
						E('div', { style: grpRate.dl > 0 ? 'color:var(--rq-good);font-weight:600' : 'color:var(--rq-muted)' }, ['↓ ' + qos.formatBps(grpRate.dl)])
					]),
					E('td', { class: 'rq-mono' }, [
						E('div', {}, ['↑ ' + qos.formatBytes(r.ul_bytes || 0) + ' / ↓ ' + qos.formatBytes(r.dl_bytes || 0)]),
						dropNote
					]),
					canWrite ? E('td', {}, [
						E('div', { style: 'display:flex;gap:6px;flex-wrap:wrap' }, [
							E('button', {
								type: 'button',
								class: 'btn cbi-button rq-btn-sm',
								click: function() { openRuleModal(r, true); }
							}, [_('Edit')]),
							E('button', {
								type: 'button',
								class: 'btn cbi-button cbi-button-remove rq-btn-sm',
								click: function() {
									if (!window.confirm(_('Delete app/domain rate limit "%s"?').format(r.name || r.id)))
										return;
									callApplimitDelete(r.id).then(function(res) {
										if (!res || !res.ok) {
											ui.addNotification(null, E('p', {}, [_('Delete failed: %s').format((res && res.error) || '')]), 'error');
											return;
										}
										ui.addNotification(null, E('p', {}, [_('Removed rate limit "%s" from ASIC.').format(r.name || r.id)]), 'info');
										if (triggerRefresh) triggerRefresh();
									}).catch(function(err) {
										ui.addNotification(null, E('p', {}, [err.message || String(err)]), 'error');
									});
								}
							}, [_('Delete')])
						])
					]) : null
				]);
			});

			if (!rows.length) {
				rows.push(E('tr', {}, [
					E('td', { colspan: canWrite ? 8 : 7, class: 'rq-note' }, [
						_('No app or domain hardware rate limits configured yet. Pick a quick preset above (e.g., "iQiyi / Youku / Tencent Video UL 2M") or click "+ Add App / Domain Limit" to throttle any domain or app at 0% CPU.')
					])
				]));
			}

			var tableCard = qos.card(_('App & Domain Hardware Rate-Limit Rules (L3TE POL2)'),
				qos.badge(_('%d rules').format(rules.length), activeLimitedCnt > 0 ? 'good' : ''),
				[
					E('div', { class: 'rq-table-wrap' }, [
						E('table', { class: 'rq-table' }, [
							E('thead', {}, [
								E('tr', {}, [
									E('th', { style: 'width:48px;text-align:center' }, [_('On')]),
									E('th', {}, [_('Rule & Matched Apps / Domains')]),
									E('th', {}, [_('Hardware Pool')]),
									E('th', {}, [_('Upload Limit')]),
									E('th', {}, [_('Download Limit')]),
									E('th', {}, [_('Live Speed')]),
									E('th', {}, [_('Total Traffic & Drops')]),
									canWrite ? E('th', {}, [_('Action')]) : null
								])
							]),
							E('tbody', {}, rows)
						])
					])
				]);

			dom.content(liveMount, [
				qosPausedBanner,
				qos.guideCard(_('How to Use (App & Domain Hardware Rate Limiting)'), [
					_('1. Click a Quick Preset (e.g., "iQiyi / Youku / Tencent Video UL 2M") or "+ Add App / Domain Limit" to throttle any single domain, domain list, single app, or multi-app combo flowing through the ONU.'),
					_('2. All domains and apps inside one rule share a single RTL9617C L3TE POL2 hardware token bucket (e.g. combining iQiyi + Youku + Tencent Video caps their combined upload to exactly 2 Mbps at 0% steady-state CPU).'),
					_('3. Domain matching works via kernel first-packet TLS SNI, QUIC v1/v2 SNI, and HTTP Host inspection (DoH-proof, auto-matches subdomains), and stacks orthogonally with Per-Device Rate Limiting (POL1) and 8-VoQ priorities (Q0–Q7).')
				]),
				E('div', { class: 'rq-grid' }, [k1, k2, k3]),
				presetCard,
				tableCard
			]);
		}

		renderLive();

		var pageEl = qos.setupLivePage(
			_('App & Domain Hardware Rate Limiting'),
			_('Rate-limit any domain, single app, or multi-app combo (e.g. iQiyi / Youku / Tencent Video upload cap) directly in the RTL9617C L3TE POL2 ASIC at 0% steady-state CPU.'),
			liveMount,
			function(next) {
				if (next && next.ok) {
					state.rates = computeRuleRates(next, state.data);
					state.prevData = state.data;
					state.data = next;
					renderLive();
				}
			},
			null,
			{
				interval: 4,
				fetcher: function() { return callApplimitStatus(); },
				extraControls: [
					function(refresh) {
						triggerRefresh = refresh;
						return E('a', {
							href: L.url('admin/network/rtl9617c_qos_v2/hosts'),
							class: 'btn cbi-button rq-btn-sm'
						}, [_('Per-Device Limits ↗')]);
					}
				]
			}
		);
		/* Ensure latest common.css cache-buster even if browser held an older common.js */
		var cssLink = document.getElementById('rtl9617c-qos-v2-css');
		var wantHref = L.resource('rtl9617c-qos-v2/common.css') + '?v=20261129b';
		if (cssLink && cssLink.getAttribute('href') !== wantHref)
			cssLink.setAttribute('href', wantHref);
		return pageEl;
	}
});
