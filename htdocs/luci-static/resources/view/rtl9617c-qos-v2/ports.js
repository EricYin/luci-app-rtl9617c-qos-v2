'use strict';
'require dom';
'require form';
'require uci';
'require view';
'require rtl9617c-qos-v2.common as qos';
'require rtl9617c-qos-v2.pe_hook as peHook';

return view.extend({
	load: function() {
		return uci.load('rtl9617c_qos_v2');
	},

	render: function() {
		var liveMount = E('div');
		var peMount = E('div');
		var peMounted = false;

		function renderLive(data) {
			var ports = data.ni_ports || [];
			var ar = data.autorate || {};

			var arCard = qos.card(_('RTT Autorate Dynamic Shaper Telemetry'),
				qos.badge(ar.running ? _('%s · %s').format(ar.state || 'running', ar.backend || 'auto') : _('Disabled / Standby'), ar.running ? 'good' : ''),
				[
					E('div', { class: 'rq-kpi' }, [
						ar.running ? qos.formatKbpsLimit(ar.rate_kbps) : _('Autorate Not Running')
					]),
					E('p', { class: 'rq-note' }, [
						ar.running
							? _('Reflector %s · Current RTT %sms · Baseline %sms · Δ +%sms · Range [%s .. %s]').format(
								ar.reflector || '—', ar.rtt_ms != null ? ar.rtt_ms : '—',
								ar.baseline_ms != null ? ar.baseline_ms : '—', ar.delta_ms != null ? ar.delta_ms : '0',
								qos.formatKbpsLimit(ar.min_kbps), qos.formatKbpsLimit(ar.max_kbps))
							: _('Monitors reflector ping ΔRTT and automatically adapts PE FQ-CoDel (preferred) or WAN TBF shaping rate to eliminate ISP variable-rate bufferbloat.')
					])
				]
			);

			var rows = ports.map(function(p) {
				var eg = p.egress_info || { mode: 'none' };
				var ig = p.ingress_info || { mode: 'none' };
				var egText = eg.mode === 'tbf' ? _('TBF %s (burst %s)').format(eg.rate, eg.burst)
					: (eg.mode === 'sp' ? _('8-VoQ Strict Priority')
					: (eg.mode === 'ets' ? _('8-VoQ ETS (%d SP + WRR)').format(eg.strict || 0) : _('Unlimited')));
				var igText = ig.mode === 'police' ? _('HW Police %s').format(ig.rate) : _('Unlimited');
				return E('tr', {}, [
					E('td', { class: 'rq-mono' }, [E('strong', {}, [p.device])]),
					E('td', {}, [qos.badge(p.carrier ? (p.speed ? _('%d Mbps').format(p.speed) : _('Link Up')) : _('No Link'), p.carrier ? 'good' : '')]),
					E('td', {}, [egText]),
					E('td', {}, [igText])
				]);
			});

			var portCard = qos.card(_('Live NI Hardware Port Queueing & Shaping'), qos.badge(_('%d ports').format(ports.length), 'info'), [
				E('div', { class: 'rq-table-wrap' }, [
					E('table', { class: 'rq-table' }, [
						E('thead', {}, [E('tr', {}, [
							E('th', {}, [_('Interface')]),
							E('th', {}, [_('Link Speed')]),
							E('th', {}, [_('Egress 8-VoQ / Shaper')]),
							E('th', {}, [_('Ingress Policer')])
						])]),
						E('tbody', {}, rows)
					])
				])
			]);

			dom.content(liveMount, [arCard, portCard, peMount]);
			if (!peMounted) {
				peMounted = true;
				peHook.mount(peMount, ['fq_codel'], _('PE Coprocessor 64-Flow FQ-CoDel Uplink Shaper'), false);
			}
		}

		var m = new form.Map('rtl9617c_qos_v2');

		/* Section 1: RTT Autorate Configuration */
		var sAr = m.section(form.NamedSection, 'autorate', 'autorate', _('RTT Autorate Dynamic Shaping Daemon'));
		sAr.addremove = false;
		sAr.anonymous = false;

		var o = sAr.option(form.Flag, 'enabled', _('Enable RTT Autorate Daemon'),
			_('Runs lightweight procd-managed latency probes (<0.3% CPU) and scales uplink shaping rate down during latency spikes and back up when clean.'));
		o.default = '0'; o.rmempty = false;

		o = sAr.option(form.ListValue, 'target_mode', _('Shaping Backend'));
		o.value('auto', _('Auto (Prefer PE FQ-CoDel, fallback to tc TBF)'));
		o.value('pe_fq', _('PE Coprocessor FQ-CoDel Only'));
		o.value('tc_tbf', _('NI Port tc TBF Only'));
		o.default = 'auto';

		o = sAr.option(form.Value, 'wan_dev', _('Fallback WAN Device'));
		o.default = 'pon0';

		o = sAr.option(form.Value, 'reflectors', _('Ping Reflectors (space-separated)'));
		o.default = '223.5.5.5 119.29.29.29 114.114.114.114';

		o = sAr.option(form.Value, 'interval_ms', _('Probe Interval (ms)'));
		o.datatype = 'range(200,5000)'; o.default = '500';

		o = sAr.option(form.Value, 'up_min_kbps', _('Minimum Rate Floor (kbps)'));
		o.datatype = 'range(1000,10000000)'; o.default = '30000';

		o = sAr.option(form.Value, 'up_base_kbps', _('Starting Base Rate (kbps)'));
		o.datatype = 'range(1000,10000000)'; o.default = '100000';

		o = sAr.option(form.Value, 'up_max_kbps', _('Maximum Rate Ceiling (kbps)'));
		o.datatype = 'range(1000,10000000)'; o.default = '150000';

		o = sAr.option(form.Value, 'rtt_low_ms', _('Clean ΔRTT Threshold (ms, ramp up)'));
		o.datatype = 'range(1,200)'; o.default = '10';

		o = sAr.option(form.Value, 'rtt_high_ms', _('Congestion ΔRTT Threshold (ms, step down)'));
		o.datatype = 'range(5,500)'; o.default = '25';

		/* Section 2: Per-Port Hardware Queueing & Shaping */
		var sPort = m.section(form.GridSection, 'port', _('Hardware Port 8-VoQ Scheduler & Rate Shaping'));
		sPort.addremove = true;
		sPort.anonymous = true;

		o = sPort.option(form.Flag, 'enabled', _('Enabled')); o.default = '1'; o.editable = true;
		o = sPort.option(form.ListValue, 'device', _('NI Port'));
		['lan1', 'lan2', 'lan3', 'lan4', 'pon0'].forEach(function(d) { o.value(d, d); });
		o = sPort.option(form.ListValue, 'egress_mode', _('Egress Mode'));
		o.value('none', _('Unlimited'));
		o.value('ets', _('8-VoQ Hybrid (SP + WRR)'));
		o.value('sp', _('8-VoQ Strict Priority'));
		o.value('tbf', _('Port TBF Shaper'));
		o.default = 'ets';

		o = sPort.option(form.Value, 'strict_bands', _('Strict Top Queues (0..8)'));
		o.datatype = 'range(0,8)'; o.default = '2'; o.depends('egress_mode', 'ets');

		o = sPort.option(form.Value, 'shaper_kbps', _('TBF Rate (kbps)'));
		o.datatype = 'range(1,32767999)'; o.depends('egress_mode', 'tbf');

		o = sPort.option(form.Flag, 'ingress_enable', _('Ingress HW Police')); o.default = '0';
		o = sPort.option(form.Value, 'ingress_cir_kbps', _('Ingress CIR (kbps)'));
		o.datatype = 'range(1,32767999)'; o.depends('ingress_enable', '1');

		return m.render().then(function(formNode) {
			return qos.setupLivePage(
				_('Port 8-VoQ Shaping & RTT Autorate'),
				_('Configure hardware 8-VoQ ETS/SP/TBF port schedulers, ingress policers, and dynamic RTT autorate uplink shaping.'),
				liveMount,
				function(data) { renderLive(data); },
				formNode
			);
		});
	}
});
