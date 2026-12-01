// Trang quản trị › Cấu hình: Liên đoàn / Hiệp hội tự cấu hình trên app · Minh · 01/12/2026
// - 25 mục tuỳ chọn WHS (dùng lại trình soạn của trang Cài đặt cũ: renderItems / readItems / validateCfg trong index.html)
// - Mức tối thiểu & giới hạn (whs_settings, ghi đè theo liên đoàn; để trống = dùng mặc định chung)
// - Chống gian lận (whs_federations.integrity, áp dụng ngay)
// Lưu qua RPC whs_fed_config_save (máy chủ kiểm tra quyền, dữ liệu và ghi nhật ký). Chỉ quản trị liên đoàn (fed_admin) hoặc admin nền tảng.
(function () {
  const W = window.WHSrv;
  if (!W) return;
  const $s = id => document.getElementById(id);
  const esc = s => String(s == null ? '' : s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const SV = () => window.SV || {};
  const iso = d => { const z = new Date(d.getTime() - d.getTimezoneOffset() * 60000); return z.toISOString().slice(0, 10); };
  const today = () => iso(new Date());
  const dmy = s => s ? s.slice(8, 10) + '/' + s.slice(5, 7) + '/' + s.slice(0, 4) : '';
  const FC = { fed: null, d: null, date: null, err: '', msg: '', busy: false };

  // Mức tối thiểu & giới hạn liên đoàn được ghi đè (khoá whs_settings)
  const SETS = [
    ['National Handicap', [
      ['initMinHoles', 'num', 'Số hố đã xác nhận tối thiểu để có chỉ số lần đầu', 'hố'],
      ['initMinScores', 'num', 'Số vòng đã xác nhận tối thiểu để có chỉ số lần đầu', 'vòng'],
      ['minLen18', 'num', 'Độ dài tee tối thiểu cho vòng 18 hố (0 = không giới hạn)', 'yd/m'],
      ['minLen9', 'num', 'Độ dài tee tối thiểu cho vòng 9 hố (0 = không giới hạn)', 'yd/m'],
    ]],
    ['Junior · SNAG Handicap', [
      ['peerAttestYouth', 'bool', 'Bạn chơi xác nhận là điểm được tính, không chờ admin'],
      ['lookupMinors', 'bool', 'Cho tra cứu trẻ em bằng đúng mã VNC'],
    ]],
    ['Simulator Handicap', [
      ['simInitMinHoles', 'num', 'Số hố đã xác nhận tối thiểu để có chỉ số lần đầu', 'hố'],
      ['simInitMinScores', 'num', 'Số vòng đã xác nhận tối thiểu để có chỉ số lần đầu', 'vòng'],
      ['simMaxIndex', 'num', 'Chỉ số tối đa', ''],
      ['peerAttestSim', 'bool', 'Bạn chơi xác nhận là điểm được tính, không chờ admin phòng'],
      ['simAcceptGimme', 'bool', 'Nhận vòng bật putt tự động (gimme)'],
      ['simRequirePhoto', 'bool', 'Golfer tự gửi điểm phải kèm ảnh màn hình'],
      ['simConfirmHours', 'num', 'Admin phòng không xác nhận sau bao nhiêu giờ thì chuyển VN Centre', 'giờ'],
      ['simMaxPostDays', 'num', 'Chỉ nhận vòng chơi trong bao nhiêu ngày gần đây (0 = không giới hạn)', 'ngày'],
    ]],
  ];
  // Chống gian lận (áp dụng ngay, không theo ngày)
  const INTEG = [
    ['preRegGeneral', 'bool', 'Chơi thường phải đăng ký vòng trước khi đánh'],
    ['geo', 'sel', 'Kiểm tra vị trí khi đăng ký vòng', [['off', 'Tắt'], ['flag', 'Đánh dấu nếu xa sân'], ['block', 'Chặn nếu xa sân']]],
    ['maxDistM', 'num', 'Khoảng cách tối đa tới sân', 'm'],
    ['minMinutes18', 'num', 'Thời gian chơi tối thiểu vòng 18 hố (nộp sớm hơn → đánh dấu)', 'phút'],
    ['minMinutes9', 'num', 'Thời gian chơi tối thiểu vòng 9 hố', 'phút'],
    ['submitHours', 'num', 'Đăng ký mà không nộp điểm sau bao nhiêu giờ thì hết hạn', 'giờ'],
    ['attestHours', 'num', 'Marker không xác nhận sau bao nhiêu giờ thì chuyển Hội đồng', 'giờ'],
    ['cancelMinutes', 'num', 'Được huỷ đăng ký trong bao nhiêu phút đầu', 'phút'],
  ];
  const ERR = {
    forbidden: 'Tài khoản này không có quyền quản trị liên đoàn / hiệp hội này.',
    effective_date_past: 'Ngày hiệu lực phải từ hôm nay trở đi. Phiên bản đã áp dụng không sửa được.',
    version_already_effective: 'Phiên bản đã có hiệu lực, không xoá được.',
    version_not_found: 'Không tìm thấy phiên bản này.',
  };
  const errText = e => {
    const m = String((e && e.message) || e || '');
    for (const k of Object.keys(ERR)) if (m.includes(k)) return ERR[k];
    const x = m.match(/(unknown_key|out_of_range|bad_type):(\w+)/);
    if (x) return 'Giá trị không hợp lệ: ' + x[2];
    if (/whs_fed_config_save|Could not find the function/.test(m)) return 'Máy chủ chưa bật chức năng cấu hình (cần chạy bản cập nhật máy chủ).';
    return m;
  };

  const adminFeds = c => c.admin ? (c.feds || []).map(f => f.id) : [...new Set((c.staff || []).filter(s => s.role === 'fed_admin').map(s => s.federation_id))];
  const canCfg = c => !!(c && adminFeds(c).length);
  window.whsCanConfig = () => canCfg(SV().ctx);

  // Cấu hình WHS có hiệu lực tại ngày d: mặc định + các phiên bản tới ngày d (gộp dần, như máy chủ)
  const verUpTo = d => (FC.d ? FC.d.vers : []).filter(v => v.effective_from <= d);
  const engineAt = d => { const c = JSON.parse(JSON.stringify(DEFAULT_CFG)); verUpTo(d).forEach(v => Object.assign(c, v.values || {})); return c; };
  // Giá trị ghi đè của liên đoàn tại ngày d (undefined/null = dùng mặc định chung)
  const setAt = (d, k) => { let r; verUpTo(d).forEach(v => { if (v.values && k in v.values) r = v.values[k]; }); return r == null ? null : r; };
  const ENGINE_KEYS = () => ITEMS.map(i => i[2]).concat(['generalPlay', 'nineHole']);

  async function load() {
    const c = SV().ctx; if (!c) return;
    const ids = adminFeds(c);
    if (!ids.length) { FC.d = null; return; }
    if (!FC.fed || !ids.includes(FC.fed)) FC.fed = ids[0];
    const [vers, sets, feds] = await Promise.all([
      W.select('whs_fed_configs', 'select=effective_from,values,note,created_at&federation_id=eq.' + encodeURIComponent(FC.fed) + '&order=effective_from'),
      W.select('whs_settings', 'select=key,value'),
      W.select('whs_federations', 'select=id,name,short,unit,integrity&id=eq.' + encodeURIComponent(FC.fed)),
    ]);
    let integ = null; try { integ = await W.rpc('whs_integrity', { p_fed: FC.fed }); } catch (e) { }
    FC.d = { vers, defs: Object.fromEntries(sets.map(s => [s.key, s.value])), fed: feds[0] || { id: FC.fed }, integ: integ || {} };
    if (!FC.date || FC.date < today()) FC.date = today();
  }

  function setCtl(k, t, cur, def, unit) {
    if (t === 'bool') {
      const v = cur == null ? '' : String(cur);
      return `<select data-fs="${k}" aria-label="${esc(k)}"><option value=""${v === '' ? ' selected' : ''}>Mặc định (${def ? 'Có' : 'Không'})</option><option value="true"${v === 'true' ? ' selected' : ''}>Có</option><option value="false"${v === 'false' ? ' selected' : ''}>Không</option></select>`;
    }
    return `<input class="ni" type="number" step="any" data-fs="${k}" value="${cur == null ? '' : esc(cur)}" placeholder="${esc(def)}" aria-label="${esc(k)}">${unit ? ` <span class="note">${esc(unit)}</span>` : ''}`;
  }
  function integCtl(k, t, cur, opts, unit) {
    if (t === 'bool') return `<select data-fi="${k}"><option value="true"${cur ? ' selected' : ''}>Có</option><option value="false"${!cur ? ' selected' : ''}>Không</option></select>`;
    if (t === 'sel') return `<select data-fi="${k}">${opts.map(([v, l]) => `<option value="${v}"${cur === v ? ' selected' : ''}>${esc(l)}</option>`).join('')}</select>`;
    return `<input class="ni" type="number" step="1" data-fi="${k}" value="${esc(cur)}">${unit ? ` <span class="note">${esc(unit)}</span>` : ''}`;
  }

  function render() {
    const c = SV().ctx;
    if (!canCfg(c)) return '<div class="card"><div class="empty">Chỉ quản trị Liên đoàn / Hiệp hội mới cấu hình được.</div></div>';
    if (!FC.d) return `<div class="card"><div class="empty">${FC.err ? esc(FC.err) : 'Đang tải…'}</div></div>`;
    const ids = adminFeds(c), F = c.feds || [], T = today(), d = FC.date;
    const nm = id => { const f = F.find(x => x.id === id); return f ? f.name : id; };
    const vs = FC.d.vers;
    const cur = vs.filter(v => v.effective_from <= T).pop();
    const verChips = vs.length ? vs.map(v => `<button class="vbtn${v.effective_from === d ? ' on' : ''}" data-fc="ver" data-v="${v.effective_from}">Từ ${dmy(v.effective_from)}${v === cur ? ' · đang áp dụng' : v.effective_from > T ? ' · sắp áp dụng' : ''}</button>`).join('')
      : '<span class="note">Chưa có phiên bản riêng – đang dùng cấu hình mặc định.</span>';
    const eng = engineAt(d), isFuture = d > T, exists = vs.some(v => v.effective_from === d);
    const sets = SETS.map(([g, rows]) => `<div class="gh">${esc(g)}</div>` + rows.map(([k, t, l, u]) =>
      `<div class="item"><div class="ih"><b>${esc(l)}</b></div><div class="ic">${setCtl(k, t, setAt(d, k), FC.d.defs[k], u)}</div></div>`).join('')).join('');
    const ig = FC.d.integ || {};
    const integ = INTEG.map(([k, t, l, o]) => `<div class="item"><div class="ih"><b>${esc(l)}</b></div><div class="ic">${integCtl(k, t, ig[k], Array.isArray(o) ? o : null, Array.isArray(o) ? '' : o)}</div></div>`).join('');
    return `
      ${FC.err ? `<div class="card"><div class="pmsg bad">${esc(FC.err)}</div></div>` : ''}${FC.msg ? `<div class="card"><div class="ok">✓ ${esc(FC.msg)}</div></div>` : ''}
      <div class="card"><h2>Cấu hình Liên đoàn / Hiệp hội</h2>
        <p class="sub">Mỗi lần lưu tạo một phiên bản có ngày hiệu lực. Phiên bản đã áp dụng được giữ lại để tính đúng các vòng cũ; chỉ sửa được từ hôm nay trở đi.</p>
        ${ids.length > 1 ? `<div class="f"><label for="fcFed">Liên đoàn / Hiệp hội</label><select id="fcFed" data-fc-fed>${ids.map(id => `<option value="${esc(id)}"${id === FC.fed ? ' selected' : ''}>${esc(nm(id))}</option>`).join('')}</select></div>` : `<p><b>${esc(nm(FC.fed))}</b></p>`}
        <div class="vers">${verChips}</div>
        <div class="fields"><div class="f"><label for="fcDate">Ngày hiệu lực của phiên bản đang soạn</label><input type="date" id="fcDate" min="${T}" value="${d}"></div></div>
        ${isFuture && exists ? '<div class="acts"><button class="btn ghost sm" data-fc="del">Xoá phiên bản này</button></div>' : ''}
      </div>
      <div class="card"><h2>National Handicap · 25 mục tuỳ chọn WHS</h2><p class="sub">Discretionary Items theo Rules of Handicapping. Kiểm tra chéo chạy ngay khi sửa.</p>
        <div class="items" id="fcItems">${renderItems(eng)}</div><div id="fcVal"></div></div>
      <div class="card"><h2>Mức tối thiểu và giới hạn</h2><p class="sub">Để trống = dùng mặc định chung (số mờ trong ô).</p><div class="items" id="fcSets">${sets}</div></div>
      <div class="card"><h2>Chống gian lận</h2><p class="sub">Áp dụng ngay khi lưu, không theo ngày hiệu lực.</p><div class="items" id="fcInteg">${integ}</div></div>
      <div class="card"><div class="fields"><div class="f"><label for="fcNote">Ghi chú thay đổi</label><input id="fcNote" class="ti" maxlength="300" placeholder="Ví dụ: theo quyết định Hội đồng ngày …"></div></div>
        <div class="acts"><button class="btn" data-fc="save"${FC.busy ? ' disabled' : ''}>Lưu cấu hình từ ${dmy(d)}</button></div>
        <p class="note">Chỉ số handicap được tính lại theo cấu hình mới ở lần tính tiếp theo của máy chủ.</p></div>`;
  }

  function validate() {
    const box = $s('fcItems'), out = $s('fcVal'); if (!box || !out) return { errors: [] };
    const c = readItems(box, engineAt(FC.date)), r = validateCfg(c);
    out.innerHTML = r.errors.map(e => `<div class="bad">✗ ${esc(e)}</div>`).join('') + r.warnings.map(w => `<div class="warnl">! ${esc(w)}</div>`).join('') || '<div class="ok">✓ Cấu hình hợp lệ</div>';
    return Object.assign(r, { c });
  }
  const paint = () => { if (window.srvPaint) window.srvPaint(); setTimeout(validate, 0); };
  const reload = async () => { FC.err = ''; try { await load(); } catch (e) { FC.err = errText(e); } paint(); };

  async function save() {
    const r = validate();
    if (r.errors.length) { FC.err = 'Cấu hình chưa hợp lệ – xem các dòng ✗ ở mục 25 mục tuỳ chọn.'; FC.msg = ''; return paint(); }
    const values = {};
    ENGINE_KEYS().forEach(k => { if (k in r.c) values[k] = r.c[k]; });
    document.querySelectorAll('#fcSets [data-fs]').forEach(el => {
      const k = el.dataset.fs, v = el.value.trim();
      values[k] = v === '' ? null : el.tagName === 'SELECT' ? v === 'true' : Number(v);
    });
    const integ = Object.assign({}, FC.d.integ);
    document.querySelectorAll('#fcInteg [data-fi]').forEach(el => {
      const k = el.dataset.fi, t = (INTEG.find(x => x[0] === k) || [])[1];
      integ[k] = t === 'bool' ? el.value === 'true' : t === 'sel' ? el.value : Number(el.value);
    });
    const note = ($s('fcNote') || {}).value || null;
    FC.busy = true; FC.err = ''; FC.msg = ''; paint();
    try {
      await W.rpc('whs_fed_config_save', { p_fed: FC.fed, p_from: FC.date, p_values: values, p_integrity: integ, p_note: note });
      FC.msg = 'Đã lưu cấu hình có hiệu lực từ ' + dmy(FC.date) + '.';
      await load();
    } catch (e) { FC.err = errText(e); }
    FC.busy = false; paint();
  }

  document.addEventListener('click', e => {
    const box = e.target.closest('#fcItems .seg button');
    if (box) { box.parentNode.querySelectorAll('button').forEach(x => x.classList.toggle('on', x === box)); validate(); return; }
    const b = e.target.closest('[data-fc]'); if (!b) return;
    const a = b.dataset.fc;
    if (a === 'ver') { FC.date = b.dataset.v < today() ? today() : b.dataset.v; FC.msg = ''; return paint(); }
    if (a === 'save') return save();
    if (a === 'del') {
      (async () => {
        try { await W.rpc('whs_fed_config_delete', { p_fed: FC.fed, p_from: FC.date }); FC.msg = 'Đã xoá phiên bản ' + dmy(FC.date) + '.'; FC.date = today(); await load(); }
        catch (err) { FC.err = errText(err); }
        paint();
      })();
    }
  });
  document.addEventListener('input', e => { if (e.target.closest && e.target.closest('#fcItems')) validate(); });
  document.addEventListener('change', e => {
    const t = e.target;
    if (t.id === 'fcDate' && t.value) { FC.date = t.value < today() ? today() : t.value; FC.msg = ''; return paint(); }
    if (t.matches && t.matches('[data-fc-fed]')) { FC.fed = t.value; FC.d = null; FC.msg = ''; paint(); reload(); }
  });

  window.srvExtraTabs = (window.srvExtraTabs || []).concat([
    { key: 'cfg', label: () => 'Cấu hình', show: c => canCfg(c), render, load: async () => { try { await load(); FC.err = ''; } catch (e) { FC.err = errText(e); } setTimeout(validate, 0); } },
  ]);

  // Bản dịch: tiếng Anh cho mọi ngôn ngữ khác tiếng Việt (bản dịch riêng từng ngôn ngữ làm sau)
  const EN = {
    'Cấu hình': 'Configuration', 'Cấu hình Liên đoàn / Hiệp hội': 'Federation / Association configuration',
    'Mỗi lần lưu tạo một phiên bản có ngày hiệu lực. Phiên bản đã áp dụng được giữ lại để tính đúng các vòng cũ; chỉ sửa được từ hôm nay trở đi.': 'Each save creates a version with an effective date. Versions already in force are kept so past rounds stay correct; only today onward can be changed.',
    'Chưa có phiên bản riêng – đang dùng cấu hình mặc định.': 'No own version yet – using the default configuration.',
    'Ngày hiệu lực của phiên bản đang soạn': 'Effective date of this version', 'Xoá phiên bản này': 'Delete this version',
    'National Handicap · # mục tuỳ chọn WHS': 'National Handicap · # WHS discretionary items',
    'Discretionary Items theo Rules of Handicapping. Kiểm tra chéo chạy ngay khi sửa.': 'Discretionary Items under the Rules of Handicapping. Cross-checks run as you edit.',
    'Mức tối thiểu và giới hạn': 'Minimums and limits', 'Để trống = dùng mặc định chung (số mờ trong ô).': 'Leave blank to use the platform default (grey number).',
    'Chống gian lận': 'Integrity checks', 'Áp dụng ngay khi lưu, không theo ngày hiệu lực.': 'Applies immediately on save, not by effective date.',
    'Ghi chú thay đổi': 'Change note', 'Ví dụ: theo quyết định Hội đồng ngày …': 'E.g. per Committee decision of …',
    'Lưu cấu hình từ #/#/#': 'Save configuration from #/#/#', 'Đã lưu cấu hình có hiệu lực từ #/#/#.': 'Configuration saved, effective from #/#/#.',
    'Đã xoá phiên bản #/#/#.': 'Version #/#/# deleted.', 'Từ #/#/#': 'From #/#/#', 'đang áp dụng': 'in force', 'sắp áp dụng': 'upcoming',
    'Chỉ số handicap được tính lại theo cấu hình mới ở lần tính tiếp theo của máy chủ.': 'Handicap indexes are recalculated with the new configuration at the next server run.',
    'Chỉ quản trị Liên đoàn / Hiệp hội mới cấu hình được.': 'Only federation / association administrators can configure.',
    'Số hố đã xác nhận tối thiểu để có chỉ số lần đầu': 'Minimum confirmed holes for a first index',
    'Số vòng đã xác nhận tối thiểu để có chỉ số lần đầu': 'Minimum confirmed rounds for a first index',
    'Độ dài tee tối thiểu cho vòng # hố (# = không giới hạn)': 'Minimum tee length for #-hole rounds (# = no limit)',
    'Chỉ số tối đa': 'Maximum index', 'Bạn chơi xác nhận là điểm được tính, không chờ admin': 'Score counts once a playing partner confirms, no admin wait',
    'Cho tra cứu trẻ em bằng đúng mã VNC': 'Allow looking up juniors by exact VNC code',
    'Bạn chơi xác nhận là điểm được tính, không chờ admin phòng': 'Score counts once a playing partner confirms, no venue admin wait',
    'Nhận vòng bật putt tự động (gimme)': 'Accept rounds with auto-putt (gimme)', 'Golfer tự gửi điểm phải kèm ảnh màn hình': 'Self-submitted scores need a screen photo',
    'Admin phòng không xác nhận sau bao nhiêu giờ thì chuyển VN Centre': 'Hours before an unconfirmed round goes to VN Centre',
    'Chỉ nhận vòng chơi trong bao nhiêu ngày gần đây (# = không giới hạn)': 'Only accept rounds played in the last N days (# = no limit)',
    'Chơi thường phải đăng ký vòng trước khi đánh': 'General play rounds must be registered before play',
    'Kiểm tra vị trí khi đăng ký vòng': 'Location check at registration', 'Tắt': 'Off', 'Đánh dấu nếu xa sân': 'Flag if far from course', 'Chặn nếu xa sân': 'Block if far from course',
    'Khoảng cách tối đa tới sân': 'Maximum distance to course',
    'Thời gian chơi tối thiểu vòng # hố (nộp sớm hơn → đánh dấu)': 'Minimum playing time, #-hole round (earlier submission is flagged)',
    'Thời gian chơi tối thiểu vòng # hố': 'Minimum playing time, #-hole round',
    'Đăng ký mà không nộp điểm sau bao nhiêu giờ thì hết hạn': 'Hours before a registered round without a score expires',
    'Marker không xác nhận sau bao nhiêu giờ thì chuyển Hội đồng': 'Hours before an unconfirmed round goes to the Committee',
    'Được huỷ đăng ký trong bao nhiêu phút đầu': 'Minutes allowed to cancel a registration',
    'Mặc định (Có)': 'Default (Yes)', 'Mặc định (Không)': 'Default (No)', 'hố': 'holes', 'vòng': 'rounds', 'giờ': 'hours', 'ngày': 'days', 'phút': 'min',
    'Tài khoản này không có quyền quản trị liên đoàn / hiệp hội này.': 'This account cannot administer this federation / association.',
    'Ngày hiệu lực phải từ hôm nay trở đi. Phiên bản đã áp dụng không sửa được.': 'The effective date must be today or later. Versions already in force cannot be changed.',
    'Phiên bản đã có hiệu lực, không xoá được.': 'This version is already in force and cannot be deleted.',
    'Máy chủ chưa bật chức năng cấu hình (cần chạy bản cập nhật máy chủ).': 'Configuration is not enabled on the server yet (server update required).',
    'Cấu hình chưa hợp lệ – xem các dòng ✗ ở mục # mục tuỳ chọn.': 'Configuration is not valid – see the ✗ lines in the discretionary items.',
  };
  try {
    if (typeof I18N_EN !== 'undefined') Object.keys(EN).forEach(k => { if (!(k in I18N_EN)) I18N_EN[k] = EN[k]; });
    if (typeof BUILTIN_PACKS !== 'undefined') Object.values(BUILTIN_PACKS).forEach(B => { if (B && B.dict) Object.keys(EN).forEach(k => { if (!(k in B.dict)) B.dict[k] = EN[k]; }); });
    if (typeof applyLang === 'function') applyLang();
  } catch (e) { }
})();
