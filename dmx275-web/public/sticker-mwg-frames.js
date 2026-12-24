/*
  DMX275 — Bộ khung Sticker GIÁ SẢN PHẨM chuẩn 100% ảnh gốc mientay2.pro / MWG / ĐMX
  Chỉ chứa các mẫu LIÊN QUAN ĐẾN GIÁ SẢN PHẨM cho tab Event & Tự chọn.
  (Các mẫu Trả chậm, Bảo hiểm/BH, Đặc quyền, Trợ giá, Bỏ cũ lấy mới nằm ở tab "Tem Dịch vụ & Khác".)
*/
(function () {
  const ASSET_BASE = '/assets/mwg-stickers/';

  const MWG_STYLE_GROUPS = [
    {
      label: 'Cơ bản (màu ĐMX)',
      items: [
        { id: 'square', name: 'Vuông' },
        { id: 'octagon', name: 'Bát giác' },
        { id: 'circle', name: 'Tròn' },
      ],
    },
    {
      label: 'Bát giác ĐMX / TGDĐ (ảnh gốc)',
      suggestedSize: 'large',
      items: [
        { id: 'oct_ptg', name: 'Giảm -00%' },
        { id: 'oct_gach', name: 'Gạch giá' },
        { id: 'oct_pmh', name: 'Tặng PMH' },
      ],
    },
    {
      label: 'Giá chéo ngang (đủ 5 mẫu gốc)',
      suggestedSize: 'banner3',
      items: [
        { id: 'gc_gach_1', name: 'Gạch 1' },
        { id: 'gc_gach_2', name: 'Gạch 2' },
        { id: 'gc_gach_3', name: 'Ticket 3' },
        { id: 'gc_giam_1', name: 'Giảm ngay' },
        { id: 'gc_giam_2', name: 'Ticket giảm' },
      ],
    },
  ];

  const BASIC_SHAPES = new Set(['square', 'octagon', 'circle']);
  const MWG_META = {};
  for (const g of MWG_STYLE_GROUPS) {
    for (const it of g.items) {
      MWG_META[it.id] = {
        ...it,
        groupLabel: g.label,
        suggestedSize: it.suggestedSize || g.suggestedSize || null,
      };
    }
  }

  function isMwgTemplate(shape) {
    return !BASIC_SHAPES.has(shape) && Boolean(MWG_META[shape]);
  }

  function getSuggestedSize(shape) {
    return MWG_META[shape]?.suggestedSize || null;
  }

  function esc(v) {
    return String(v ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function fmtVndDot(n) {
    const num = Math.round(Math.abs(Number(n) || 0));
    if (!num) return '0';
    return num.toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  }

  function buildThumbHtml(id) {
    switch (id) {
      case 'square':
        return `<svg viewBox="0 0 40 30"><rect x="6" y="3" width="28" height="24" fill="#fff" stroke="#000" stroke-width="2.5"/><text x="20" y="18" text-anchor="middle" font-size="7" font-weight="900">990K</text></svg>`;
      case 'octagon':
        return `<svg viewBox="0 0 40 30"><polygon points="20,2 31,6 35,15 31,24 20,28 9,24 5,15 9,6" fill="#fff" stroke="#000" stroke-width="2.2"/><text x="20" y="18" text-anchor="middle" font-size="6.5" font-weight="900">990K</text></svg>`;
      case 'circle':
        return `<svg viewBox="0 0 40 30"><circle cx="20" cy="15" r="12.5" fill="#fff" stroke="#000" stroke-width="2.2"/><text x="20" y="18" text-anchor="middle" font-size="6.5" font-weight="900">990K</text></svg>`;
      case 'oct_ptg':
        return `<img src="${ASSET_BASE}ptg-stick.png" alt="Giảm %" class="stk-tpl-thumb-img" />`;
      case 'oct_gach':
        return `<img src="${ASSET_BASE}gg-stick.png" alt="Gạch giá" class="stk-tpl-thumb-img" />`;
      case 'oct_pmh':
        return `<img src="${ASSET_BASE}pmh-stick.png" alt="Tặng PMH" class="stk-tpl-thumb-img" />`;
      case 'gc_gach_1':
        return `<img src="${ASSET_BASE}gc-gach-1.png" alt="Gạch 1" class="stk-tpl-thumb-img" />`;
      case 'gc_gach_2':
        return `<img src="${ASSET_BASE}gc-gach-2.png" alt="Gạch 2" class="stk-tpl-thumb-img" />`;
      case 'gc_gach_3':
        return `<img src="${ASSET_BASE}gc-gach-3.png" alt="Ticket 3" class="stk-tpl-thumb-img" />`;
      case 'gc_giam_1':
        return `<svg viewBox="0 0 40 30"><rect x="3" y="5" width="34" height="20" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="13" text-anchor="middle" font-size="4.6" font-weight="900">GIẢM NGAY</text><text x="20" y="21" text-anchor="middle" font-size="6.8" font-weight="900">2.000K</text></svg>`;
      case 'gc_giam_2':
        return `<img src="${ASSET_BASE}gc-giam-2.png" alt="Ticket giảm" class="stk-tpl-thumb-img" />`;
      default:
        return '';
    }
  }

  function buildPickerHtml(activeShape) {
    return MWG_STYLE_GROUPS.map(
      (g) => `
      <div class="stk-tpl-grp">
        <div class="stk-tpl-grp-lbl">${esc(g.label)}</div>
        <div class="stk-tpl-btns">
          ${g.items
            .map(
              (it) => `<button type="button" class="stk-tpl-btn ${activeShape === it.id ? 'active' : ''}" data-shape-pick="${it.id}" title="${esc(it.name)}">
                <span class="stk-tpl-mini">${buildThumbHtml(it.id)}</span>
                <span class="stk-tpl-nm">${esc(it.name)}</span>
              </button>`
            )
            .join('')}
        </div>
      </div>`
    ).join('');
  }

  // Định nghĩa từng thành phần chữ trên từng mẫu giá SP (cho phép bật/tắt hiển thị & sửa tên trực tiếp trước khi in)
  const MWG_FIELDS = {
    oct_ptg: [
      { key: 'name', label: 'Tên sản phẩm', placeholder: 'Tự lấy tên SP' },
      { key: 'main', label: '% giảm chính', placeholder: 'Tự tính (VD: -25)' },
      { key: 'dateLbl', label: 'Nhãn thời gian', placeholder: 'THỜI GIAN ÁP DỤNG:' },
      { key: 'date', label: 'Thời gian áp dụng', placeholder: '00.00 - 00.00' },
    ],
    oct_gach: [
      { key: 'name', label: 'Tên sản phẩm', placeholder: 'Tự lấy tên SP' },
      { key: 'orig', label: 'Giá gốc (gạch ngang)', placeholder: 'Tự lấy giá gốc SP' },
      { key: 'main', label: 'Giá giảm chính', placeholder: 'Tự lấy giá giảm SP' },
      { key: 'dateLbl', label: 'Nhãn thời gian', placeholder: 'THỜI GIAN ÁP DỤNG:' },
      { key: 'date', label: 'Thời gian áp dụng', placeholder: '00.00 - 00.00' },
    ],
    oct_pmh: [
      { key: 'name', label: 'Tên sản phẩm', placeholder: 'Tự lấy tên SP' },
      { key: 'subLbl', label: 'Nhãn PMH', placeholder: 'TẶNG PHIẾU MUA HÀNG' },
      { key: 'main', label: 'Mệnh giá PMH', placeholder: 'Tự tính / nhập VD: 500.000đ' },
      { key: 'dateLbl', label: 'Nhãn thời gian', placeholder: 'THỜI GIAN ÁP DỤNG:' },
      { key: 'date', label: 'Thời gian áp dụng', placeholder: '00.00 - 00.00' },
    ],
    gc_gach_1: [
      { key: 'main', label: 'Giá khuyến mãi (trên)', placeholder: 'Tự lấy giá giảm SP' },
      { key: 'orig', label: 'Giá gốc (dưới, gạch)', placeholder: 'Tự lấy giá gốc SP' },
      { key: 'name', label: 'Tên sản phẩm', placeholder: 'Tự lấy tên SP' },
    ],
    gc_gach_2: [
      { key: 'orig', label: 'Giá gốc (trên, gạch)', placeholder: 'Tự lấy giá gốc SP' },
      { key: 'main', label: 'Giá khuyến mãi (dưới)', placeholder: 'Tự lấy giá giảm SP' },
      { key: 'name', label: 'Tên sản phẩm', placeholder: 'Tự lấy tên SP' },
    ],
    gc_gach_3: [
      { key: 'orig', label: 'Giá gốc (trên, gạch)', placeholder: 'Tự lấy giá gốc SP' },
      { key: 'main', label: 'Giá khuyến mãi (dưới)', placeholder: 'Tự lấy giá giảm SP' },
      { key: 'name', label: 'Tên sản phẩm', placeholder: 'Tự lấy tên SP' },
    ],
    gc_giam_1: [
      { key: 'subLbl', label: 'Nhãn tiêu đề', placeholder: 'GIẢM NGAY' },
      { key: 'main', label: 'Số tiền giảm', placeholder: 'Tự tính mức giảm SP' },
      { key: 'name', label: 'Tên sản phẩm', placeholder: 'Tự lấy tên SP' },
    ],
    gc_giam_2: [
      { key: 'subLbl', label: 'Nhãn tiêu đề', placeholder: 'GIẢM NGAY' },
      { key: 'main', label: 'Số tiền giảm', placeholder: 'Tự tính mức giảm SP' },
      { key: 'name', label: 'Tên sản phẩm', placeholder: 'Tự lấy tên SP' },
    ],
  };

  function getFieldDefs(shape) {
    return MWG_FIELDS[shape] || [];
  }

  function buildFieldsControlHtml(cfg) {
    const shape = cfg?.shape || '';
    const defs = getFieldDefs(shape);
    if (!defs.length) return '';
    const vis = cfg.mwgFieldVis && typeof cfg.mwgFieldVis === 'object' ? cfg.mwgFieldVis : {};
    const txt = cfg.mwgFieldText && typeof cfg.mwgFieldText === 'object' ? cfg.mwgFieldText : {};
    return `
      <div class="stk-mwg-fields-head">Nội dung hiển thị &amp; sửa chữ trên mẫu</div>
      <div class="stk-mwg-fields-list">
        ${defs
          .map((d) => {
            const isChecked =
              d.key === 'orig'
                ? cfg.showOriginalPrice !== false && vis[d.key] !== false
                : d.key === 'name'
                ? cfg.showProductName !== false && vis[d.key] !== false
                : vis[d.key] !== false;
            const curVal =
              d.key === 'date' && txt[d.key] === undefined
                ? cfg.applyDate || ''
                : d.key === 'main' && shape === 'oct_pmh' && txt[d.key] === undefined
                ? cfg.subNote || ''
                : txt[d.key] || '';
            return `
              <div class="stk-mwg-field-row">
                <label class="stk-radio-opt stk-mwg-chk">
                  <input type="checkbox" class="stk-mwg-vis-chk" data-mwg-key="${d.key}" ${isChecked ? 'checked' : ''} />
                  <span>${esc(d.label)}</span>
                </label>
                <input
                  type="text"
                  class="stk-mwg-txt-inp"
                  data-mwg-key="${d.key}"
                  value="${esc(curVal)}"
                  placeholder="${esc(d.placeholder)}"
                  ${isChecked ? '' : 'disabled'}
                />
              </div>`;
          })
          .join('')}
      </div>`;
  }

  function buildMwgCardHtml(product, cfg) {
    const shape = cfg.shape;
    const size = cfg.size || 'large';
    const font = cfg.fontFamily || "'Oswald', 'Be Vietnam Pro', sans-serif";
    const orig = Number(product.giaGoc || 0);
    const promo = Number(product.price || 0);
    const diff = orig > promo ? orig - promo : 0;
    const pct = orig > 0 && diff > 0 ? Math.round((diff / orig) * 100) : 0;
    const vis = cfg.mwgFieldVis && typeof cfg.mwgFieldVis === 'object' ? cfg.mwgFieldVis : {};
    const txt = cfg.mwgFieldText && typeof cfg.mwgFieldText === 'object' ? cfg.mwgFieldText : {};

    const showKey = (k) => {
      if (k === 'orig') return cfg.showOriginalPrice !== false && vis.orig !== false;
      if (k === 'name') return cfg.showProductName !== false && vis.name !== false;
      return vis[k] !== false;
    };
    const customVal = (k) => String(txt[k] || '').trim();

    const tenSP = customVal('name') || String(product.tenSP || '').trim() || 'TÊN SẢN PHẨM';
    const dateLbl = customVal('dateLbl') || 'THỜI GIAN ÁP DỤNG:';
    const dateLine = customVal('date') || String(cfg.applyDate || '').trim() || '00.00 - 00.00';
    const subNote = String(cfg.subNote || '').trim();

    const promoStr = promo > 0 ? fmtVndDot(promo) : '0';
    const origStr = orig > 0 ? fmtVndDot(orig) : '0';
    const diffStr = diff > 0 ? fmtVndDot(diff) : (promo > 0 ? fmtVndDot(promo) : '0');
    const customOrig = customVal('orig');
    const customMain = customVal('main');
    const customSubLbl = customVal('subLbl');

    const hasOrig = Boolean(customOrig) || (orig > 0 && orig > promo);
    const origDisplay = customOrig || `${origStr}đ`;
    const origDisplayPlain = customOrig || origStr;
    const promoDisplay = customMain || `${promoStr}đ`;
    const promoDisplayPlain = customMain || promoStr;
    const isLongPrice = promoDisplay.length >= 10 || origDisplay.length >= 10;

    const cardStyle = `font-family: ${font};`;
    let inner = '';

    if (shape === 'oct_ptg') {
      let pctBig = pct > 0 ? `-${pct}` : '-%';
      let pctSym = '%';
      if (customMain) {
        if (customMain.endsWith('%')) {
          pctBig = customMain.slice(0, -1).trim();
        } else {
          pctBig = customMain;
        }
      }
      inner = `
        <img src="${ASSET_BASE}ptg-stick.png" alt="" class="mt2-bg-img" />
        ${showKey('name') ? `<div class="mt2-layer mt2-oct-name">${esc(tenSP)}</div>` : ''}
        ${showKey('main') ? `<div class="mt2-layer mt2-oct-pct"><span class="mt2-pct-big">${esc(pctBig)}</span><span class="mt2-pct-sym">${esc(pctSym)}</span></div>` : ''}
        ${showKey('dateLbl') ? `<div class="mt2-layer mt2-oct-datelbl">${esc(dateLbl)}</div>` : ''}
        ${showKey('date') ? `<div class="mt2-layer mt2-oct-date">${esc(dateLine)}</div>` : ''}`;
    } else if (shape === 'oct_gach') {
      inner = `
        <img src="${ASSET_BASE}gg-stick.png" alt="" class="mt2-bg-img" />
        ${showKey('name') ? `<div class="mt2-layer mt2-oct-name">${esc(tenSP)}</div>` : ''}
        ${showKey('orig') && hasOrig ? `<div class="mt2-layer mt2-oct-old ${isLongPrice ? 'is-long' : ''}">${esc(origDisplay)}</div>` : ''}
        ${showKey('main') ? `<div class="mt2-layer mt2-oct-promo ${isLongPrice ? 'is-long' : ''}">${esc(promoDisplay)}</div>` : ''}
        ${showKey('dateLbl') ? `<div class="mt2-layer mt2-oct-datelbl">${esc(dateLbl)}</div>` : ''}
        ${showKey('date') ? `<div class="mt2-layer mt2-oct-date">${esc(dateLine)}</div>` : ''}`;
    } else if (shape === 'oct_pmh') {
      const pmhVal = customMain || subNote || `${diffStr}đ`;
      inner = `
        <img src="${ASSET_BASE}pmh-stick.png" alt="" class="mt2-bg-img" />
        ${showKey('name') ? `<div class="mt2-layer mt2-oct-name">${esc(tenSP)}</div>` : ''}
        ${showKey('subLbl') ? `<div class="mt2-layer mt2-oct-pmh-lbl">${esc(customSubLbl || 'TẶNG PHIẾU MUA HÀNG')}</div>` : ''}
        ${showKey('main') ? `<div class="mt2-layer mt2-oct-pmh-val">${esc(pmhVal)}</div>` : ''}
        ${showKey('dateLbl') ? `<div class="mt2-layer mt2-oct-datelbl">${esc(dateLbl)}</div>` : ''}
        ${showKey('date') ? `<div class="mt2-layer mt2-oct-date">${esc(dateLine)}</div>` : ''}`;
    } else if (shape === 'gc_gach_1') {
      inner = `
        <img src="${ASSET_BASE}gc-gach-1.png" alt="" class="mt2-bg-img mt2-bg-fill" />
        ${showKey('main') ? `<div class="mt2-layer mt2-gc1-main">${esc(promoDisplayPlain)}</div>` : ''}
        ${showKey('orig') && hasOrig ? `<div class="mt2-layer mt2-gc1-old">${esc(origDisplayPlain)}</div>` : ''}
        ${showKey('name') ? `<div class="mt2-layer mt2-gc-name">${esc(tenSP)}</div>` : ''}`;
    } else if (shape === 'gc_gach_2') {
      inner = `
        <img src="${ASSET_BASE}gc-gach-2.png" alt="" class="mt2-bg-img mt2-bg-fill" />
        ${showKey('orig') && hasOrig ? `<div class="mt2-layer mt2-gc2-old">${esc(origDisplayPlain)}</div>` : ''}
        ${showKey('main') ? `<div class="mt2-layer mt2-gc2-main">${esc(promoDisplayPlain)}</div>` : ''}
        ${showKey('name') ? `<div class="mt2-layer mt2-gc-name">${esc(tenSP)}</div>` : ''}`;
    } else if (shape === 'gc_gach_3') {
      inner = `
        <img src="${ASSET_BASE}gc-gach-3.png" alt="" class="mt2-bg-img mt2-bg-fill" />
        ${showKey('orig') && hasOrig ? `<div class="mt2-layer mt2-gc3-old">${esc(origDisplayPlain)}</div>` : ''}
        ${showKey('main') ? `<div class="mt2-layer mt2-gc3-main">${esc(promoDisplayPlain)}</div>` : ''}
        ${showKey('name') ? `<div class="mt2-layer mt2-gc-name mt2-gc3-name">${esc(tenSP)}</div>` : ''}`;
    } else if (shape === 'gc_giam_1') {
      inner = `
        <div class="mt2-giam-rect"></div>
        ${showKey('subLbl') ? `<div class="mt2-layer mt2-giam-tag">${esc(customSubLbl || 'GIẢM NGAY')}</div>` : ''}
        ${showKey('main') ? `<div class="mt2-layer mt2-giam-main">${esc(customMain || diffStr)}</div>` : ''}
        ${showKey('name') ? `<div class="mt2-layer mt2-gc-name">${esc(tenSP)}</div>` : ''}`;
    } else if (shape === 'gc_giam_2') {
      inner = `
        <img src="${ASSET_BASE}gc-giam-2.png" alt="" class="mt2-bg-img mt2-bg-fill" />
        ${showKey('subLbl') ? `<div class="mt2-layer mt2-giam-tag mt2-giam-tag-tk">${esc(customSubLbl || 'GIẢM NGAY')}</div>` : ''}
        ${showKey('main') ? `<div class="mt2-layer mt2-giam-main mt2-giam-main-tk">${esc(customMain || diffStr)}</div>` : ''}
        ${showKey('name') ? `<div class="mt2-layer mt2-gc-name mt2-gc3-name">${esc(tenSP)}</div>` : ''}`;
    }

    return `<div class="stk-container stk-slot-${size}">
      <div class="stk-card stk-mt2-card stk-mt2-${shape} stk-mt2-sz-${size}" style="${cardStyle}">
        ${inner}
      </div>
    </div>`;
  }

  // CSS dùng chung 1:1 giữa Preview trong modal và cửa sổ In độc lập
  const MWG_PRINT_CSS = `
    .stk-slot-banner3 { width: 194mm; height: 88mm; }
    .stk-slot-quad4 { width: 92mm; height: 92mm; }
    .stk-page-banner3 { flex-direction: column; align-items: center; justify-content: flex-start; gap: 5mm; }
    .stk-page-quad4 { gap: 4mm; align-content: flex-start; }

    .stk-mt2-card {
      position: relative;
      border: none !important;
      padding: 0 !important;
      background: #fff !important;
      color: #000 !important;
      overflow: hidden;
      font-size: 100px; /* fallback */
    }
    .stk-mt2-card.stk-mt2-sz-landscape { font-size: 20px; width: 180mm; height: 180mm; margin-inline: auto; }
    .stk-mt2-card.stk-mt2-sz-xlarge { font-size: 14.5px; width: 130mm; height: 130mm; margin-inline: auto; }
    .stk-mt2-card.stk-mt2-sz-quad4 { font-size: 10.4px; }
    .stk-mt2-card.stk-mt2-sz-large { font-size: 9.6px; }
    .stk-mt2-card.stk-mt2-sz-small { font-size: 6.1px; }
    .stk-mt2-card.stk-mt2-sz-banner3 { font-size: 10px; width: 194mm; height: 88mm; }

    .mt2-bg-img {
      position: absolute;
      inset: 0;
      width: 100%;
      height: 100%;
      object-fit: contain;
      z-index: 0;
      pointer-events: none;
    }
    .mt2-bg-fill {
      object-fit: fill;
    }
    .mt2-giam-rect {
      position: absolute;
      inset: 0;
      border: 1.1mm solid #000;
      background: #fff;
      z-index: 0;
    }
    .mt2-layer {
      position: absolute;
      left: 0;
      right: 0;
      margin-inline: auto;
      text-align: center;
      z-index: 2;
      color: #000;
      line-height: 1;
      text-transform: uppercase;
      white-space: nowrap;
      overflow: hidden;
    }

    /* --- 3 mẫu Bát giác ĐMX / TGDĐ (tọa độ % khớp chính xác ảnh PNG gốc!) --- */
    .mt2-oct-name {
      top: 29.2%;
      width: 66%;
      font-size: 1.45em;
      font-weight: 800;
      line-height: 1.1;
      white-space: nowrap;
      text-overflow: ellipsis;
    }
    .mt2-oct-pct {
      top: 38.5%;
      width: 78%;
      display: flex;
      align-items: baseline;
      justify-content: center;
      font-weight: 900;
    }
    .mt2-pct-big { font-size: 9.8em; letter-spacing: -0.04em; }
    .mt2-pct-sym { font-size: 5.2em; font-weight: 900; margin-left: 0.04em; }

    .mt2-oct-old {
      top: 44.3%;
      transform: translateY(-52%);
      width: 64%;
      font-size: 3.1em;
      font-weight: 700;
      letter-spacing: -0.02em;
    }
    .mt2-oct-old.is-long { font-size: 2.65em; }
    .mt2-oct-promo {
      top: 52.5%;
      width: 76%;
      font-size: 4.35em;
      font-weight: 900;
      letter-spacing: -0.03em;
    }
    .mt2-oct-promo.is-long { font-size: 3.55em; }

    .mt2-oct-pmh-lbl {
      top: 38.5%;
      width: 74%;
      font-size: 1.75em;
      font-weight: 900;
      line-height: 1.25;
    }
    .mt2-oct-pmh-val {
      top: 47.5%;
      width: 76%;
      font-size: 4.4em;
      font-weight: 900;
      letter-spacing: -0.03em;
    }

    .mt2-oct-datelbl {
      top: 78.6%;
      width: 58%;
      font-size: 1.12em;
      font-weight: 800;
    }
    .mt2-oct-date {
      top: 83.2%;
      width: 56%;
      font-size: 1.42em;
      font-weight: 900;
    }

    /* --- 5 mẫu Giá chéo ngang (tọa độ % khớp chính xác ảnh PNG gốc!) --- */
    .stk-mt2-gc_gach_1 .mt2-gc1-main {
      top: 8%;
      width: 90%;
      font-size: 11.4em;
      font-weight: 900;
      letter-spacing: -0.03em;
    }
    .stk-mt2-gc_gach_1 .mt2-gc1-old {
      top: 67.8%;
      transform: translateY(-50%);
      width: 84%;
      font-size: 7.4em;
      font-weight: 600;
      letter-spacing: -0.02em;
    }
    .stk-mt2-gc_gach_2 .mt2-gc2-old {
      top: 31.8%;
      transform: translateY(-50%);
      width: 84%;
      font-size: 7.6em;
      font-weight: 600;
      letter-spacing: -0.02em;
    }
    .stk-mt2-gc_gach_2 .mt2-gc2-main {
      top: 45%;
      width: 90%;
      font-size: 11.4em;
      font-weight: 900;
      letter-spacing: -0.03em;
    }
    .stk-mt2-gc_gach_3 .mt2-gc3-old {
      top: 30.8%;
      transform: translateY(-50%);
      width: 72%;
      font-size: 7.2em;
      font-weight: 600;
      letter-spacing: -0.02em;
    }
    .stk-mt2-gc_gach_3 .mt2-gc3-main {
      top: 44.5%;
      width: 78%;
      font-size: 10.6em;
      font-weight: 900;
      letter-spacing: -0.03em;
    }
    .mt2-giam-tag {
      top: 10%;
      width: 88%;
      font-size: 4.5em;
      font-weight: 900;
      letter-spacing: 0.03em;
    }
    .mt2-giam-main {
      top: 32%;
      width: 90%;
      font-size: 11.8em;
      font-weight: 900;
      letter-spacing: -0.03em;
    }
    .mt2-giam-tag-tk { top: 12%; width: 76%; font-size: 4.2em; }
    .mt2-giam-main-tk { top: 34%; width: 76%; font-size: 10.4em; }
    .mt2-gc-name {
      bottom: 4.5%;
      width: 88%;
      font-size: 1.55em;
      font-weight: 700;
      text-overflow: ellipsis;
    }
    .mt2-gc3-name { width: 72%; bottom: 5.5%; }

    /* Nếu chọn các mẫu Giá chéo ở kích thước vuông (large / small / quad4), tự căn giữa tỉ lệ ngang đẹp */
    .stk-mt2-gc_gach_1:not(.stk-mt2-sz-banner3),
    .stk-mt2-gc_gach_2:not(.stk-mt2-sz-banner3),
    .stk-mt2-gc_gach_3:not(.stk-mt2-sz-banner3),
    .stk-mt2-gc_giam_1:not(.stk-mt2-sz-banner3),
    .stk-mt2-gc_giam_2:not(.stk-mt2-sz-banner3) {
      aspect-ratio: 2.2 / 1;
      height: auto !important;
      margin-block: auto;
      font-size: 4.5px;
    }
    .stk-mt2-gc_gach_1.stk-mt2-sz-xlarge,
    .stk-mt2-gc_gach_2.stk-mt2-sz-xlarge,
    .stk-mt2-gc_gach_3.stk-mt2-sz-xlarge,
    .stk-mt2-gc_giam_1.stk-mt2-sz-xlarge,
    .stk-mt2-gc_giam_2.stk-mt2-sz-xlarge { font-size: 9.2px; width: 178mm !important; }
    .stk-mt2-gc_gach_1.stk-mt2-sz-landscape,
    .stk-mt2-gc_gach_2.stk-mt2-sz-landscape,
    .stk-mt2-gc_gach_3.stk-mt2-sz-landscape,
    .stk-mt2-gc_giam_1.stk-mt2-sz-landscape,
    .stk-mt2-gc_giam_2.stk-mt2-sz-landscape { font-size: 13.6px; width: 264mm !important; }
  `;

  window.DMXMwgFrames = {
    MWG_STYLE_GROUPS,
    MWG_META,
    isMwgTemplate,
    getSuggestedSize,
    getFieldDefs,
    buildFieldsControlHtml,
    buildPickerHtml,
    buildMwgCardHtml,
    MWG_PRINT_CSS,
  };
})();
