'use strict';
'require view';
'require fs';
'require poll';

function fmtUptime(sec) {
	if (sec == null)
		return '-';

	sec = Math.floor(sec);
	var d = Math.floor(sec / 86400);
	var h = Math.floor((sec % 86400) / 3600);
	var m = Math.floor((sec % 3600) / 60);

	if (d > 0)
		return '%dd %dh %dm'.format(d, h, m);
	if (h > 0)
		return '%dh %dm'.format(h, m);
	return '%dm'.format(m);
}

function badge(ok) {
	return E('span', { 'class': 'a1000-badge ' + (ok ? 'ok' : 'bad') }, [
		ok ? _('OK') : _('Check')
	]);
}

function tile(label, value, hint) {
	return E('div', { 'class': 'a1000-tile' }, [
		E('div', { 'class': 'a1000-tile-label' }, [ label ]),
		E('div', { 'class': 'a1000-tile-value' }, [ value ]),
		hint ? E('div', { 'class': 'a1000-tile-hint' }, [ hint ]) : ''
	]);
}

function card(title, body, cls) {
	return E('section', { 'class': 'a1000-card ' + (cls || '') }, [
		E('h3', {}, [ title ]),
		body
	]);
}

function renderHealth(d) {
	if (!d || d.error)
		return E('div', { 'class': 'alert-message warning' }, [
			_('aw1000ctl health failed: %s').format((d && d.error) || _('no response'))
		]);

	var m = d.modem || {};
	var w = d.wan || {};
	var t = d.temperatures || {};
	var sec = d.security || [];

	var modem = card(_('Cellular modem'), E('div', { 'class': 'a1000-grid' }, [
		tile(_('State'), m.mode || '-', (m.operator || '-') + (m.mcc ? ' (' + m.mcc + '/' + m.mnc + ')' : '')),
		tile(_('RSRP'), m.rsrp != null ? m.rsrp + ' dBm' : '-', m.sinr != null ? _('SINR %s dB').format(m.sinr) : ''),
		tile(_('Modem temp'), m.mtemp != null ? m.mtemp + ' °C' : '-', m.firmware || '-')
	]));

	var network = card(_('Uplink'), E('div', { 'class': 'a1000-grid' }, [
		tile(_('WAN'), w.up ? _('Connected') : _('Down'), w.ipv4 || '-'),
		tile(_('Hostname'), d.hostname || '-', _('Uptime %s').format(fmtUptime(d.uptime))),
		tile(_('Backend'), 'aw1000ctl ' + (d.version || ''), _('Router-side API'))
	]));

	var temps = card(_('Temperature'), E('div', { 'class': 'a1000-grid a1000-grid-4' }, [
		tile(_('CPU'), t.cpu != null ? t.cpu + ' °C' : '-'),
		tile(_('NSS'), t.nss != null ? t.nss + ' °C' : '-'),
		tile(_('Wi-Fi'), t.wifi != null ? t.wifi + ' °C' : '-'),
		tile(_('Modem'), t.modem != null ? t.modem + ' °C' : '-')
	]));

	var checks = E('div', { 'class': 'a1000-checks' }, sec.map(function(c) {
		return E('div', { 'class': 'a1000-check ' + (c.ok ? 'ok' : 'bad') }, [
			E('span', { 'class': 'a1000-check-dot' }),
			E('span', { 'class': 'a1000-check-label' }, [ c.label ]),
			E('span', { 'class': 'a1000-check-value' }, [ c.value || '-' ]),
			badge(c.ok)
		]);
	}));

	var security = card(_('Security checks'), checks, d.security_ok ? 'good' : 'warn');

	var links = card(_('Quick links'), E('div', { 'class': 'a1000-links' }, [
		E('a', { 'class': 'btn cbi-button', 'href': L.url('admin/modem/bands') }, [ _('Bands') ]),
		E('a', { 'class': 'btn cbi-button', 'href': L.url('admin/modem/cells') }, [ _('Cell lock') ]),
		E('a', { 'class': 'btn cbi-button', 'href': L.url('admin/modem/sms') }, [ _('Messages') ]),
		E('a', { 'class': 'btn cbi-button', 'href': L.url('admin/modem/at') }, [ _('AT commands') ]),
		E('a', { 'class': 'btn cbi-button', 'href': L.url('admin/system/ppe-update') }, [ _('Firmware update') ])
	]));

	return E('div', { 'class': 'a1000-content' }, [
		E('div', { 'class': 'a1000-row' }, [ modem, network ]),
		E('div', { 'class': 'a1000-row' }, [ temps, security ]),
		links
	]);
}

return view.extend({
	load: function() {
		return this.loadHealth();
	},

	loadHealth: function() {
		return fs.exec_direct('/usr/bin/aw1000ctl', [ 'health' ], 'json').catch(function(err) {
			return { error: err.message || String(err) };
		});
	},

	render: function(data) {
		var body = E('div', { 'class': 'a1000-body' });

		function paint(d) {
			var fresh = renderHealth(d);
			while (body.firstChild)
				body.removeChild(body.firstChild);
			body.appendChild(fresh);
		}

		var root = E('div', { 'class': 'a1000' }, [
			E('link', {
				'rel': 'stylesheet',
				'href': L.resource('aw1000-custom/overview.css') + '?v=' + (L.env.resource_version || '')
			}),
			E('header', { 'class': 'a1000-hero' }, [
				E('div', { 'class': 'a1000-mark' }, [
					E('img', {
						'src': L.resource('aw1000-custom/logo.svg') + '?v=' + (L.env.resource_version || ''),
						'alt': '', 'width': '48', 'height': '48'
					})
				]),
				E('div', {}, [
					E('h2', {}, [ _('AW1000 Custom') ]),
					E('p', {}, [ _('Arcadyan AW1000 Gen1 · Quectel RG500Q-EA · OpenWrt PPE/NSS') ])
				])
			]),
			body
		]);

		paint(data);
		poll.add(L.bind(function() {
			return this.loadHealth().then(paint);
		}, this), 5);
		return root;
	}
});
