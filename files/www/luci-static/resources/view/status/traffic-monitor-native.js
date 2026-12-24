'use strict';
'require view';
'require rpc';
'require poll';

const getStatus = rpc.declare({
	object: 'luci.traffic-monitor',
	method: 'get_status',
	expect: {}
});

function fmtBytes(b) {
	if (typeof b !== 'number' || !isFinite(b))
		return '—';
	if (b < 1024)
		return b + ' B';
	if (b < 1048576)
		return (b / 1024).toFixed(1) + ' KB';
	if (b < 1073741824)
		return (b / 1048576).toFixed(1) + ' MB';
	return (b / 1073741824).toFixed(2) + ' GB';
}

function fmtRate(now, prev, seconds) {
	if (typeof now !== 'number' || !isFinite(now) ||
		typeof prev !== 'number' || !isFinite(prev) ||
		seconds < 1 || now < prev)
		return '—';
	return fmtBytes((now - prev) / seconds) + '/s';
}

function fmtDelay(d) {
	if (typeof d !== 'number' || !isFinite(d))
		return '—';
	return d + ' ms';
}

function truncate(s, n) {
	if (!s)
		return '—';
	return s.length > n ? s.substr(0, n) + '…' : s;
}

function cell(label, value) {
	return E('td', { 'class': 'td' }, value);
}

function overviewRow(label, slot) {
	return E('tr', { 'class': 'tr' }, [
		E('td', { 'class': 'td left' }, label),
		E('td', { 'class': 'td' }, E('strong', { 'data-tm': slot }, '—'))
	]);
}

return view.extend({
	handleSave: null,
	handleSaveApply: null,
	handleReset: null,
	_root: null,
	_busy: false,
	_poller: null,
	_lastAt: 0,
	_lastBytes: null,

	load: function() {
		return L.resolveDefault(getStatus(), null);
	},

	setText: function(slot, value) {
		var node = this._root && this._root.querySelector('[data-tm="' + slot + '"]');
		if (node)
			node.textContent = value;
	},

	buildConnRows: function(conns) {
		var rows = [];
		if (!conns || !conns.length)
			return [E('tr', { 'class': 'tr' }, [
				E('td', { 'class': 'td', 'colspan': 8 }, '当前无活跃连接')
			])];
		// 代理连接排在直连之前，便于排查分流
		var ordered = conns.slice().sort(function(a, b) {
			if (a.direct === b.direct)
				return 0;
			return a.direct ? 1 : -1;
		});
		for (var i in ordered) {
			var c = ordered[i];
			var tag = c.direct
				? E('span', { 'style': 'color:#1e88e5' }, '直连')
				: E('span', { 'style': 'color:#ef6c00' }, c.node || '代理');
			rows.push(E('tr', { 'class': 'tr' }, [
				cell('', c.src),
				cell('', c.host),
				cell('', c.dst + (c.port ? ':' + c.port : '')),
				cell('', truncate(c.rule, 40)),
				cell('', tag),
				cell('', fmtBytes(c.dl)),
				cell('', fmtBytes(c.ul)),
				cell('', c.net || '')
			]));
		}
		return rows;
	},

	buildDeviceRows: function(devices) {
		var rows = [];
		if (!devices || !devices.length)
			return [E('tr', { 'class': 'tr' }, [
				E('td', { 'class': 'td', 'colspan': 5 }, '暂无设备流量')
			])];
		var ordered = devices.slice().sort(function(a, b) {
			return (b.proxy_dl + b.direct_dl) - (a.proxy_dl + a.direct_dl);
		});
		for (var i in ordered) {
			var d = ordered[i];
			var proxyFlow = fmtBytes(d.proxy_dl) + ' ↓ / ' + fmtBytes(d.proxy_ul) + ' ↑';
			var directFlow = fmtBytes(d.direct_dl) + ' ↓ / ' + fmtBytes(d.direct_ul) + ' ↑';
			rows.push(E('tr', { 'class': 'tr' }, [
				cell('', d.name ? d.name + ' (' + d.ip + ')' : d.ip),
				cell('', d.proxy_conn),
				cell('', d.direct_conn),
				cell('', proxyFlow),
				cell('', directFlow)
			]));
		}
		return rows;
	},

	buildNodeRows: function(groups, nodes) {
		var rows = [];
		for (var g in groups) {
			rows.push(E('tr', { 'class': 'tr' }, [
				cell('', groups[g].name),
				E('td', { 'class': 'td' }, '组当前节点'),
				cell('', groups[g].now)
			]));
		}
		for (var n in nodes) {
			var node = nodes[n];
			rows.push(E('tr', { 'class': 'tr' }, [
				cell('', node.name),
				cell('', node.type),
				cell('', fmtDelay(node.delay))
			]));
		}
		return rows;
	},

	apply: function(data) {
		if (!data || data.schema !== 1 || !data.api_ok) {
			[ 'api', 'total', 'proxy', 'direct', 'proxy-flow', 'direct-flow', 'rate' ].forEach(L.bind(function(slot) {
				this.setText(slot, '—');
			}, this));
			this.setText('api', 'Clash API 不可用');
			this._lastAt = 0;
			this._lastBytes = null;
			return;
		}

		var s = data.summary || {};
		this.setText('api', '已连接（' + data.controller + '）');
		this.setText('total', s.total || 0);
		this.setText('proxy', s.proxy || 0);
		this.setText('direct', s.direct || 0);
		this.setText('proxy-flow', fmtBytes(s.proxy_dl) + ' ↓ / ' + fmtBytes(s.proxy_ul) + ' ↑');
		this.setText('direct-flow', fmtBytes(s.direct_dl) + ' ↓ / ' + fmtBytes(s.direct_ul) + ' ↑');

		// 实时速率：对活跃连接总字节做相邻采样差分
		var now = Date.now();
		var seconds = this._lastAt ? (now - this._lastAt) / 1000 : 0;
		var totalNow = (s.proxy_dl || 0) + (s.direct_dl || 0);
		if (this._lastBytes && seconds > 0)
			this.setText('rate', fmtRate(totalNow, this._lastBytes.dl, seconds));
		else
			this.setText('rate', '采样中');
		this._lastAt = now;
		this._lastBytes = { dl: totalNow };

		// 明细与设备表
		var connBody = this._root.querySelector('[data-tm="conn-body"]');
		if (connBody)
			connBody.replaceChildren.apply(connBody, this.buildConnRows(data.connections));
		var devBody = this._root.querySelector('[data-tm="dev-body"]');
		if (devBody)
			devBody.replaceChildren.apply(devBody, this.buildDeviceRows(data.devices));
		var nodeBody = this._root.querySelector('[data-tm="node-body"]');
		if (nodeBody)
			nodeBody.replaceChildren.apply(nodeBody, this.buildNodeRows(data.groups, data.nodes));
	},

	refresh: function() {
		if (this._busy)
			return Promise.resolve();
		if (!this._root || !this._root.isConnected) {
			if (this._poller)
				poll.remove(this._poller);
			return Promise.resolve();
		}
		this._busy = true;
		return getStatus().then(L.bind(this.apply, this))
			.catch(L.bind(function() { this.apply(null); }, this))
			.finally(L.bind(function() { this._busy = false; }, this));
	},

	render: function(data) {
		this._busy = false;
		this._lastAt = 0;
		this._lastBytes = null;

		this._root = E('div', { 'class': 'cbi-map' }, [
			E('h2', '分流监控'),
			E('div', { 'class': 'cbi-map-descr' },
				'每 8 秒采样一次 sing-box Clash API。区分每条连接走直连还是代理、出口节点与按设备统计流量；仅读取运行状态，不修改配置。'),
			E('div', { 'class': 'cbi-section' }, [
				E('h3', '概览'),
				E('table', { 'class': 'table' }, [
					E('tr', { 'class': 'tr' }, [
						E('td', { 'class': 'td left' }, 'Clash API'),
						E('td', { 'class': 'td' }, E('strong', { 'data-tm': 'api' }, '—'))
					]),
					overviewRow('活跃连接总数', 'total'),
					overviewRow('代理连接', 'proxy'),
					overviewRow('直连连接', 'direct'),
					overviewRow('代理流量（↓下载 / ↑上传）', 'proxy-flow'),
					overviewRow('直连流量（↓下载 / ↑上传）', 'direct-flow'),
					overviewRow('当前活跃下载速率', 'rate')
				])
			]),
			E('div', { 'class': 'cbi-section' }, [
				E('h3', '按设备统计'),
				E('table', { 'class': 'table' }, [
					E('thead', {}, E('tr', {}, [
						E('th', {}, '设备'),
						E('th', {}, '代理连接'),
						E('th', {}, '直连连接'),
						E('th', {}, '代理流量'),
						E('th', {}, '直连流量'),
					])),
					E('tbody', { 'data-tm': 'dev-body' })
				])
			]),
			E('div', { 'class': 'cbi-section' }, [
				E('h3', '出口节点 / 分组'),
				E('table', { 'class': 'table' }, [
					E('thead', {}, E('tr', {}, [
						E('th', {}, '名称'),
						E('th', {}, '类型'),
						E('th', {}, '当前节点 / 延迟')
					])),
					E('tbody', { 'data-tm': 'node-body' })
				])
			]),
			E('div', { 'class': 'cbi-section' }, [
				E('h3', '实时连接明细'),
				E('table', { 'class': 'table' }, [
					E('thead', {}, E('tr', {}, [
						E('th', {}, '源设备'),
						E('th', {}, '主机'),
						E('th', {}, '目标'),
						E('th', {}, '命中规则'),
						E('th', {}, '走向 / 出口节点'),
						E('th', {}, '下载'),
						E('th', {}, '上传'),
						E('th', {}, '协议')
					])),
					E('tbody', { 'data-tm': 'conn-body' })
				])
			])
		]);

		this.apply(data);
		this._poller = L.bind(this.refresh, this);
		poll.add(this._poller, 8);
		return this._root;
	}
});
