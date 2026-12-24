/*
  DMX275 — Module Mẫu Sticker B&W In Nhanh (tham khảo cấu trúc mientay2.pro/in-online/sticker/, 100% vector gốc SVG/CSS)
  - 5 nhóm: Điền thông tin, Giá chéo, Trả chậm, Bảo hiểm / Bảo hành, Khác
  - Sửa trực tiếp trên mẫu (WYSIWYG), 1 chạm "Áp dụng ô 1 cho cả tờ", chỉnh cỡ chữ, chọn khổ A4/A5, in nét B&W laser/decal
  - Tự thu phóng vừa khung màn hình (không bị tràn/che như bản gốc), kèm hướng dẫn in 4 bước Chrome/Cốc Cốc
*/
(function () {
  const { $ } = window.DMX275Core || {};
  const byId = (id) => ($ ? $(id) : document.getElementById(id));

  const CATS = [
    { id: 'all', label: 'Tất cả' },
    { id: 'fill', label: 'Điền thông tin' },
    { id: 'cross', label: 'Giá chéo' },
    { id: 'installment', label: 'Trả chậm' },
    { id: 'insurance', label: 'Bảo hiểm / BH' },
    { id: 'other', label: 'Khác' },
  ];

  // Các mẫu B&W laser sắc nét (khung SVG/CSS 100% gốc, không phụ thuộc ảnh ngoài)
  const TEMPLATES = [
    // 1. ĐIỀN THÔNG TIN (5 mẫu × 3 size: 6/2/1 tờ)
    {
      id: 'ptg',
      cat: 'fill',
      title: 'PHẦN TRĂM GIẢM',
      desc: 'Khung bát giác viền đậm, hiện % giảm lớn + thời gian áp dụng.',
      sizes: [
        { key: '6', label: 'Nhỏ (6)', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '2', label: 'Vừa (2)', count: 2, cols: 1, cls: 'stkt-g-2' },
        { key: '1', label: 'Lớn (1)', count: 1, cols: 1, cls: 'stkt-g-1' },
      ],
      defaultSize: '6',
      defaultPricePt: 112,
      priceHint: 'Cỡ % giảm',
      frame: 'octagon',
      fields: [
        { key: 'name', label: 'Tên SP', val: 'TÊN SẢN PHẨM', cls: 'stkt-f-top' },
        { key: 'main', label: '% giảm', val: '-20%', cls: 'stkt-f-hero stkt-f-price' },
        { key: 'subLabel', label: 'Nhãn', val: 'THỜI GIAN ÁP DỤNG:', cls: 'stkt-f-lbl' },
        { key: 'date', label: 'Thời gian', val: '01.12 - 31.12', cls: 'stkt-f-date' },
      ],
    },
    {
      id: 'gg_u1m',
      cat: 'fill',
      title: 'GẠCH GIÁ (< 1 TRIỆU)',
      desc: 'Tối ưu chữ số ngắn 000.000đ, gạch giá gốc nổi bật.',
      sizes: [
        { key: '6', label: 'Nhỏ (6)', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '2', label: 'Vừa (2)', count: 2, cols: 1, cls: 'stkt-g-2' },
        { key: '1', label: 'Lớn (1)', count: 1, cols: 1, cls: 'stkt-g-1' },
      ],
      defaultSize: '6',
      defaultPricePt: 70,
      priceHint: 'Cỡ giá mới',
      frame: 'octagon',
      fields: [
        { key: 'name', label: 'Tên SP', val: 'TÊN SẢN PHẨM', cls: 'stkt-f-top' },
        { key: 'old', label: 'Giá gốc', val: '990.000đ', cls: 'stkt-f-old' },
        { key: 'main', label: 'Giá giảm', val: '690.000đ', cls: 'stkt-f-hero stkt-f-price' },
        { key: 'subLabel', label: 'Nhãn', val: 'THỜI GIAN ÁP DỤNG:', cls: 'stkt-f-lbl' },
        { key: 'date', label: 'Thời gian', val: '01.12 - 31.12', cls: 'stkt-f-date' },
      ],
    },
    {
      id: 'gg_o1m',
      cat: 'fill',
      title: 'GẠCH GIÁ (> 1 TRIỆU)',
      desc: 'Tối ưu chữ số dài 00.000.000đ không bị cắt mép.',
      sizes: [
        { key: '6', label: 'Nhỏ (6)', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '2', label: 'Vừa (2)', count: 2, cols: 1, cls: 'stkt-g-2' },
        { key: '1', label: 'Lớn (1)', count: 1, cols: 1, cls: 'stkt-g-1' },
      ],
      defaultSize: '6',
      defaultPricePt: 58,
      priceHint: 'Cỡ giá mới',
      frame: 'octagon',
      fields: [
        { key: 'name', label: 'Tên SP', val: 'TÊN SẢN PHẨM', cls: 'stkt-f-top' },
        { key: 'old', label: 'Giá gốc', val: '12.990.000đ', cls: 'stkt-f-old' },
        { key: 'main', label: 'Giá giảm', val: '9.990.000đ', cls: 'stkt-f-hero stkt-f-price' },
        { key: 'subLabel', label: 'Nhãn', val: 'THỜI GIAN ÁP DỤNG:', cls: 'stkt-f-lbl' },
        { key: 'date', label: 'Thời gian', val: '01.12 - 31.12', cls: 'stkt-f-date' },
      ],
    },
    {
      id: 'pmh',
      cat: 'fill',
      title: 'PHIẾU MUA HÀNG',
      desc: 'Nhấn mạnh tặng PMH kèm tên sản phẩm & hạn áp dụng.',
      sizes: [
        { key: '6', label: 'Nhỏ (6)', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '2', label: 'Vừa (2)', count: 2, cols: 1, cls: 'stkt-g-2' },
        { key: '1', label: 'Lớn (1)', count: 1, cols: 1, cls: 'stkt-g-1' },
      ],
      defaultSize: '6',
      defaultPricePt: 66,
      priceHint: 'Cỡ mệnh giá',
      frame: 'octagon',
      fields: [
        { key: 'name', label: 'Tên SP', val: 'TÊN SẢN PHẨM', cls: 'stkt-f-top' },
        { key: 'badge', label: 'Nhãn PMH', val: 'TẶNG PHIẾU MUA HÀNG', cls: 'stkt-f-badge' },
        { key: 'main', label: 'Mệnh giá', val: '500.000đ', cls: 'stkt-f-hero stkt-f-price' },
        { key: 'subLabel', label: 'Nhãn', val: 'THỜI GIAN ÁP DỤNG:', cls: 'stkt-f-lbl' },
        { key: 'date', label: 'Thời gian', val: '01.12 - 31.12', cls: 'stkt-f-date' },
      ],
    },
    {
      id: 'grq',
      cat: 'fill',
      title: 'GIÁ RẺ QUÁ',
      desc: 'Chữ số siêu đậm, hỗ trợ chỉnh nhanh cỡ chữ giá trực tiếp.',
      sizes: [
        { key: '6', label: 'Nhỏ (6)', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '2', label: 'Vừa (2)', count: 2, cols: 1, cls: 'stkt-g-2' },
        { key: '1', label: 'Lớn (1)', count: 1, cols: 1, cls: 'stkt-g-1' },
      ],
      defaultSize: '6',
      defaultPricePt: 58,
      priceHint: 'Cỡ giá',
      frame: 'double',
      fields: [
        { key: 'name', label: 'Tên SP', val: 'TÊN SẢN PHẨM', cls: 'stkt-f-top' },
        { key: 'badge', label: 'Nhãn', val: 'GIẢM CÒN', cls: 'stkt-f-badge-solid' },
        { key: 'main', label: 'Giá bán', val: '10.990.000', cls: 'stkt-f-hero stkt-f-price' },
      ],
    },

    // 2. GIÁ CHÉO (3 băng ngang / tờ A4)
    {
      id: 'gc_gach',
      cat: 'cross',
      title: 'GIÁ CHÉO | GẠCH GIÁ',
      desc: '3 băng ngang/tờ: giá KM cực lớn ở trên, giá gốc gạch đậm ở dưới.',
      sizes: [{ key: '3h', label: '3 băng / tờ', count: 3, cols: 1, cls: 'stkt-g-3h' }],
      defaultSize: '3h',
      defaultPricePt: 118,
      priceHint: 'Cỡ giá KM',
      frame: 'banner',
      fields: [
        { key: 'main', label: 'Giá KM', val: '9.990.000', cls: 'stkt-f-banner-main stkt-f-price' },
        { key: 'old', label: 'Giá gốc', val: '12.990.000', cls: 'stkt-f-banner-old' },
        { key: 'name', label: 'Tên SP', val: 'TÊN SẢN PHẨM (HOẶC ĐỂ TRỐNG)', cls: 'stkt-f-banner-name' },
      ],
    },
    {
      id: 'gc_giam',
      cat: 'cross',
      title: 'GIÁ CHÉO | GIẢM NGAY',
      desc: '3 băng ngang viền ticket: GIẢM NGAY + số tiền cực nổi bật.',
      sizes: [{ key: '3h', label: '3 băng / tờ', count: 3, cols: 1, cls: 'stkt-g-3h' }],
      defaultSize: '3h',
      defaultPricePt: 116,
      priceHint: 'Cỡ tiền giảm',
      frame: 'ticket',
      fields: [
        { key: 'badge', label: 'Tiêu đề', val: 'GIẢM NGAY', cls: 'stkt-f-banner-tag' },
        { key: 'main', label: 'Số tiền', val: '2.000.000đ', cls: 'stkt-f-banner-main stkt-f-price' },
        { key: 'name', label: 'Tên SP', val: 'TÊN SẢN PHẨM (HOẶC ĐỂ TRỐNG)', cls: 'stkt-f-banner-name' },
      ],
    },

    // 3. TRẢ CHẬM (tĩnh, in ngay)
    {
      id: 'tc_0',
      cat: 'installment',
      title: 'TRẢ CHẬM 0% LÃI SUẤT',
      desc: 'Tem tĩnh in ngay cho ICT & CE, không cần gõ thông tin.',
      sizes: [
        { key: '6', label: '6 tem / tờ', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '4', label: '4 tem / tờ', count: 4, cols: 2, cls: 'stkt-g-4' },
        { key: '16', label: '16 tem ICT', count: 16, cols: 4, cls: 'stkt-g-16' },
      ],
      defaultSize: '6',
      defaultPricePt: 86,
      priceHint: 'Cỡ 0%',
      frame: 'octagon-dark',
      fields: [
        { key: 'badge', label: 'Dòng 1', val: 'TRẢ CHẬM', cls: 'stkt-f-top-inv' },
        { key: 'main', label: 'Lãi suất', val: '0%', cls: 'stkt-f-hero-inv stkt-f-price' },
        { key: 'sub', label: 'Dòng 3', val: 'LÃI SUẤT • DUYỆT NHANH', cls: 'stkt-f-lbl-inv' },
      ],
    },

    // 4. BẢO HIỂM / BẢO HÀNH
    {
      id: 'bhrv',
      cat: 'insurance',
      title: 'BH RƠI VỠ (ICT)',
      desc: '16 tem nhỏ gọn dán thẳng sản phẩm ICT.',
      sizes: [
        { key: '16', label: '16 tem ICT', count: 16, cols: 4, cls: 'stkt-g-16' },
        { key: '6', label: '6 tem / tờ', count: 6, cols: 2, cls: 'stkt-g-6' },
      ],
      defaultSize: '16',
      defaultPricePt: 26,
      priceHint: 'Cỡ giá BH',
      frame: 'shield',
      fields: [
        { key: 'badge', label: 'Loại BH', val: 'BH RƠI VỠ', cls: 'stkt-f-sh-head' },
        { key: 'main', label: 'Giá', val: '350.000Đ', cls: 'stkt-f-sh-price stkt-f-price' },
        { key: 'sub', label: 'Thời hạn', val: 'TRONG 12 THÁNG', cls: 'stkt-f-sh-sub' },
      ],
    },
    {
      id: 'bhmr',
      cat: 'insurance',
      title: 'BH MỞ RỘNG (ICT / CE)',
      desc: 'Chọn 16 tem nhỏ ICT hoặc 4 tem lớn CE.',
      sizes: [
        { key: '16', label: '16 tem ICT', count: 16, cols: 4, cls: 'stkt-g-16' },
        { key: '4', label: '4 tem CE', count: 4, cols: 2, cls: 'stkt-g-4' },
      ],
      defaultSize: '16',
      defaultPricePt: 28,
      priceHint: 'Cỡ giá BH',
      frame: 'shield',
      fields: [
        { key: 'badge', label: 'Loại BH', val: 'BH MỞ RỘNG', cls: 'stkt-f-sh-head' },
        { key: 'main', label: 'Giá', val: '490.000đ', cls: 'stkt-f-sh-price stkt-f-price' },
        { key: 'sub', label: 'Ghi chú', val: 'CHÍNH HÃNG', cls: 'stkt-f-sh-sub' },
      ],
    },
    {
      id: 'tbh',
      cat: 'insurance',
      title: 'TẶNG BẢO HÀNH (CE)',
      desc: 'Khung khiên lớn 4 tem/tờ, tùy chọn 1 hoặc 2 năm.',
      sizes: [
        { key: '4', label: '4 tem CE', count: 4, cols: 2, cls: 'stkt-g-4' },
        { key: '6', label: '6 tem / tờ', count: 6, cols: 2, cls: 'stkt-g-6' },
      ],
      defaultSize: '4',
      defaultPricePt: 64,
      priceHint: 'Cỡ năm BH',
      frame: 'shield-solid',
      fields: [
        { key: 'badge', label: 'Tiêu đề', val: 'TẶNG BẢO HÀNH', cls: 'stkt-f-sh-head-inv' },
        { key: 'main', label: 'Số năm', val: '2 NĂM', cls: 'stkt-f-sh-price-inv stkt-f-price' },
        { key: 'sub', label: 'Dưới', val: 'BẢO HÀNH ĐẾN 3 NĂM', cls: 'stkt-f-sh-sub-inv' },
      ],
    },
    {
      id: 'bh11',
      cat: 'insurance',
      title: 'BH 1 ĐỔI 1',
      desc: '16 tem ICT hoặc 4 tem lớn CE in rõ chữ 1 ĐỔI 1.',
      sizes: [
        { key: '16', label: '16 tem ICT', count: 16, cols: 4, cls: 'stkt-g-16' },
        { key: '4', label: '4 tem CE', count: 4, cols: 2, cls: 'stkt-g-4' },
      ],
      defaultSize: '16',
      defaultPricePt: 26,
      priceHint: 'Cỡ giá',
      frame: 'shield',
      fields: [
        { key: 'badge', label: 'Loại', val: '1 ĐỔI 1', cls: 'stkt-f-sh-head' },
        { key: 'sub', label: 'Nhãn', val: 'CHỈ TỪ', cls: 'stkt-f-sh-sub' },
        { key: 'main', label: 'Giá', val: '190.000Đ', cls: 'stkt-f-sh-price stkt-f-price' },
      ],
    },

    // 5. KHÁC (Đặc quyền / Trợ giá / Thu cũ)
    {
      id: 'spdq',
      cat: 'other',
      title: 'SP ĐẶC QUYỀN',
      desc: 'Tem bát giác đen trắng nổi bật dán SP đặc quyền.',
      sizes: [
        { key: '6', label: '6 tem CE', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '16', label: '16 tem ICT', count: 16, cols: 4, cls: 'stkt-g-16' },
      ],
      defaultSize: '6',
      defaultPricePt: 40,
      priceHint: 'Cỡ chữ chính',
      frame: 'octagon-dark',
      fields: [
        { key: 'badge', label: 'Dòng 1', val: 'SẢN PHẨM', cls: 'stkt-f-top-inv' },
        { key: 'main', label: 'Dòng 2', val: 'ĐẶC QUYỀN', cls: 'stkt-f-hero-inv stkt-f-price' },
        { key: 'sub', label: 'Dòng 3', val: 'CHỈ CÓ TẠI ĐMX', cls: 'stkt-f-lbl-inv' },
      ],
    },
    {
      id: 'tcdm',
      cat: 'other',
      title: 'TRỢ GIÁ TCĐM',
      desc: '6 tem/tờ nhấn mạnh mức trợ giá thu cũ đổi mới.',
      sizes: [
        { key: '6', label: '6 tem / tờ', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '2', label: 'Vừa (2)', count: 2, cols: 1, cls: 'stkt-g-2' },
      ],
      defaultSize: '6',
      defaultPricePt: 58,
      priceHint: 'Cỡ trợ giá',
      frame: 'double',
      fields: [
        { key: 'badge', label: 'Nhãn', val: 'TRỢ GIÁ TCĐM ĐẾN', cls: 'stkt-f-badge-solid' },
        { key: 'main', label: 'Số tiền', val: '2 TRIỆU', cls: 'stkt-f-hero stkt-f-price' },
        { key: 'sub', label: 'Phụ', val: 'ĐỊNH GIÁ NHANH • 5 PHÚT', cls: 'stkt-f-lbl' },
      ],
    },
    {
      id: 'bclm',
      cat: 'other',
      title: 'BỎ CŨ LẤY MỚI',
      desc: '6 tem/tờ viền ticket đậm cho chương trình đổi cũ lấy mới.',
      sizes: [
        { key: '6', label: '6 tem / tờ', count: 6, cols: 2, cls: 'stkt-g-6' },
        { key: '2', label: 'Vừa (2)', count: 2, cols: 1, cls: 'stkt-g-2' },
      ],
      defaultSize: '6',
      defaultPricePt: 56,
      priceHint: 'Cỡ ưu đãi',
      frame: 'ticket',
      fields: [
        { key: 'badge', label: 'Nhãn', val: 'BỎ CŨ LẤY MỚI', cls: 'stkt-f-badge-solid' },
        { key: 'sub', label: 'Phụ', val: 'GIẢM NGAY', cls: 'stkt-f-lbl' },
        { key: 'main', label: 'Số tiền', val: '1.5 TRIỆU', cls: 'stkt-f-hero stkt-f-price' },
      ],
    },
  ];

  const stktState = {
    cat: 'all',
    templateId: 'gg_o1m',
    sizeKey: '6',
    paper: 'A4', // 'A4' | 'A5'
    pricePt: 58,
    slots: [], // array of { fieldKey: string }
    zoomAuto: true,
    inited: false,
  };

  function getTpl(id) {
    return TEMPLATES.find((t) => t.id === id) || TEMPLATES[0];
  }

  function getSizeObj(tpl, key) {
    return tpl.sizes.find((s) => s.key === key) || tpl.sizes[0];
  }

  function resetSlotsForCurrent(keepExisting = false) {
    const tpl = getTpl(stktState.templateId);
    const sz = getSizeObj(tpl, stktState.sizeKey);
    const base = {};
    for (const f of tpl.fields) base[f.key] = f.val;
    const next = [];
    for (let i = 0; i < sz.count; i++) {
      const prev = keepExisting && stktState.slots[i] ? stktState.slots[i] : null;
      next.push(prev ? { ...base, ...prev } : { ...base });
    }
    stktState.slots = next;
  }

  function scaleFactorForSize(sz) {
    if (sz.key === '1') return 1.72;
    if (sz.key === '2') return 1.32;
    if (sz.key === '4') return 0.92;
    if (sz.key === '16') return 0.44;
    return 1;
  }

  function renderGallery() {
    const catWrap = byId('stkt-cat-tabs');
    const grid = byId('stkt-tpl-grid');
    if (!catWrap || !grid) return;

    catWrap.innerHTML = CATS.map(
      (c) =>
        `<button type="button" class="stkt-cat-btn ${stktState.cat === c.id ? 'active' : ''}" data-cat="${c.id}">${c.label}</button>`
    ).join('');

    const list = stktState.cat === 'all' ? TEMPLATES : TEMPLATES.filter((t) => t.cat === stktState.cat);
    grid.innerHTML = list
      .map((tpl) => {
        const active = tpl.id === stktState.templateId;
        const mainSample = tpl.fields.find((f) => f.key === 'main')?.val || tpl.title;
        const topSample = tpl.fields.find((f) => f.key === 'badge' || f.key === 'name')?.val || '';
        const sizeBtns = tpl.sizes
          .map(
            (sz) =>
              `<button type="button" class="stkt-sz-pill ${active && stktState.sizeKey === sz.key ? 'active' : ''}" data-tpl="${tpl.id}" data-sz="${sz.key}">${sz.label}</button>`
          )
          .join('');
        return `
          <div class="stkt-tpl-card ${active ? 'active' : ''}">
            <div class="stkt-tpl-thumb stkt-thumb-${tpl.frame}" data-tpl="${tpl.id}" data-sz="${tpl.defaultSize}">
              ${topSample ? `<span class="stkt-th-top">${escapeHtmlSafe(topSample)}</span>` : ''}
              <span class="stkt-th-main">${escapeHtmlSafe(mainSample)}</span>
            </div>
            <div class="stkt-tpl-info">
              <div class="stkt-tpl-title">${escapeHtmlSafe(tpl.title)}</div>
              <div class="stkt-tpl-desc">${escapeHtmlSafe(tpl.desc)}</div>
              <div class="stkt-sz-row">${sizeBtns}</div>
            </div>
          </div>`;
      })
      .join('');
  }

  function escapeHtmlSafe(v) {
    return String(v ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function buildSlotMarkup(tpl, sz, slotData, slotIdx, pricePt) {
    const scale = scaleFactorForSize(sz);
    const effectivePricePx = Math.max(14, Math.round(pricePt * scale));
    const fieldsHtml = tpl.fields
      .map((f) => {
        const val = slotData[f.key] ?? f.val;
        const isPrice = f.cls.includes('stkt-f-price');
        const styleAttr = isPrice ? ` style="font-size:${effectivePricePx}px;"` : '';
        return `<input type="text" class="stkt-inline-inp ${f.cls}" data-slot="${slotIdx}" data-field="${f.key}" value="${escapeHtmlSafe(val)}" aria-label="${escapeHtmlSafe(f.label)} ô ${slotIdx + 1}"${styleAttr} />`;
      })
      .join('');

    return `
      <div class="stkt-cell stkt-frame-${tpl.frame} stkt-sz-${sz.key}" data-slot-wrap="${slotIdx}">
        <div class="stkt-cell-inner">${fieldsHtml}</div>
      </div>`;
  }

  function renderSheet() {
    const sheet = byId('stkt-paper-sheet');
    const meta = byId('stkt-active-meta');
    const priceInput = byId('stkt-price-pt');
    const priceLabel = byId('stkt-price-pt-label');
    const paperSel = byId('stkt-paper-size');
    if (!sheet) return;

    const tpl = getTpl(stktState.templateId);
    const sz = getSizeObj(tpl, stktState.sizeKey);

    if (meta) {
      meta.textContent = `${tpl.title} • ${sz.label} • Khổ ${stktState.paper}`;
    }
    if (priceInput) priceInput.value = String(stktState.pricePt);
    if (priceLabel) priceLabel.textContent = tpl.priceHint || 'Cỡ chữ chính';
    if (paperSel) paperSel.value = stktState.paper;

    sheet.className = `stkt-paper ${sz.cls} stkt-paper-${stktState.paper.toLowerCase()}`;
    sheet.innerHTML = stktState.slots
      .map((slotData, idx) => buildSlotMarkup(tpl, sz, slotData, idx, stktState.pricePt))
      .join('');

    fitPaperToViewport();
  }

  function fitPaperToViewport() {
    const vp = byId('stkt-preview-wrap');
    const scaler = byId('stkt-paper-scaler');
    const sheet = byId('stkt-paper-sheet');
    if (!vp || !scaler || !sheet) return;

    const availW = Math.max(240, vp.clientWidth - 20);
    const baseW = 794; // A4 width @96dpi (210mm)
    const baseH = 1122; // A4 height @96dpi (297mm)
    const scale = Math.min(1, availW / baseW);
    sheet.style.transform = `scale(${scale})`;
    scaler.style.width = `${Math.round(baseW * scale)}px`;
    scaler.style.height = `${Math.round(baseH * scale)}px`;
  }

  function printCurrentSheet() {
    const tpl = getTpl(stktState.templateId);
    const sz = getSizeObj(tpl, stktState.sizeKey);
    const paper = stktState.paper === 'A5' ? 'A5' : 'A4';

    // Cập nhật @page động theo đúng A4/A5
    let pageStyle = document.getElementById('stkt-dynamic-page-style');
    if (!pageStyle) {
      pageStyle = document.createElement('style');
      pageStyle.id = 'stkt-dynamic-page-style';
      document.head.appendChild(pageStyle);
    }
    pageStyle.textContent = `@media print { @page { size: ${paper} portrait; margin: 0; } }`;

    let stage = document.getElementById('stkt-print-stage');
    if (!stage) {
      stage = document.createElement('div');
      stage.id = 'stkt-print-stage';
      document.body.appendChild(stage);
    }

    const scale = scaleFactorForSize(sz);
    const effectivePricePx = Math.max(14, Math.round(stktState.pricePt * scale));
    const cardsHtml = stktState.slots
      .map((slotData) => {
        const fieldsHtml = tpl.fields
          .map((f) => {
            const val = slotData[f.key] ?? f.val;
            const isPrice = f.cls.includes('stkt-f-price');
            const styleAttr = isPrice ? ` style="font-size:${effectivePricePx}px;"` : '';
            return `<div class="stkt-inline-inp stkt-print-txt ${f.cls}"${styleAttr}>${escapeHtmlSafe(val)}</div>`;
          })
          .join('');
        return `<div class="stkt-cell stkt-frame-${tpl.frame} stkt-sz-${sz.key}"><div class="stkt-cell-inner">${fieldsHtml}</div></div>`;
      })
      .join('');

    stage.innerHTML = `<div class="stkt-paper ${sz.cls} stkt-paper-print">${cardsHtml}</div>`;
    document.body.classList.add('stkt-printing');

    const cleanup = () => {
      document.body.classList.remove('stkt-printing');
      window.removeEventListener('afterprint', cleanup);
    };
    window.addEventListener('afterprint', cleanup);
    setTimeout(() => {
      window.print();
      setTimeout(cleanup, 1200);
    }, 60);
  }

  function applyFirstSlotToAll() {
    if (!stktState.slots.length) return;
    const first = { ...stktState.slots[0] };
    stktState.slots = stktState.slots.map(() => ({ ...first }));
    renderSheet();
    if (window.DMX275Core?.showToast) {
      window.DMX275Core.showToast(`Đã áp dụng nội dung ô 1 cho cả ${stktState.slots.length} tem trên tờ!`, 'success');
    }
  }

  function selectTemplate(tplId, sizeKey) {
    const tpl = getTpl(tplId);
    const nextSz = getSizeObj(tpl, sizeKey || tpl.defaultSize);
    const changedTpl = stktState.templateId !== tpl.id;
    stktState.templateId = tpl.id;
    stktState.sizeKey = nextSz.key;
    if (changedTpl) {
      stktState.pricePt = tpl.defaultPricePt || 58;
      resetSlotsForCurrent(false);
    } else {
      resetSlotsForCurrent(true);
    }
    renderGallery();
    renderSheet();
    const sheetEl = byId('stkt-editor-card');
    if (sheetEl && window.innerWidth < 900) {
      sheetEl.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
  }

  function bindEvents() {
    byId('stkt-cat-tabs')?.addEventListener('click', (e) => {
      const btn = e.target.closest('.stkt-cat-btn[data-cat]');
      if (!btn) return;
      stktState.cat = btn.dataset.cat;
      renderGallery();
    });

    byId('stkt-tpl-grid')?.addEventListener('click', (e) => {
      const pill = e.target.closest('[data-tpl][data-sz]');
      if (!pill) return;
      selectTemplate(pill.dataset.tpl, pill.dataset.sz);
    });

    byId('stkt-paper-sheet')?.addEventListener('input', (e) => {
      const inp = e.target.closest('.stkt-inline-inp');
      if (!inp) return;
      const idx = Number(inp.dataset.slot);
      const field = inp.dataset.field;
      if (Number.isInteger(idx) && stktState.slots[idx] && field) {
        stktState.slots[idx][field] = inp.value;
      }
    });

    byId('stkt-price-pt')?.addEventListener('input', (e) => {
      const v = Math.max(14, Math.min(220, Number(e.target.value) || 58));
      stktState.pricePt = v;
      renderSheet();
    });

    byId('stkt-paper-size')?.addEventListener('change', (e) => {
      stktState.paper = e.target.value === 'A5' ? 'A5' : 'A4';
      renderSheet();
    });

    byId('btn-stkt-fill-all')?.addEventListener('click', applyFirstSlotToAll);
    byId('btn-stkt-reset')?.addEventListener('click', () => {
      const tpl = getTpl(stktState.templateId);
      stktState.pricePt = tpl.defaultPricePt || 58;
      resetSlotsForCurrent(false);
      renderSheet();
    });
    byId('btn-stkt-print')?.addEventListener('click', printCurrentSheet);

    window.addEventListener('resize', () => {
      const panel = byId('stk-panel-quickbw');
      if (panel && !panel.classList.contains('hidden')) {
        fitPaperToViewport();
      }
    });
  }

  function init() {
    if (stktState.inited) {
      fitPaperToViewport();
      return;
    }
    if (!byId('stk-panel-quickbw')) return;
    stktState.inited = true;
    resetSlotsForCurrent(false);
    renderGallery();
    renderSheet();
    bindEvents();
  }

  window.DMXStickerTemplates = { init, fitPaperToViewport };

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
