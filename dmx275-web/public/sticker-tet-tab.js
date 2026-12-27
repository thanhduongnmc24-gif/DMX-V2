/*
  DMX275 — Tab 4: Decor Tết (In Decor Tết 1/2/4 ảnh/A4 & A8 Phụ kiện chữ Tết thư pháp)
  - Mục 1: Decor Tết (ảnh gốc từ mientay2.pro/in-online/decor/tet/1/), thiết lập in 1, 2 hoặc 4 ảnh trên 1 tờ A4.
  - Mục 2: A8 Phụ kiện (ảnh chữ Tết thư pháp tách từ file CHỮ TẾT THƯ PHÁP.docx), mặc định 15 ảnh/tờ A4 ngang (5×3 chuẩn file gốc).
*/
(function () {
  const ASSET_BASE = '/assets/mwg-stickers/';
  const byId = (id) => document.getElementById(id);

  const TET_TEMPLATES = [
    {
      id: 'decor_tet_1',
      badge: 'mientay2.pro',
      title: 'Decor Tết (Chữ Tết hình thoi)',
      subtitle: 'Hỗ trợ chọn in 1, 2 hoặc 4 ảnh trên 1 tờ A4',
      img: 'decor-tet-1.png',
      defaultLayout: '1',
      layouts: [
        { key: '1', label: '1 ảnh / A4', count: 1, defaultOrient: 'portrait', padMm: 6, gapMm: 0 },
        { key: '2', label: '2 ảnh / A4', count: 2, defaultOrient: 'portrait', padMm: 6, gapMm: 4 },
        { key: '4', label: '4 ảnh / A4', count: 4, defaultOrient: 'portrait', padMm: 6, gapMm: 4 },
      ],
    },
    {
      id: 'a8_phukien',
      badge: 'File đính kèm',
      title: 'A8 Phụ kiện (Chữ Tết thư pháp)',
      subtitle: 'Chuẩn 15 ảnh / tờ A4 ngang (5×3) từ file CHỮ TẾT THƯ PHÁP',
      img: 'decor-tet-a8-phukien.jpg',
      defaultLayout: '15',
      layouts: [
        { key: '15', label: '15 ảnh A8 (5×3)', count: 15, defaultOrient: 'landscape', padMm: 18, gapMm: 3 },
        { key: '16', label: '16 ảnh (4×4)', count: 16, defaultOrient: 'portrait', padMm: 8, gapMm: 3 },
        { key: '4', label: '4 ảnh / A4', count: 4, defaultOrient: 'portrait', padMm: 8, gapMm: 4 },
        { key: '2', label: '2 ảnh / A4', count: 2, defaultOrient: 'portrait', padMm: 8, gapMm: 4 },
        { key: '1', label: '1 ảnh / A4', count: 1, defaultOrient: 'portrait', padMm: 8, gapMm: 0 },
      ],
    },
  ];

  const tetState = {
    templateId: 'decor_tet_1',
    layoutKey: '1',
    orient: 'portrait', // 'portrait' | 'landscape'
    padMm: 6,
    gapMm: 4,
    cutLines: false,
    inited: false,
  };

  const esc = (v) =>
    String(v ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');

  const getTpl = (id) => TET_TEMPLATES.find((t) => t.id === id) || TET_TEMPLATES[0];
  const getLayout = (tpl, key) => tpl.layouts.find((l) => l.key === key) || tpl.layouts[0];

  function getGridDims(count, orient) {
    const isLand = orient === 'landscape';
    if (count === 1) return { cols: 1, rows: 1 };
    if (count === 2) return isLand ? { cols: 2, rows: 1 } : { cols: 1, rows: 2 };
    if (count === 4) return { cols: 2, rows: 2 };
    if (count === 15) return isLand ? { cols: 5, rows: 3 } : { cols: 3, rows: 5 };
    if (count === 16) return { cols: 4, rows: 4 };
    const cols = Math.ceil(Math.sqrt(count));
    const rows = Math.ceil(count / cols);
    return { cols, rows };
  }

  function renderGallery() {
    const grid = byId('tet-tpl-grid');
    if (!grid) return;

    grid.innerHTML = TET_TEMPLATES.map((tpl) => {
      const active = tpl.id === tetState.templateId;
      const pills = tpl.layouts
        .map(
          (ly) =>
            `<button type="button" class="svct-sz-pill ${active && tetState.layoutKey === ly.key ? 'active' : ''}" data-tet-tpl="${tpl.id}" data-tet-ly="${ly.key}">${esc(ly.label)}</button>`
        )
        .join('');
      return `<div class="svct-tpl-card tet-tpl-card ${active ? 'active' : ''}">
        <button type="button" class="svct-tpl-thumb tet-tpl-thumb" data-tet-tpl="${tpl.id}" data-tet-ly="${tpl.defaultLayout}">
          <img src="${ASSET_BASE}${tpl.img}" alt="${esc(tpl.title)}" loading="lazy" />
        </button>
        <div class="tet-tpl-badge">${esc(tpl.badge)}</div>
        <div class="svct-tpl-title">${esc(tpl.title)}</div>
        <div class="tet-tpl-sub">${esc(tpl.subtitle)}</div>
        <div class="svct-sz-row">${pills}</div>
      </div>`;
    }).join('');
  }

  function renderControls() {
    const tpl = getTpl(tetState.templateId);
    const lyWrap = byId('tet-layout-pills');
    if (lyWrap) {
      lyWrap.innerHTML = tpl.layouts
        .map(
          (ly) =>
            `<button type="button" class="tet-opt-btn ${tetState.layoutKey === ly.key ? 'active' : ''}" data-tet-ly-btn="${ly.key}">${esc(ly.label)}</button>`
        )
        .join('');
    }

    const orientWrap = byId('tet-orient-pills');
    if (orientWrap) {
      orientWrap.querySelectorAll('[data-tet-orient]').forEach((btn) => {
        btn.classList.toggle('active', btn.dataset.tetOrient === tetState.orient);
      });
    }

    const padInp = byId('tet-pad-mm');
    const padVal = byId('tet-pad-val');
    if (padInp) padInp.value = String(tetState.padMm);
    if (padVal) padVal.textContent = `${tetState.padMm} mm`;

    const gapInp = byId('tet-gap-mm');
    const gapVal = byId('tet-gap-val');
    if (gapInp) gapInp.value = String(tetState.gapMm);
    if (gapVal) gapVal.textContent = `${tetState.gapMm} mm`;

    const cutChk = byId('tet-cut-lines');
    if (cutChk) cutChk.checked = Boolean(tetState.cutLines);
  }

  function renderSheet() {
    const sheet = byId('tet-paper-sheet');
    const meta = byId('tet-active-meta');
    if (!sheet) return;

    const tpl = getTpl(tetState.templateId);
    const ly = getLayout(tpl, tetState.layoutKey);
    const { cols, rows } = getGridDims(ly.count, tetState.orient);
    const isLand = tetState.orient === 'landscape';

    // 1mm ~ 3.78px trên bản xem trước A4 (794x1122 px cho 210x297 mm)
    const MM_TO_PX = 794 / 210;
    const padPx = Math.round(tetState.padMm * MM_TO_PX);
    const gapPx = ly.count > 1 ? Math.round(tetState.gapMm * MM_TO_PX) : 0;

    if (meta) {
      meta.textContent = `${tpl.title} · ${ly.label} (${cols}×${rows} · A4 ${isLand ? 'ngang' : 'dọc'})`;
    }

    sheet.className = `tet-paper ${isLand ? 'is-landscape' : 'is-portrait'} ${tetState.cutLines ? 'show-cut' : ''}`;
    sheet.style.padding = `${padPx}px`;
    sheet.style.gap = `${gapPx}px`;
    sheet.style.gridTemplateColumns = `repeat(${cols}, minmax(0, 1fr))`;
    sheet.style.gridTemplateRows = `repeat(${rows}, minmax(0, 1fr))`;

    const cellHtml = `<div class="tet-cell"><img src="${ASSET_BASE}${tpl.img}" alt="${esc(tpl.title)}" class="tet-img" /></div>`;
    sheet.innerHTML = Array.from({ length: ly.count }, () => cellHtml).join('');

    renderControls();
    fitPaper();
  }

  function fitPaper() {
    const vp = byId('tet-preview-wrap');
    const scaler = byId('tet-paper-scaler');
    const sheet = byId('tet-paper-sheet');
    if (!vp || !scaler || !sheet) return;

    const isLand = tetState.orient === 'landscape';
    const baseW = isLand ? 1122 : 794;
    const baseH = isLand ? 794 : 1122;
    const availW = Math.max(240, vp.clientWidth - 20);
    const scale = Math.min(1, availW / baseW);

    sheet.style.width = `${baseW}px`;
    sheet.style.height = `${baseH}px`;
    sheet.style.transform = `scale(${scale})`;
    scaler.style.width = `${Math.round(baseW * scale)}px`;
    scaler.style.height = `${Math.round(baseH * scale)}px`;
  }

  function printSheet() {
    const tpl = getTpl(tetState.templateId);
    const ly = getLayout(tpl, tetState.layoutKey);
    const { cols, rows } = getGridDims(ly.count, tetState.orient);
    const isLand = tetState.orient === 'landscape';
    const pageW = isLand ? '297mm' : '210mm';
    const pageH = isLand ? '210mm' : '297mm';
    const padMm = Math.max(0, Number(tetState.padMm) || 0);
    const gapMm = ly.count > 1 ? Math.max(0, Number(tetState.gapMm) || 0) : 0;
    const origin = window.location.origin;

    const cellsHtml = Array.from(
      { length: ly.count },
      () => `<div class="tet-cell"><img src="${ASSET_BASE}${tpl.img}" alt="" class="tet-img" /></div>`
    ).join('');

    const html = `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8" />
  <base href="${origin}/" />
  <title>In ${esc(tpl.title)} (${esc(ly.label)})</title>
  <style>
    @page { size: A4 ${isLand ? 'landscape' : 'portrait'}; margin: 0; }
    * { box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
    html, body { margin: 0; padding: 0; background: #fff; }
    .tet-paper {
      width: ${pageW};
      height: ${pageH};
      padding: ${padMm}mm;
      gap: ${gapMm}mm;
      background: #fff;
      display: grid;
      grid-template-columns: repeat(${cols}, minmax(0, 1fr));
      grid-template-rows: repeat(${rows}, minmax(0, 1fr));
      align-items: center;
      justify-items: center;
      overflow: hidden;
    }
    .tet-cell {
      width: 100%;
      height: 100%;
      min-width: 0;
      min-height: 0;
      display: flex;
      align-items: center;
      justify-content: center;
      overflow: hidden;
      ${tetState.cutLines ? 'border: 0.35mm dashed #94a3b8;' : ''}
    }
    .tet-img {
      max-width: 100%;
      max-height: 100%;
      width: 100%;
      height: 100%;
      object-fit: contain;
      display: block;
    }
  </style>
</head>
<body>
  <div class="tet-paper">${cellsHtml}</div>
  <script>
    window.addEventListener('load', function() {
      var imgs = Array.prototype.slice.call(document.images || []);
      var wait = imgs.map(function(img) {
        if (img.complete) return Promise.resolve();
        return new Promise(function(res) {
          img.addEventListener('load', res, { once: true });
          img.addEventListener('error', res, { once: true });
        });
      });
      Promise.all(wait).then(function() {
        setTimeout(function() { window.print(); }, 200);
      });
    });
  </script>
</body>
</html>`;

    const win = window.open('', '_blank');
    if (win) {
      win.document.open();
      win.document.write(html);
      win.document.close();
    } else if (window.DMX275Core?.showToast) {
      window.DMX275Core.showToast('Trình duyệt đang chặn cửa sổ in. Hãy cho phép popup.', 'error');
    }
  }

  function applySelection(tplId, layoutKey) {
    const tpl = getTpl(tplId);
    const ly = getLayout(tpl, layoutKey || tpl.defaultLayout);
    tetState.templateId = tpl.id;
    tetState.layoutKey = ly.key;
    tetState.orient = ly.defaultOrient || 'portrait';
    tetState.padMm = ly.padMm;
    tetState.gapMm = ly.gapMm;
    renderGallery();
    renderSheet();
  }

  function bindEvents() {
    byId('tet-tpl-grid')?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-tet-tpl]');
      if (!btn) return;
      applySelection(btn.dataset.tetTpl, btn.dataset.tetLy);
    });

    byId('tet-layout-pills')?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-tet-ly-btn]');
      if (!btn) return;
      applySelection(tetState.templateId, btn.dataset.tetLyBtn);
    });

    byId('tet-orient-pills')?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-tet-orient]');
      if (!btn) return;
      tetState.orient = btn.dataset.tetOrient === 'landscape' ? 'landscape' : 'portrait';
      renderSheet();
    });

    byId('tet-pad-mm')?.addEventListener('input', (e) => {
      tetState.padMm = Math.max(0, Math.min(30, Number(e.target.value) || 0));
      renderSheet();
    });

    byId('tet-gap-mm')?.addEventListener('input', (e) => {
      tetState.gapMm = Math.max(0, Math.min(20, Number(e.target.value) || 0));
      renderSheet();
    });

    byId('tet-cut-lines')?.addEventListener('change', (e) => {
      tetState.cutLines = Boolean(e.target.checked);
      renderSheet();
    });

    byId('btn-tet-reset')?.addEventListener('click', () => {
      const tpl = getTpl(tetState.templateId);
      tetState.cutLines = false;
      applySelection(tpl.id, tpl.defaultLayout);
    });

    byId('btn-tet-print')?.addEventListener('click', printSheet);

    window.addEventListener('resize', () => {
      const panel = byId('stk-panel-tet');
      if (panel && !panel.classList.contains('hidden')) fitPaper();
    });
  }

  function init() {
    if (tetState.inited) {
      fitPaper();
      return;
    }
    if (!byId('stk-panel-tet')) return;
    tetState.inited = true;
    applySelection('decor_tet_1', '1');
    bindEvents();
  }

  window.DMXTetDecor = { init, fitPaper };
})();
