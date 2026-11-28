'use strict';
'require dom';
'require form';
'require uci';
'require ui';
'require view';
'require rtl9617c-qos-v2.common as qos';

return view.extend({
	load: function() {
		return Promise.all([
			uci.load('rtl9617c_qos_v2'),
			qos.callOafGet().catch(function() { return { ok: false, text: '' }; }),
			qos.callAppCatalog().catch(function() { return { categories: [], apps: [] }; }),
			qos.callHostHints().catch(function() { return {}; })
		]);
	},

	render: function(loaded) {
		var oafInit = loaded[1] || {};
		var catalog = loaded[2] || { categories: [], apps: [] };
		var hints = qos.normalizeHints(loaded[3]);
		var liveMount = E('div');
		var oafArea = E('textarea', { class: 'rq-oaf-area', spellcheck: 'false' }, [oafInit.text || '']);
		var oafBadge = E('span', { class: 'rq-badge rq-info' }, [
			_('%d domains · %d byte sigs · %d apps').format(oafInit.dom_count || 0, oafInit.sig_count || 0, oafInit.app_count || 0)
		]);
		var oafMsg = E('div', { class: 'rq-note' }, [
			oafInit.custom ? _('Active file: %s (custom)').format(oafInit.path || '/etc/rtl9617c-qos-v2/custom_oaf.cfg')
				: _('Active file: built-in defaults (saving creates /etc/rtl9617c-qos-v2/custom_oaf.cfg)')
		]);

		function saveOaf() {
			qos.callOafSave(oafArea.value).then(function(res) {
				if (res && res.ok) {
					oafBadge.textContent = _('%d domains · %d byte sigs · %d apps').format(res.dom_count || 0, res.sig_count || 0, res.app_count || 0);
					oafMsg.textContent = (res.warnings && res.warnings.length)
						? _('Hot-reloaded with warnings: %s').format(res.warnings.slice(0, 3).join(' | '))
						: _('Hot-reloaded into kmod-rtl9617c-dpi cleanly with zero connection drops.');
					ui.addNotification(null, E('p', {}, [_('OpenAppFilter rules saved and hot-reloaded into kernel DPI engine.')]), 'info');
				} else {
					ui.addNotification(null, E('p', {}, [_('OAF save failed: %s').format(res ? res.error : '')]), 'error');
				}
			}).catch(function(err) {
				ui.addNotification(null, E('p', {}, [err.message || String(err)]), 'error');
			});
		}

		function resetOaf() {
			qos.callOafReset().then(function(res) {
				if (res && res.ok) {
					oafArea.value = res.text || '';
					ui.addNotification(null, E('p', {}, [_('Restored default OpenAppFilter signatures.')]), 'info');
				}
			});
		}

		var oafCard = qos.card(_('OpenAppFilter (feature.cfg) Live Signature Editor'), oafBadge, [
			E('p', { class: 'rq-note', style: 'margin-top:0' }, [
				_('Supports native OAF byte-offset signatures (e.g. 00:33|01:66), TLS SNI / HTTP Host suffixes, URI literals, port ranges, and @Q0..@Q7 queue overrides. Hot-reloads atomically via RCU.')
			]),
			oafArea,
			oafMsg,
			E('div', { class: 'rq-actions-row' }, [
				E('button', { type: 'button', class: 'btn cbi-button cbi-button-apply rq-btn-sm', click: saveOaf }, [_('Save & Hot-Reload DPI')]),
				E('button', { type: 'button', class: 'btn cbi-button rq-btn-sm', click: resetOaf }, [_('Restore Default OAF Rules')])
			])
		]);

		/* UCI Form */
		var m = new form.Map('rtl9617c_qos_v2');

		/* Section 1: Kernel DPI & Dynamic Protection */
		var sDpi = m.section(form.NamedSection, 'dpi', 'dpi', _('First-Packet L7 DPI & Dynamic Protection Engine'));
		sDpi.addremove = false;
		sDpi.anonymous = false;

		var o = sDpi.option(form.Flag, 'enabled', _('Enable Kernel First-Packet DPI'),
			_('Inspects initial packets of new connections for TLS SNI, HTTP Host, OAF byte signatures, and BitTorrent/DHT/uTP, then hands steady-state traffic to L3FE hardware (0% CPU).'));
		o.default = '1'; o.rmempty = false;

		o = sDpi.option(form.Flag, 'delay_offload', _('Delay Hardware Flow Offload Until Classified'),
			_('Gates fw4 flow add @ft on upper ct->mark bit 0x80000000 so TLS ClientHello & initial L7 handshakes finish before ASIC offload. Preserves lower 24 bits for OpenClash/mwan3.'));
		o.default = '1'; o.rmempty = false;

		o = sDpi.option(form.Value, 'dpi_max_pkts', _('Initial Inspection Window (Packets)'));
		o.datatype = 'range(2,256)'; o.default = '16';

		o = sDpi.option(form.Flag, 'anti_bt', _('Strict BitTorrent / DHT / uTP Auto-Demotion'));
		o.default = '1'; o.rmempty = false;

		o = sDpi.option(form.ListValue, 'bt_cos', _('BT / P2P Target Queue'));
		for (var c = 0; c <= 7; c++) o.value(String(c), 'Q' + c);
		o.default = '0';

		o = sDpi.option(form.Flag, 'elephant_enabled', _('Elephant Flow Auto-Demotion'),
			_('Automatically demotes unclassified bulk transfers exceeding the MiB threshold while exempting allowlisted/console hosts and interactive small flows.'));
		o.default = '1'; o.rmempty = false;

		o = sDpi.option(form.Value, 'elephant_mb', _('Elephant Threshold (MiB)'));
		o.datatype = 'range(1,512)'; o.default = '2';

		o = sDpi.option(form.ListValue, 'elephant_cos', _('Elephant Flow Target Queue'));
		for (var c2 = 0; c2 <= 7; c2++) o.value(String(c2), 'Q' + c2);
		o.default = '1';

		o = sDpi.option(form.Flag, 'pps_guard_enabled', _('Game Queue PPS Guard'),
			_('Demotes misclassified UDP floods in Q6/Q7 that exceed the packet-rate limit so gaming jitter stays flat.'));
		o.default = '1'; o.rmempty = false;

		o = sDpi.option(form.Value, 'pps_guard_pps', _('PPS Guard Threshold (pkt/s)'));
		o.datatype = 'range(50,50000)'; o.default = '450';

		o = sDpi.option(form.Value, 'exempt_ips', _('Exempt IPs / CIDRs (space-separated)'),
			_('Hosts exempt from Elephant Flow & PPS Guard demotion (e.g. 192.168.2.88 192.168.2.99/32).'));
		o.optional = true;

		/* Section 2: Global Fast-Path Smart Protections */
		var sGlb = m.section(form.NamedSection, 'global', 'global', _('Fast-Path Smart Protections (nftables + ASIC)'));
		sGlb.addremove = false;
		sGlb.anonymous = false;

		o = sGlb.option(form.Flag, 'enabled', _('Master Smart SQM v2 Enable'));
		o.default = '1'; o.rmempty = false;

		o = sGlb.option(form.Flag, 'pure_ack_boost', _('Pure TCP ACK Acceleration'),
			_('Prioritizes pure TCP ACK packets (<=80 bytes) into high-priority VoQ to prevent download stalls under uplink saturation.'));
		o.default = '1'; o.rmempty = false;

		o = sGlb.option(form.ListValue, 'pure_ack_cos', _('Pure ACK Queue'));
		for (var ca = 0; ca <= 7; ca++) o.value(String(ca), 'Q' + ca);
		o.default = '6';

		o = sGlb.option(form.Flag, 'web_jhash', _('Web Multi-Queue Hash Balancing (Q4 / Q3 / Q2)'),
			_('Spreads unclassified HTTP/HTTPS flows across Q4, Q3, and Q2 via 4-tuple jhash so one heavy web transfer never blocks other browser tabs.'));
		o.default = '1'; o.rmempty = false;

		o = sGlb.option(form.Flag, 'dscp_scrub_wan', _('Global WAN DSCP Scrubbing'),
			_('Resets untrusted inbound ISP DSCP markings to CS0 (0) before local classification rules run.'));
		o.default = '0'; o.rmempty = false;

		o = sGlb.option(form.Flag, 'small_pkt_prio', _('Small Interactive Packet Priority'));
		o.default = '1'; o.rmempty = false;

		o = sGlb.option(form.Value, 'small_pkt_bytes', _('Small Packet Max Bytes'));
		o.datatype = 'range(64,1024)'; o.default = '256';

		o = sGlb.option(form.ListValue, 'default_cos', _('Default Baseline Queue (Unclassified Flows)'));
		for (var cd = 0; cd <= 7; cd++) o.value(String(cd), 'Q' + cd);
		o.default = '2';

		/* Section 3: Console Game One-Click Boost */
		var sCon = m.section(form.GridSection, 'console_game', _('Console & Gaming Host Boost (UDP != 80,443)'));
		sCon.addremove = true;
		sCon.anonymous = true;
		o = sCon.option(form.Flag, 'enabled', _('Enabled')); o.default = '1'; o.editable = true;
		o = sCon.option(form.Value, 'name', _('Device Name')); o.placeholder = 'PS5 / Switch / Gaming PC';
		o = sCon.option(form.Value, 'ip', _('IPv4 / IPv6 (or suffix mask)')); o.placeholder = '192.168.2.88 or ::1234/::ffff:ffff:ffff:ffff';
		o = sCon.option(form.Value, 'mac', _('MAC (optional)'));
		Object.keys(hints).forEach(function(k) { if (k !== '_byIp') o.value(k, hints[k].label); });
		o = sCon.option(form.Value, 'exclude_ports', _('Exclude UDP Ports')); o.default = '!=80,443';
		o = sCon.option(form.ListValue, 'cos', _('Queue'));
		for (var cg = 7; cg >= 0; cg--) o.value(String(cg), 'Q' + cg);
		o.default = '6';

		/* Section 4: App Category / App Rules (Catalog + SNI + dnsmasq nftset) */
		var sApp = m.section(form.GridSection, 'app_rule', _('Application Priority Rules (TLS SNI + dnsmasq nftset)'));
		sApp.addremove = true;
		sApp.anonymous = true;
		o = sApp.option(form.Flag, 'enabled', _('Enabled')); o.default = '1'; o.editable = true;
		o = sApp.option(form.ListValue, 'match_type', _('Scope'));
		o.value('category', _('App Category')); o.value('app', _('Single App')); o.default = 'category';
		o = sApp.option(form.ListValue, 'category', _('Category'));
		(catalog.categories || []).forEach(function(cat) { o.value(cat.id, cat.name + ' (' + (cat.count || 0) + ')'); });
		o.depends('match_type', 'category');
		o = sApp.option(form.ListValue, 'app_id', _('Application'));
		(catalog.apps || []).forEach(function(a) { o.value(a.id, a.name + ' [' + a.cat + ']'); });
		o.depends('match_type', 'app');
		o = sApp.option(form.ListValue, 'cos', _('Target Queue'));
		for (var cc = 7; cc >= 0; cc--) o.value(String(cc), 'Q' + cc);
		o.default = '6';

		/* Section 5: Custom Classify Rules (IPv6 Suffix Mask & != Port Exclusion) */
		var sCls = m.section(form.GridSection, 'classify', _('Custom Classification Rules (Supports IPv6 Suffix Mask & != Port Exclusion)'));
		sCls.addremove = true;
		sCls.anonymous = true;
		sCls.sortable = true;
		o = sCls.option(form.Flag, 'enabled', _('Enabled')); o.default = '1'; o.editable = true;
		o = sCls.option(form.Value, 'name', _('Rule Name')); o.placeholder = 'My Rule';
		o = sCls.option(form.ListValue, 'proto', _('Proto'));
		o.value('any', 'Any'); o.value('tcp', 'TCP'); o.value('udp', 'UDP'); o.value('tcp_udp', 'TCP+UDP'); o.value('icmp', 'ICMP');
		o.default = 'any';
		o = sCls.option(form.Value, 'src_ip', _('Source IP / Suffix Mask'));
		o.placeholder = '192.168.2.50 or ::1234/::ffff:ffff:ffff:ffff'; o.optional = true;
		o = sCls.option(form.Value, 'dst_port', _('Dst Port (supports !=)'));
		o.placeholder = '3074,27015-27050 or !=80,443'; o.optional = true;
		o = sCls.option(form.ListValue, 'cos', _('Queue'));
		for (var cr = 7; cr >= 0; cr--) o.value(String(cr), 'Q' + cr);
		o.default = '6';
		o = sCls.option(form.Flag, 'exempt', _('Exempt Bulk')); o.default = '0';

		dom.content(liveMount, [oafCard]);

		return m.render().then(function(formNode) {
			return qos.setupLivePage(
				_('DPI Engine, OAF Signatures & Classification Rules'),
				_('Configure kernel first-packet L7 DPI, live OpenAppFilter byte-offset/SNI rules, dynamic anti-bufferbloat protections, and custom IPv6-suffix / port-exclusion rules.'),
				liveMount,
				function() {},
				formNode,
				{ interval: 10 }
			);
		});
	}
});
