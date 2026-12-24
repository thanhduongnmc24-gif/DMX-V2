/*
  DMX275 — Tab 3: Tem Dịch vụ & Khác (thay thế In Sticker Mẫu 81)
  Sử dụng 100% ảnh gốc độ nét cao từ mientay2.pro cho các mẫu KHÔNG gắn với giá bán sản phẩm:
  - Trả chậm 0% (3 tờ in sẵn 30 / 24 / 15 tem)
  - Bảo hiểm / Bảo hành (BH Rơi vỡ, BH Mở rộng ICT/CE, Tặng BH 1/2 năm, BH 1 đổi 1, Tặng 1 đổi 1)
  - Đặc quyền / Trợ giá TCĐM / Bỏ cũ lấy mới
*/
(function () {
  const ASSET_BASE = '/assets/mwg-stickers/';
  const byId = (id) => document.getElementById(id);

  const SVC_CATS = [
    { id: 'all', label: 'Tất cả' },
    { id: 'tc', label: 'Trả chậm 0%' },
    { id: 'bh', label: 'Bảo hiểm / Bảo hành' },
    { id: 'other', label: 'Đặc quyền / Trợ giá / BCLM' },
  ];

  const SVC_TEMPLATES = [
    // TRẢ CHẬM 0% (nguyên tờ A4 in sẵn, 1 chạm in ngay)
    {
      id: 'tc_ict1',
      cat: 'tc',
      title: 'TRẢ CHẬM 0% | ICT (30 tem/tờ)',
      img: 'tc-0-ict1.png',
      fullSheet: true,
      aspect: '210 / 297',
      sizes: [{ key: 'sheet', label: 'Nguyên tờ A4 (30)', count: 1, cls: 'svct-g-sheet' }],
      fields: [],
    },
    {
      id: 'tc_ict2',
      cat: 'tc',
      title: 'TRẢ CHẬM 0% | Bát giác (24 tem/tờ)',
      img: 'tc-0-ict2.png',
      fullSheet: true,
      aspect: '210 / 297',
      sizes: [{ key: 'sheet', label: 'Nguyên tờ A4 (24)', count: 1, cls: 'svct-g-sheet' }],
      fields: [],
    },
    {
      id: 'tc_ce',
      cat: 'tc',
      title: 'TRẢ CHẬM 0% | CE (15 tem/tờ)',
      img: 'tc-0-ce.png',
      fullSheet: true,
      aspect: '210 / 297',
      sizes: [{ key: 'sheet', label: 'Nguyên tờ A4 (15)', count: 1, cls: 'svct-g-sheet' }],
      fields: [],
    },

    // BẢO HIỂM / BẢO HÀNH
    {
      id: 'bhrv',
      cat: 'bh',
      title: 'BH RƠI VỠ',
      img: 'bhrv.png',
      aspect: '260 / 335',
      sizes: [
        { key: '16', label: '16 tem ICT', count: 16, cls: 'svct-g-16' },
        { key: '4', label: '4 tem CE', count: 4, cls: 'svct-g-4' },
      ],
      defaultSize: '16',
      fields: [
        { key: 'price', label: 'Giá BH', val: '000.000Đ', cls: 'svct-pos-bhrv-price' },
        { key: 'months', label: 'Số tháng', val: 'TRONG 12 THÁNG', cls: 'svct-pos-bhrv-months' },
      ],
    },
    {
      id: 'bhmr',
      cat: 'bh',
      title: 'BH MỞ RỘNG (+1 NĂM)',
      img: 'bhmr.png',
      aspect: '260 / 335',
      sizes: [
        { key: '16', label: '16 tem ICT', count: 16, cls: 'svct-g-16' },
        { key: '4', label: '4 tem CE', count: 4, cls: 'svct-g-4' },
      ],
      defaultSize: '16',
      fields: [{ key: 'price', label: 'Giá chỉ từ', val: '000.000đ', cls: 'svct-pos-bhmr-price' }],
    },
    {
      id: 'tbh1n',
      cat: 'bh',
      title: 'TẶNG BẢO HÀNH 1 NĂM',
      img: 'tbh1n.png',
      aspect: '260 / 335',
      sizes: [
        { key: '4', label: '4 tem CE', count: 4, cls: 'svct-g-4' },
        { key: '16', label: '16 tem ICT', count: 16, cls: 'svct-g-16' },
      ],
      defaultSize: '4',
      fields: [{ key: 'years', label: 'Bảo hành đến', val: '2 NĂM', cls: 'svct-pos-tbh-years' }],
    },
    {
      id: 'tbh2n',
      cat: 'bh',
      title: 'TẶNG BẢO HÀNH 2 NĂM',
      img: 'tbh2n.png',
      aspect: '260 / 335',
      sizes: [
        { key: '4', label: '4 tem CE', count: 4, cls: 'svct-g-4' },
        { key: '16', label: '16 tem ICT', count: 16, cls: 'svct-g-16' },
      ],
      defaultSize: '4',
      fields: [{ key: 'years', label: 'Bảo hành đến', val: '3 NĂM', cls: 'svct-pos-tbh-years' }],
    },
    {
      id: 'bh11',
      cat: 'bh',
      title: 'BH 1 ĐỔI 1 (MUA KÈM)',
      img: 'bh11.png',
      aspect: '260 / 335',
      sizes: [
        { key: '16', label: '16 tem ICT', count: 16, cls: 'svct-g-16' },
        { key: '4', label: '4 tem CE', count: 4, cls: 'svct-g-4' },
      ],
      defaultSize: '16',
      fields: [
        { key: 'lbl', label: 'Nhãn', val: 'CHỈ TỪ:', cls: 'svct-pos-bh11-lbl' },
        { key: 'price', label: 'Giá', val: '000.000Đ', cls: 'svct-pos-bh11-price' },
      ],
    },
    {
      id: 'tbh11',
      cat: 'bh',
      title: 'TẶNG 1 ĐỔI 1 (Áp dụng lỗi NSX)',
      img: 'tbh11-1n.png',
      aspect: '260 / 335',
      sizes: [
        { key: '4', label: '4 tem CE', count: 4, cls: 'svct-g-4' },
        { key: '16', label: '16 tem ICT', count: 16, cls: 'svct-g-16' },
      ],
      defaultSize: '4',
      fields: [],
    },

    // ĐẶC QUYỀN / TRỢ GIÁ / BỎ CŨ LẤY MỚI
    {
      id: 'spdq_ict',
      cat: 'other',
      title: 'SP ĐẶC QUYỀN (Cờ ICT)',
      img: 'spdq-ict.jpg',
      aspect: '120 / 260',
      sizes: [
        { key: '20', label: '20 tem ICT', count: 20, cls: 'svct-g-20' },
        { key: '8', label: '8 tem vừa', count: 8, cls: 'svct-g-8' },
      ],
      defaultSize: '20',
      fields: [],
    },
    {
      id: 'spdq_ce',
      cat: 'other',
      title: 'SP ĐẶC QUYỀN (Bát giác CE)',
      img: 'spdq-ce.png',
      aspect: '1 / 1',
      sizes: [
        { key: '6', label: '6 tem CE', count: 6, cls: 'svct-g-6' },
        { key: '4', label: '4 tem CE', count: 4, cls: 'svct-g-4sq' },
      ],
      defaultSize: '6',
      fields: [
        { key: 'l1', label: 'Dòng 1', val: 'SẢN PHẨM', cls: 'svct-pos-dq-l1' },
        { key: 'l2', label: 'Dòng 2', val: 'ĐẶC QUYỀN', cls: 'svct-pos-dq-l2' },
      ],
    },
    {
      id: 'tcdm',
      cat: 'other',
      title: 'TRỢ GIÁ TCĐM (Lên đời!)',
      img: 'tcdm.jpg',
      aspect: '1.52 / 1',
      sizes: [
        { key: '6', label: '6 tem / tờ', count: 6, cls: 'svct-g-6rect' },
        { key: '2', label: '2 tem lớn', count: 2, cls: 'svct-g-2' },
      ],
      defaultSize: '6',
      fields: [{ key: 'val', label: 'Mức trợ giá', val: '2 TRIỆU', cls: 'svct-pos-tcdm-val' }],
    },
    {
      id: 'bclm',
      cat: 'other',
      title: 'BỎ CŨ LẤY MỚI',
      img: 'bclm.png',
      aspect: '1 / 1',
      sizes: [
        { key: '6', label: '6 tem / tờ', count: 6, cls: 'svct-g-6' },
        { key: '4', label: '4 tem vừa', count: 4, cls: 'svct-g-4sq' },
        { key: '2', label: '2 tem lớn', count: 2, cls: 'svct-g-2' },
      ],
      defaultSize: '6',
      fields: [{ key: 'val', label: 'Giảm thêm', val: '1.5 TRIỆU', cls: 'svct-pos-bclm-val' }],
    },
  ];

  const svcState = {
    cat: 'all',
    templateId: 'bhrv',
    sizeKey: '16',
    slots: [],
    fieldVis: {}, // { fieldKey: boolean } — mặc định true (hiện)
    inited: false,
  };

  const esc = (v) =>
    String(v ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');

  const getTpl = (id) => SVC_TEMPLATES.find((t) => t.id === id) || SVC_TEMPLATES[0];
  const getSize = (tpl, key) => tpl.sizes.find((s) => s.key === key) || tpl.sizes[0];

  function resetSlots(keep = false) {
    const tpl = getTpl(svcState.templateId);
    const sz = getSize(tpl, svcState.sizeKey);
    const base = {};
    for (const f of tpl.fields) base[f.key] = f.val;
    svcState.slots = Array.from({ length: sz.count }, (_, i) =>
      keep && svcState.slots[i] ? { ...base, ...svcState.slots[i] } : { ...base }
    );
    if (!keep) {
      svcState.fieldVis = {};
      for (const f of tpl.fields) svcState.fieldVis[f.key] = true;
    }
  }

  function renderFieldsPanel() {
    const wrap = byId('svct-fields-panel');
    if (!wrap) return;
    const tpl = getTpl(svcState.templateId);
    if (!tpl.fields.length) {
      wrap.innerHTML = `<div class="svct-fields-empty">Mẫu in sẵn nguyên bản (không có ô chữ tùy chỉnh).</div>`;
      return;
    }
    const first = svcState.slots[0] || {};
    wrap.innerHTML = `
      <div class="svct-fields-title">Nội dung hiển thị &amp; sửa chữ</div>
      <div class="svct-fields-list">
        ${tpl.fields
          .map((f) => {
            const visible = svcState.fieldVis[f.key] !== false;
            const val = first[f.key] ?? f.val;
            return `
              <div class="svct-field-row">
                <label class="stk-radio-opt svct-field-chk">
                  <input type="checkbox" class="svct-vis-chk" data-fkey="${f.key}" ${visible ? 'checked' : ''} />
                  <span>${esc(f.label)}</span>
                </label>
                <input
                  type="text"
                  class="svct-panel-inp"
                  data-fkey="${f.key}"
                  value="${esc(val)}"
                  placeholder="${esc(f.val)}"
                  ${visible ? '' : 'disabled'}
                />
              </div>`;
          })
          .join('')}
      </div>`;
  }

  function renderGallery() {
    const catWrap = byId('svct-cat-tabs');
    const grid = byId('svct-tpl-grid');
    if (!catWrap || !grid) return;

    catWrap.innerHTML = SVC_CATS.map(
      (c) => `<button type="button" class="svct-cat-btn ${svcState.cat === c.id ? 'active' : ''}" data-cat="${c.id}">${c.label}</button>`
    ).join('');

    const list = svcState.cat === 'all' ? SVC_TEMPLATES : SVC_TEMPLATES.filter((t) => t.cat === svcState.cat);
    grid.innerHTML = list
      .map((tpl) => {
        const active = tpl.id === svcState.templateId;
        const sizeBtns = tpl.sizes
          .map(
            (sz) =>
              `<button type="button" class="svct-sz-pill ${active && svcState.sizeKey === sz.key ? 'active' : ''}" data-tpl="${tpl.id}" data-sz="${sz.key}">${sz.label}</button>`
          )
          .join('');
        return `<div class="svct-tpl-card ${active ? 'active' : ''}">
          <button type="button" class="svct-tpl-thumb" data-tpl="${tpl.id}" data-sz="${tpl.defaultSize || tpl.sizes[0].key}">
            <img src="${ASSET_BASE}${tpl.img}" alt="${esc(tpl.title)}" loading="lazy" />
          </button>
          <div class="svct-tpl-title">${esc(tpl.title)}</div>
          <div class="svct-sz-row">${sizeBtns}</div>
        </div>`;
      })
      .join('');
  }

  function buildCellHtml(tpl, sz, slotData, idx, forPrint = false) {
    const fieldsHtml = tpl.fields
      .filter((f) => svcState.fieldVis[f.key] !== false)
      .map((f) => {
        const val = slotData[f.key] ?? f.val;
        if (forPrint) {
          return `<div class="svct-field ${f.cls}">${esc(val)}</div>`;
        }
        return `<input type="text" class="svct-field svct-inp ${f.cls}" data-slot="${idx}" data-field="${f.key}" value="${esc(val)}" aria-label="${esc(f.label)} ô ${idx + 1}" />`;
      })
      .join('');

    return `<div class="svct-cell ${tpl.fullSheet ? 'svct-cell-full' : ''}" style="aspect-ratio: ${tpl.aspect};">
      <img src="${ASSET_BASE}${tpl.img}" alt="" class="svct-img" />
      ${fieldsHtml}
    </div>`;
  }

  function renderSheet() {
    const sheet = byId('svct-paper-sheet');
    const meta = byId('svct-active-meta');
    const fillBtn = byId('btn-svct-fill-all');
    if (!sheet) return;

    const tpl = getTpl(svcState.templateId);
    const sz = getSize(tpl, svcState.sizeKey);
    if (meta) meta.textContent = `${tpl.title} · ${sz.label}`;
    if (fillBtn) fillBtn.classList.toggle('hidden', tpl.fields.length === 0 || sz.count <= 1);

    sheet.className = `svct-paper ${sz.cls}`;
    sheet.innerHTML = svcState.slots.map((d, i) => buildCellHtml(tpl, sz, d, i, false)).join('');
    renderFieldsPanel();
    fitPaper();
  }

  function fitPaper() {
    const vp = byId('svct-preview-wrap');
    const scaler = byId('svct-paper-scaler');
    const sheet = byId('svct-paper-sheet');
    if (!vp || !scaler || !sheet) return;
    const availW = Math.max(240, vp.clientWidth - 20);
    const baseW = 794;
    const baseH = 1122;
    const scale = Math.min(1, availW / baseW);
    sheet.style.transform = `scale(${scale})`;
    scaler.style.width = `${Math.round(baseW * scale)}px`;
    scaler.style.height = `${Math.round(baseH * scale)}px`;
  }

  function printSheet() {
    const tpl = getTpl(svcState.templateId);
    const sz = getSize(tpl, svcState.sizeKey);
    const cellsHtml = svcState.slots.map((d, i) => buildCellHtml(tpl, sz, d, i, true)).join('');
    const origin = window.location.origin;

    const html = `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8" />
  <base href="${origin}/" />
  <title>In ${esc(tpl.title)}</title>
  <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Be+Vietnam+Pro:wght@600;800;900&family=Oswald:wght@600;700&display=swap" />
  <style>
    @page { size: A4 portrait; margin: 0; }
    * { box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
    html, body { margin: 0; padding: 0; background: #fff; }
    .svct-paper { width: 210mm; height: 297mm; padding: ${tpl.fullSheet ? '0' : '6mm'}; background: #fff; display: grid; align-items: center; justify-items: center; gap: ${tpl.fullSheet ? '0' : '3mm'}; overflow: hidden; }
    .svct-g-sheet { grid-template-columns: 1fr; grid-template-rows: 1fr; }
    .svct-g-16 { grid-template-columns: repeat(4, 1fr); grid-template-rows: repeat(4, 1fr); }
    .svct-g-20 { grid-template-columns: repeat(5, 1fr); grid-template-rows: repeat(4, 1fr); }
    .svct-g-8 { grid-template-columns: repeat(4, 1fr); grid-template-rows: repeat(2, 1fr); }
    .svct-g-4 { grid-template-columns: repeat(2, 1fr); grid-template-rows: repeat(2, 1fr); }
    .svct-g-4sq { grid-template-columns: repeat(2, 1fr); grid-template-rows: repeat(2, 1fr); }
    .svct-g-6, .svct-g-6rect { grid-template-columns: repeat(2, 1fr); grid-template-rows: repeat(3, 1fr); }
    .svct-g-2 { grid-template-columns: 1fr; grid-template-rows: repeat(2, 1fr); }
    .svct-cell { position: relative; max-width: 100%; max-height: 100%; width: 100%; overflow: hidden; container-type: inline-size; }
    .svct-cell-full { width: 100%; height: 100%; }
    .svct-img { width: 100%; height: 100%; object-fit: contain; display: block; }
    .svct-field { position: absolute; left: 0; right: 0; margin-inline: auto; text-align: center; font-family: 'Oswald', 'Be Vietnam Pro', sans-serif; font-weight: 900; color: #000; text-transform: uppercase; line-height: 1; white-space: nowrap; }
    .svct-pos-bhrv-price { top: 53%; font-size: 16cqw; width: 76%; }
    .svct-pos-bhrv-months { top: 83.2%; font-size: 6.2cqw; width: 64%; }
    .svct-pos-bhmr-price { top: 73%; font-size: 12.8cqw; width: 64%; }
    .svct-pos-tbh-years { top: 74%; font-size: 16cqw; width: 66%; }
    .svct-pos-bh11-lbl { top: 63.5%; font-size: 8.5cqw; width: 66%; }
    .svct-pos-bh11-price { top: 72.5%; font-size: 13.2cqw; width: 66%; }
    .svct-pos-dq-l1 { top: 34%; font-size: 10.5cqw; width: 70%; }
    .svct-pos-dq-l2 { top: 47%; font-size: 13.5cqw; width: 74%; }
    .svct-pos-tcdm-val { top: 42%; font-size: 18cqw; color: #fff !important; width: 82%; text-shadow: 0 2px 0 rgba(0,0,0,0.28); }
    .svct-pos-bclm-val { top: 68.8%; font-size: 10cqw; width: 54%; }
  </style>
</head>
<body>
  <div class="svct-paper ${sz.cls}">${cellsHtml}</div>
  <script>
    window.addEventListener('load', function() {
      setTimeout(function() { window.print(); }, 250);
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

  function selectTpl(id, sizeKey) {
    const tpl = getTpl(id);
    const sz = getSize(tpl, sizeKey || tpl.defaultSize);
    const changed = svcState.templateId !== tpl.id;
    svcState.templateId = tpl.id;
    svcState.sizeKey = sz.key;
    resetSlots(!changed);
    renderGallery();
    renderSheet();
  }

  function bindEvents() {
    byId('svct-cat-tabs')?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-cat]');
      if (!btn) return;
      svcState.cat = btn.dataset.cat;
      renderGallery();
    });
    byId('svct-tpl-grid')?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-tpl][data-sz]');
      if (!btn) return;
      selectTpl(btn.dataset.tpl, btn.dataset.sz);
    });
    byId('svct-paper-sheet')?.addEventListener('input', (e) => {
      const inp = e.target.closest('.svct-inp');
      if (!inp) return;
      const idx = Number(inp.dataset.slot);
      const fk = inp.dataset.field;
      if (Number.isInteger(idx) && svcState.slots[idx]) {
        svcState.slots[idx][fk] = inp.value;
        // Đồng bộ ô nhập bên thanh điều khiển nếu đang sửa ô #1
        if (idx === 0) {
          const sideInp = byId('svct-fields-panel')?.querySelector(`.svct-panel-inp[data-fkey="${fk}"]`);
          if (sideInp) sideInp.value = inp.value;
        }
      }
    });
    byId('svct-fields-panel')?.addEventListener('change', (e) => {
      const chk = e.target.closest('.svct-vis-chk');
      if (!chk) return;
      const fk = chk.dataset.fkey;
      svcState.fieldVis[fk] = Boolean(chk.checked);
      renderSheet();
    });
    byId('svct-fields-panel')?.addEventListener('input', (e) => {
      const inp = e.target.closest('.svct-panel-inp');
      if (!inp) return;
      const fk = inp.dataset.fkey;
      svcState.slots = svcState.slots.map((s) => ({ ...s, [fk]: inp.value }));
      byId('svct-paper-sheet')
        ?.querySelectorAll(`.svct-inp[data-field="${fk}"]`)
        .forEach((el) => {
          el.value = inp.value;
        });
    });
    byId('btn-svct-fill-all')?.addEventListener('click', () => {
      if (!svcState.slots.length) return;
      const first = { ...svcState.slots[0] };
      svcState.slots = svcState.slots.map(() => ({ ...first }));
      renderSheet();
      window.DMX275Core?.showToast?.(`Đã áp dụng ô 1 cho cả ${svcState.slots.length} tem!`, 'success');
    });
    byId('btn-svct-reset')?.addEventListener('click', () => {
      resetSlots(false);
      renderSheet();
    });
    byId('btn-svct-print')?.addEventListener('click', printSheet);
    window.addEventListener('resize', () => {
      const panel = byId('stk-panel-service');
      if (panel && !panel.classList.contains('hidden')) fitPaper();
    });
  }

  function init() {
    if (svcState.inited) {
      fitPaper();
      return;
    }
    if (!byId('stk-panel-service')) return;
    svcState.inited = true;
    resetSlots(false);
    renderGallery();
    renderSheet();
    bindEvents();
  }

  window.DMXServiceStickers = { init, fitPaper };
})();
