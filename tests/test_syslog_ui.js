// SPDX-License-Identifier: GPL-2.0-or-later
// Exercise the real LuCI widget and ACL with a small DOM/RPC test double.
'use strict';
const fs = require('node:fs');
const assert = require('node:assert/strict');
const path = 'htdocs/luci-static/resources/rtl9617c-qos-v2/audit_syslog.js';
const source = fs.readFileSync(path, 'utf8');
const acl = Object.values(JSON.parse(fs.readFileSync('root/usr/share/rpcd/acl.d/luci-app-rtl9617c-qos-v2.json')))[0];
const rpcObject = 'luci.rtl9617c-qos-v2';
const calls = [];
const notifications = [];
const messages = [];
let response;
let writable = true;
const status = { config: {
	enabled: false, server: '', hostname: '', port: 514, interval_ms: 1000, format: 'rfc5424_json',
	facility: 'local5', severity: 'info', source: ['tls_sni'], include_mac: false, include_category: true
}, sources: ['tls_sni', 'audit_dns'], running: false };
const rpc = {
	declare(spec) {
		assert.equal(spec.object, rpcObject);
		const method = spec.method;
		const isRead = method === 'syslog_status';
		assert(acl[isRead ? 'read' : 'write'].ubus[rpcObject].includes(method));
		if (!isRead) assert(!acl.read.ubus[rpcObject].includes(method));
		return async (...args) => {
			if (isRead) return JSON.parse(JSON.stringify(status));
			calls.push(method);
			if (response) return response;
			if (method === 'syslog_save_config') {
				status.config = Object.fromEntries(spec.params.map((key, i) => [key, args[i]]));
				status.running = status.config.enabled;
			}
			return { ok: true, config: status.config };
		};
	}
};
function E(tag, attrs, children) { return { tag, ...attrs, children: children || [] }; }
function nodes(root) {
	if (typeof root !== 'object' || !root) return [];
	return [root].concat((root.children || []).flatMap(nodes));
}
const widget = new Function('baseclass', 'dom', 'rpc', 'ui', 'qos', 'L', 'E', '_', source)(
	{ extend: x => x }, { content: (el, children) => { el.children = children; } }, rpc,
	{ addNotification: (_, node, kind) => {
		notifications.push(kind);
		messages.push(node.children.join(''));
	} },
	{ card: (_, badge, children) => E('section', {}, [badge, ...children]), badge: x => x, sourceLabel: x => x },
	{ hasViewPermission: () => writable }, E, x => x);
const tick = () => new Promise(resolve => setImmediate(resolve));
async function run() {
	const audit = { dpi: { available: true }, config: { enabled: true } };
	const page = widget.create();
	await page.refresh(audit);
	const find = pred => nodes(page.node).find(pred);
	const button = text => find(n => n.tag === 'button' && n.children.includes(text));
	const server = find(n => n.name === 'syslog_server');
	const enable = find(n => n.type === 'checkbox');
	enable.change({ target: { checked: true } });
	server.input({ target: { value: '::1' } });
	await page.refresh(audit);
	assert.equal(server, find(n => n.name === 'syslog_server'), 'poll replaced the editor');
	assert(button('Send test log').disabled);
	button('Save Syslog settings').click();
	await tick();
	assert.equal(status.config.server, '::1');
	assert.equal(status.config.include_mac, false);
	assert.deepEqual(status.config.source, ['tls_sni']);
	assert(!button('Send test log').disabled);
	button('Send test log').click();
	await tick();
	button('Reset export counters').click();
	await tick();
	assert.deepEqual(calls, ['syslog_save_config', 'syslog_test', 'syslog_reset_stats']);
	assert.deepEqual(notifications, ['info', 'info', 'info']);
	response = { ok: false, error: 'Test failed.', detail: 'Network is unreachable' };
	button('Send test log').click();
	await tick();
	assert.equal(notifications.at(-1), 'error');
	assert.match(messages.at(-1), /Network is unreachable/);
	find(n => n.type === 'checkbox').change({ target: { checked: false } });
	find(n => n.name === 'syslog_server').input({ target: { value: 'bad host' } });
	status.config.enabled = status.running = false;
	response = { ok: true, warning: 'Invalid changes were not saved.', config: status.config };
	button('Save Syslog settings').click();
	await tick();
	assert.equal(notifications.at(-1), 'warning');
	assert.equal(messages.at(-1), response.warning);
	const draftServer = find(n => n.name === 'syslog_server');
	draftServer.input({ target: { value: 'syslog.local' } });
	response = { ok: false, error: 'Enter a unicast IPv4 or IPv6 address.' };
	button('Save Syslog settings').click();
	await tick();
	assert.equal(notifications.at(-1), 'error');
	assert.equal(messages.at(-1), response.error);
	assert.equal(find(n => n.name === 'syslog_server'), draftServer, 'invalid draft was discarded');
	response = null;
	await page.refresh({ dpi: { available: false }, config: { enabled: false } });
	assert(button('Send test log').disabled);
	writable = false;
	const ro = widget.create();
	await ro.refresh(audit);
	assert(!nodes(ro.node).some(n => n.tag === 'button'));
	assert(nodes(ro.node).find(n => n.tag === 'fieldset').disabled);
	console.log('Syslog UI and ACL checks: PASS');
}
run().catch(e => { console.error(e); process.exitCode = 1; });
