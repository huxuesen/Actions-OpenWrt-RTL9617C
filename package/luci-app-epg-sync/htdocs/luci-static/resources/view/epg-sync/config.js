'use strict';
'require view';
'require form';
'require fs';
'require ui';

return view.extend({
	load: function() {
		return Promise.all([
			fs.read('/var/run/epg-sync.status').catch(function() { return ''; }),
			fs.read('/www/iptv.m3u').catch(function() { return ''; }),
			fs.stat('/www/epg.xml').catch(function() { return null; }),
			fs.stat('/www/iptv.m3u').catch(function() { return null; }),
			fs.exec('/sbin/logread', ['-e', 'epg-sync']).then(function(r) { return r.stdout || ''; }).catch(function() { return ''; })
		]);
	},

	render: function(data) {
		var status = data[0], playlist = data[1], epgStat = data[2], m3uStat = data[3], log = data[4] || '';
		var m, s, o;

		m = new form.Map('epg-sync', _('EPG 同步'),
			_('山东联通 IPTV 节目单与直播清单同步。填好账号参数并启用后，每日自动抓取生成 /www/epg.xml 与 /www/iptv.m3u，可选推送 GitHub。'));

		s = m.section(form.NamedSection, 'main', 'epg-sync', _('设置'));
		s.anonymous = true;

		o = s.option(form.Flag, 'enabled', _('启用'));
		o.rmempty = false;

		o = s.option(form.Value, 'user', _('IPTV 账号'));
		o.rmempty = false;

		o = s.option(form.Value, 'pass', _('IPTV 密码'));
		o.password = true;
		o.rmempty = false;

		o = s.option(form.Value, 'stbid', _('机顶盒 STBID'));
		o.description = _('盒子标签或抓包获取');
		o.rmempty = false;

		o = s.option(form.Value, 'mac', _('机顶盒 MAC'));
		o.placeholder = 'aa:bb:cc:dd:ee:ff';
		o.rmempty = false;

		o = s.option(form.Value, 'eas', _('eas 地址'));
		o.placeholder = '124.132.240.38:8080';
		o.rmempty = false;

		o = s.option(form.Value, 'iptv_iface', _('IPTV 接口'));
		o.placeholder = 'pon0.2802';
		o.description = _('鉴权请求绑此接口源 IP');
		o.rmempty = false;

		o = s.option(form.Value, 'days', _('抓取天数偏移'));
		o.placeholder = '-1,0,1,2,3,4,5,6';
		o.description = _('相对今天的天数，逗号分隔');
		o.rmempty = false;

		o = s.option(form.Value, 'cron_time', _('每日运行时间 (cron)'));
		o.placeholder = '45 6 * * *';
		o.rmempty = false;

		s = m.section(form.NamedSection, 'main', 'epg-sync', _('GitHub 推送（可选）'));
		s.anonymous = true;

		o = s.option(form.Value, 'github_token', _('GitHub Token'));
		o.password = true;
		o.description = _('fine-grained PAT，只给 EPG 仓库 contents 写权限；留空不推送');
		o.rmempty = true;

		o = s.option(form.Value, 'github_repo', _('仓库'));
		o.placeholder = 'huxuesen/epg';
		o.rmempty = true;

		o = s.option(form.Value, 'github_path', _('节目单路径'));
		o.placeholder = 'seven-days.xml.gz';
		o.rmempty = true;

		o = s.option(form.Value, 'github_playlist_path', _('公开清单路径'));
		o.placeholder = 'linyi.m3u';
		o.description = _('公开清单自动去掉回看鉴权串');
		o.rmempty = true;

		o = s.option(form.Value, 'github_private_repo', _('私有仓库（带回看串）'));
		o.placeholder = 'huxuesen/shandong-unicom-iptv-research';
		o.description = _('带 AuthInfo 的清单只推私有仓；同一 token 需授权两仓');
		o.rmempty = true;

		o = s.option(form.Value, 'github_private_path', _('私有清单路径'));
		o.placeholder = 'linyi.m3u';
		o.rmempty = true;

		s = m.section(form.NamedSection, 'main', 'epg-sync', _('运行'));
		s.anonymous = true;

		o = s.option(form.DummyValue, '_status', _('上次运行'));
		o.rawhtml = true;
		o.cfgvalue = function() {
			if (!status)
				return _('尚未运行');
			var t = /time=(\d+)/.exec(status);
			var ok = /ok=1/.test(status);
			var detail = (/detail=(.*)/.exec(status) || [])[1] || '';
			var when = t ? new Date(parseInt(t[1]) * 1000).toLocaleString() : '';
			return (ok ? '✅ ' : '❌ ') + when + ' ' + detail;
		};

		o = s.option(form.Button, '_run', _('立即运行'));
		o.inputtitle = _('立即抓取');
		o.inputstyle = 'apply';
		o.onclick = function() {
			ui.showModal(_('EPG 同步'), [
				E('p', { 'class': 'spinning' }, _('正在抓取，约需数分钟，请勿关闭页面…'))
			]);
			return fs.exec('/usr/bin/epg-sync', [ '--force' ]).then(function(res) {
				ui.hideModal();
				if (res.code === 0)
					ui.addNotification(null, E('p', _('抓取完成')), 'info');
				else
					ui.addNotification(null, E('p', _('抓取失败，详见系统日志')), 'error');
				window.setTimeout(function() { location.reload(); }, 1500);
			}).catch(function(e) {
				ui.hideModal();
				ui.addNotification(null, E('p', _('执行失败: ') + e.message), 'error');
			});
		};

		s = m.section(form.NamedSection, 'main', 'epg-sync', _('生成文件预览'));
		s.anonymous = true;

		o = s.option(form.DummyValue, '_files', _('文件'));
		o.rawhtml = true;
		o.cfgvalue = function() {
			function fmt(st) {
				if (!st) return _('不存在');
				return (st.size / 1024).toFixed(1) + ' KiB · ' + new Date(st.mtime * 1000).toLocaleString();
			}
			return 'iptv.m3u: ' + fmt(m3uStat) + '<br/>epg.xml: ' + fmt(epgStat);
		};

		o = s.option(form.TextValue, '_playlist', _('iptv.m3u（前 200 行）'));
		o.rows = 15;
		o.readonly = true;
		o.cfgvalue = function() {
			return playlist ? playlist.split('\n').slice(0, 200).join('\n') : _('尚未生成');
		};
		o.write = function() {};

		o = s.option(form.TextValue, '_log', _('运行日志（最近 100 行）'));
		o.rows = 12;
		o.readonly = true;
		o.cfgvalue = function() {
			return log ? log.trim().split('\n').slice(-100).join('\n') : _('暂无日志');
		};
		o.write = function() {};

		return m.render();
	}
});
