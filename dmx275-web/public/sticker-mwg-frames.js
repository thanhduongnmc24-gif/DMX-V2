/*
  DMX275 — Bộ khung Sticker vector SVG chuẩn MWG/ĐMX (tích hợp thẳng vào modal In Sticker cho Event / Tự chọn / Mẫu 81)
  100% vector SVG nội tuyến sắc nét khi in laser/decal A4 (không phụ thuộc ảnh ngoài, tự động điền từ dữ liệu SP thật).
*/
(function () {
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
      label: 'Bát giác ĐMX (đen trắng)',
      suggestedSize: 'large',
      items: [
        { id: 'oct_ptg', name: 'Giảm -00%' },
        { id: 'oct_gach', name: 'Gạch giá' },
        { id: 'oct_pmh', name: 'Tặng PMH' },
      ],
    },
    {
      label: 'Giá chéo ngang',
      suggestedSize: 'banner3',
      items: [
        { id: 'gc_gach_1', name: 'Gạch 1' },
        { id: 'gc_gach_2', name: 'Gạch 2' },
        { id: 'gc_gach_3', name: 'Ticket 3' },
        { id: 'gc_giam_1', name: 'Giảm ngay' },
        { id: 'gc_giam_2', name: 'Ticket giảm' },
      ],
    },
    {
      label: 'Trả chậm 0%',
      items: [
        { id: 'tc_0_ict', name: '0% ICT', suggestedSize: 'ict16' },
        { id: 'tc_0_ce', name: '0% CE', suggestedSize: 'quad4' },
      ],
    },
    {
      label: 'Bảo hiểm / Bảo hành',
      items: [
        { id: 'bh_roivo', name: 'BH Rơi vỡ', suggestedSize: 'ict16' },
        { id: 'bh_morong', name: 'BH Mở rộng', suggestedSize: 'quad4' },
        { id: 'tang_bh', name: 'Tặng BH', suggestedSize: 'quad4' },
        { id: 'bh_1doi1', name: '1 đổi 1', suggestedSize: 'ict16' },
      ],
    },
    {
      label: 'Đặc quyền / Thu cũ',
      items: [
        { id: 'sp_dq_ict', name: 'ĐQ ICT', suggestedSize: 'ict16' },
        { id: 'sp_dq_ce', name: 'ĐQ CE', suggestedSize: 'large' },
        { id: 'tro_gia', name: 'Trợ giá', suggestedSize: 'large' },
        { id: 'bclm', name: 'Bỏ cũ mới', suggestedSize: 'large' },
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

  // Vector SVG logo người chạy ĐMX (đơn sắc in laser cực nét)
  const RUNNER_BADGE_SVG = `<svg viewBox="0 0 36 36" class="mwg-crest-svg" aria-hidden="true">
    <circle cx="18" cy="18" r="16" fill="#fff"/>
    <circle cx="19" cy="10" r="3" fill="#000"/>
    <rect x="14.5" y="14" width="4" height="4" fill="#000"/>
    <rect x="19" y="14" width="4" height="4" fill="#000"/>
    <rect x="11" y="18.5" width="3.5" height="3.5" fill="#000"/>
    <rect x="15.5" y="18.5" width="4" height="4" fill="#000"/>
    <rect x="23" y="12.5" width="3.5" height="3.5" fill="#000"/>
    <rect x="12.5" y="23" width="3.5" height="3.5" fill="#000"/>
    <rect x="19.5" y="23" width="3.5" height="3.5" fill="#000"/>
    <rect x="9.5" y="26.5" width="3.5" height="3.5" fill="#000"/>
  </svg>`;

  const GIFT_BADGE_SVG = `<svg viewBox="0 0 32 32" class="mwg-crest-svg" aria-hidden="true">
    <rect x="7" y="13" width="18" height="14" rx="2" fill="#fff"/>
    <rect x="5" y="10" width="22" height="4.5" rx="1" fill="#fff"/>
    <rect x="14.8" y="10" width="2.4" height="17" fill="#000"/>
    <path d="M16 10 C12 4, 8 7, 13 10 M16 10 C20 4, 24 7, 19 10" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/>
  </svg>`;

  // Khung bát giác kép đỉnh nhọn chuẩn ĐMX/TGDĐ
  function octagonDoubleSvg(isGift = false) {
    return `<svg class="mwg-bg-svg" viewBox="0 0 300 300" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
      <polygon points="150,8 264,54 294,150 264,246 150,292 36,246 6,150 36,54" fill="#fff" stroke="#000" stroke-width="5"/>
      <polygon points="150,18 256,61 284,150 256,239 150,282 44,239 16,150 44,61" fill="none" stroke="#000" stroke-width="2.6"/>
      <polygon points="150,24 198,44 185,68 150,74 115,68 102,44" fill="#000"/>
      <g transform="translate(133, 30) scale(0.95)">${isGift ? GIFT_BADGE_SVG : RUNNER_BADGE_SVG}</g>
    </svg>`;
  }

  // Dải logo kép đen trắng chuẩn ở đáy bát giác
  const DUAL_LOGO_BAR = `<div class="mwg-dual-bar">
    <span class="mwg-dual-tgdd">thegioididong</span>
    <span class="mwg-dual-dmx">Điện máy XANH</span>
  </div>`;

  // Khung ticket khuyết tròn 2 bên chuẩn như hình 3 mẫu 3 & mẫu 5
  const TICKET_SVG = `<svg class="mwg-bg-svg" viewBox="0 0 420 190" preserveAspectRatio="none" aria-hidden="true">
    <path d="M18,8 H382 A20,20 0 0,0 402,28 V70 A22,22 0 0,0 402,120 V162 A20,20 0 0,0 382,182 H18 A20,20 0 0,0 0,162 V120 A22,22 0 0,0 0,70 V28 A20,20 0 0,0 18,8 Z"
      transform="translate(9,0) scale(0.957,1)" fill="#fff" stroke="#000" stroke-width="5"/>
  </svg>`;

  // Khung khiên kép chuẩn như hình 5 (Bảo hiểm / Bảo hành)
  const SHIELD_DOUBLE_SVG = `<svg class="mwg-bg-svg" viewBox="0 0 260 320" preserveAspectRatio="none" aria-hidden="true">
    <path d="M12,18 Q130,2 248,18 L248,236 Q190,278 130,310 Q70,278 12,236 Z" fill="#fff" stroke="#000" stroke-width="5.5"/>
    <path d="M22,28 Q130,13 238,28 L238,230 Q186,268 130,298 Q74,268 22,230 Z" fill="none" stroke="#000" stroke-width="2.4"/>
  </svg>`;

  // Khung cờ ICT (Trả chậm 0% ICT / Đặc quyền ICT)
  const PENNANT_SVG = `<svg class="mwg-bg-svg" viewBox="0 0 220 300" preserveAspectRatio="none" aria-hidden="true">
    <polygon points="10,10 210,10 210,248 110,290 10,248" fill="#fff" stroke="#000" stroke-width="5"/>
    <polygon points="20,20 200,20 200,240 110,278 20,240" fill="none" stroke="#000" stroke-width="2.5"/>
  </svg>`;

  // Khung răng cưa Bỏ cũ lấy mới
  const SCALLOP_SVG = `<svg class="mwg-bg-svg" viewBox="0 0 280 280" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
    <path d="M140,12 Q162,12 174,28 Q198,22 214,42 Q242,46 244,76 Q268,94 256,124 Q268,156 248,182 Q246,216 216,228 Q196,252 168,248 Q140,268 112,248 Q84,252 64,228 Q34,216 32,182 Q12,156 24,124 Q12,94 36,76 Q38,46 66,42 Q82,22 106,28 Q118,12 140,12 Z"
      fill="#fff" stroke="#000" stroke-width="5.5"/>
    <path d="M140,23 Q159,23 169,37 Q191,32 205,50 Q230,54 232,80 Q253,96 243,124 Q253,152 236,176 Q234,206 208,217 Q190,238 164,235 Q140,252 116,235 Q90,238 72,217 Q46,206 44,176 Q27,152 37,124 Q27,96 48,80 Q50,54 75,50 Q89,32 111,37 Q121,23 140,23 Z"
      fill="none" stroke="#000" stroke-width="2.2"/>
  </svg>`;

  function buildThumbSvg(id) {
    switch (id) {
      case 'square':
        return `<svg viewBox="0 0 40 30"><rect x="6" y="3" width="28" height="24" fill="#fff" stroke="#000" stroke-width="2.5"/><text x="20" y="18" text-anchor="middle" font-size="7" font-weight="900">990K</text></svg>`;
      case 'octagon':
        return `<svg viewBox="0 0 40 30"><polygon points="20,2 31,6 35,15 31,24 20,28 9,24 5,15 9,6" fill="#fff" stroke="#000" stroke-width="2.2"/><text x="20" y="18" text-anchor="middle" font-size="6.5" font-weight="900">990K</text></svg>`;
      case 'circle':
        return `<svg viewBox="0 0 40 30"><circle cx="20" cy="15" r="12.5" fill="#fff" stroke="#000" stroke-width="2.2"/><text x="20" y="18" text-anchor="middle" font-size="6.5" font-weight="900">990K</text></svg>`;
      case 'oct_ptg':
        return `<svg viewBox="0 0 40 30"><polygon points="20,1 32,6 36,15 32,24 20,29 8,24 4,15 8,6" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="18" text-anchor="middle" font-size="8" font-weight="900">-20%</text></svg>`;
      case 'oct_gach':
        return `<svg viewBox="0 0 40 30"><polygon points="20,1 32,6 36,15 32,24 20,29 8,24 4,15 8,6" fill="#fff" stroke="#000" stroke-width="2"/><line x1="10" y1="12" x2="30" y2="12" stroke="#000" stroke-width="1.3"/><text x="20" y="20" text-anchor="middle" font-size="6" font-weight="900">9.99tr</text></svg>`;
      case 'oct_pmh':
        return `<svg viewBox="0 0 40 30"><polygon points="20,1 32,6 36,15 32,24 20,29 8,24 4,15 8,6" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="13" text-anchor="middle" font-size="4.8" font-weight="800">PMH</text><text x="20" y="21" text-anchor="middle" font-size="6.5" font-weight="900">500K</text></svg>`;
      case 'gc_gach_1':
        return `<svg viewBox="0 0 40 30"><rect x="3" y="4" width="34" height="22" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="14" text-anchor="middle" font-size="7" font-weight="900">9.990</text><line x1="8" y1="20" x2="32" y2="20" stroke="#000" stroke-width="1.2"/><text x="20" y="22" text-anchor="middle" font-size="5.5">12.990</text></svg>`;
      case 'gc_gach_2':
        return `<svg viewBox="0 0 40 30"><rect x="3" y="4" width="34" height="22" fill="#fff" stroke="#000" stroke-width="2"/><line x1="8" y1="11" x2="32" y2="11" stroke="#000" stroke-width="1.2"/><text x="20" y="13" text-anchor="middle" font-size="5.5">12.990</text><text x="20" y="22" text-anchor="middle" font-size="7.5" font-weight="900">9.990</text></svg>`;
      case 'gc_gach_3':
        return `<svg viewBox="0 0 40 30"><path d="M5,5 H35 A3,3 0 0,0 38,8 V12 A3,3 0 0,0 38,18 V22 A3,3 0 0,0 35,25 H5 A3,3 0 0,0 2,22 V18 A3,3 0 0,0 2,12 V8 A3,3 0 0,0 5,5 Z" fill="#fff" stroke="#000" stroke-width="1.8"/><text x="20" y="13" text-anchor="middle" font-size="5">12.990</text><text x="20" y="22" text-anchor="middle" font-size="7" font-weight="900">9.990</text></svg>`;
      case 'gc_giam_1':
        return `<svg viewBox="0 0 40 30"><rect x="3" y="4" width="34" height="22" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="12" text-anchor="middle" font-size="4.6" font-weight="900">GIẢM NGAY</text><text x="20" y="21" text-anchor="middle" font-size="7.2" font-weight="900">2.000K</text></svg>`;
      case 'gc_giam_2':
        return `<svg viewBox="0 0 40 30"><path d="M5,5 H35 A3,3 0 0,0 38,8 V12 A3,3 0 0,0 38,18 V22 A3,3 0 0,0 35,25 H5 A3,3 0 0,0 2,22 V18 A3,3 0 0,0 2,12 V8 A3,3 0 0,0 5,5 Z" fill="#fff" stroke="#000" stroke-width="1.8"/><text x="20" y="12" text-anchor="middle" font-size="4.4" font-weight="900">GIẢM NGAY</text><text x="20" y="21" text-anchor="middle" font-size="6.8" font-weight="900">2.000K</text></svg>`;
      case 'tc_0_ict':
        return `<svg viewBox="0 0 40 30"><polygon points="10,2 30,2 30,22 20,28 10,22" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="20" text-anchor="middle" font-size="13" font-weight="900">0%</text></svg>`;
      case 'tc_0_ce':
        return `<svg viewBox="0 0 40 30"><polygon points="20,1 32,6 36,15 32,24 20,29 8,24 4,15 8,6" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="20" text-anchor="middle" font-size="12" font-weight="900">0%</text></svg>`;
      case 'bh_roivo':
      case 'bh_morong':
      case 'tang_bh':
      case 'bh_1doi1':
        return `<svg viewBox="0 0 40 30"><path d="M9,4 Q20,1 31,4 L31,21 Q25,26 20,29 Q15,26 9,21 Z" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="17" text-anchor="middle" font-size="6" font-weight="900">${id === 'tang_bh' ? '+BH' : id === 'bh_1doi1' ? '1-1' : id === 'bh_roivo' ? 'RV' : '+1N'}</text></svg>`;
      case 'sp_dq_ict':
        return `<svg viewBox="0 0 40 30"><polygon points="10,2 30,2 30,22 20,28 10,22" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="17" text-anchor="middle" font-size="6" font-weight="900">ĐQ</text></svg>`;
      case 'sp_dq_ce':
        return `<svg viewBox="0 0 40 30"><polygon points="20,1 32,6 36,15 32,24 20,29 8,24 4,15 8,6" fill="#fff" stroke="#000" stroke-width="2"/><text x="20" y="17" text-anchor="middle" font-size="6" font-weight="900">ĐQ</text></svg>`;
      case 'tro_gia':
        return `<svg viewBox="0 0 40 30"><rect x="4" y="6" width="32" height="18" rx="4" transform="rotate(-4 20 15)" fill="#222"/><text x="20" y="18" text-anchor="middle" fill="#fff" font-size="6" font-weight="900">TRỢ GIÁ</text></svg>`;
      case 'bclm':
        return `<svg viewBox="0 0 40 30"><circle cx="20" cy="15" r="12" fill="#fff" stroke="#000" stroke-width="2" stroke-dasharray="3 2"/><text x="20" y="17" text-anchor="middle" font-size="5.5" font-weight="900">BCLM</text></svg>`;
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
                <span class="stk-tpl-mini">${buildThumbSvg(it.id)}</span>
                <span class="stk-tpl-nm">${esc(it.name)}</span>
              </button>`
            )
            .join('')}
        </div>
      </div>`
    ).join('');
  }

  function buildMwgCardHtml(product, cfg) {
    const shape = cfg.shape;
    const size = cfg.size || 'large';
    const font = cfg.fontFamily || "'Oswald', 'Be Vietnam Pro', sans-serif";
    const orig = Number(product.giaGoc || 0);
    const promo = Number(product.price || 0);
    const diff = orig > promo ? orig - promo : 0;
    const pct = orig > 0 && diff > 0 ? Math.round((diff / orig) * 100) : 0;
    const tenSP = String(product.tenSP || '').trim() || 'TÊN SẢN PHẨM';
    const dateLine = String(cfg.applyDate || '').trim() || '01.12 - 31.12';
    const subNote = String(cfg.subNote || '').trim();
    const titleOverride = String(product.title || cfg.stickerTitle || '').trim();

    const promoStr = promo > 0 ? fmtVndDot(promo) : '0';
    const origStr = orig > 0 ? fmtVndDot(orig) : '0';
    const diffStr = diff > 0 ? fmtVndDot(diff) : (promo > 0 ? fmtVndDot(promo) : '0');

    // Cho phép chọn 1 dòng text ngắn hiển thị giá gốc (không in 0đ khi không có)
    const hasOrig = orig > 0 && orig > promo;
    const cardBaseStyle = `font-family: ${font};`;

    let inner = '';
    if (shape === 'oct_ptg') {
      inner = `${octagonDoubleSvg(false)}
        <div class="mwg-inner mwg-inner-oct">
          <div class="mwg-oct-title">${esc(titleOverride || 'GIẢM SỐC')}</div>
          <div class="mwg-oct-name">${esc(tenSP)}</div>
          <div class="mwg-oct-pct"><span class="mwg-pct-num">-${pct || 0}</span><span class="mwg-pct-sym">%</span></div>
          ${DUAL_LOGO_BAR}
          <div class="mwg-oct-date-lbl">THỜI GIAN ÁP DỤNG:</div>
          <div class="mwg-oct-date">${esc(dateLine)}</div>
        </div>`;
    } else if (shape === 'oct_gach') {
      inner = `${octagonDoubleSvg(false)}
        <div class="mwg-inner mwg-inner-oct">
          <div class="mwg-oct-title">${esc(titleOverride || 'GIẢM SỐC')}</div>
          <div class="mwg-oct-name">${esc(tenSP)}</div>
          ${hasOrig ? `<div class="mwg-oct-old">${esc(origStr)}đ</div>` : ''}
          <div class="mwg-oct-price">${esc(promoStr)}đ</div>
          ${DUAL_LOGO_BAR}
          <div class="mwg-oct-date-lbl">THỜI GIAN ÁP DỤNG:</div>
          <div class="mwg-oct-date">${esc(dateLine)}</div>
        </div>`;
    } else if (shape === 'oct_pmh') {
      const pmhVal = subNote || `${diffStr}đ`;
      inner = `${octagonDoubleSvg(false)}
        <div class="mwg-inner mwg-inner-oct">
          <div class="mwg-oct-title">${esc(titleOverride || 'ƯU ĐÃI')}</div>
          <div class="mwg-oct-name">${esc(tenSP)}</div>
          <div class="mwg-oct-pmh-lbl">TẶNG PHIẾU MUA HÀNG</div>
          <div class="mwg-oct-price">${esc(pmhVal)}</div>
          ${DUAL_LOGO_BAR}
          <div class="mwg-oct-date-lbl">THỜI GIAN ÁP DỤNG:</div>
          <div class="mwg-oct-date">${esc(dateLine)}</div>
        </div>`;
    } else if (shape === 'gc_gach_1') {
      inner = `<div class="mwg-banner-box">
          <div class="mwg-bn-main">${esc(promoStr)}</div>
          ${hasOrig ? `<div class="mwg-bn-old">${esc(origStr)}</div>` : ''}
          <div class="mwg-bn-name">${esc(tenSP)}</div>
        </div>`;
    } else if (shape === 'gc_gach_2') {
      inner = `<div class="mwg-banner-box">
          ${hasOrig ? `<div class="mwg-bn-old">${esc(origStr)}</div>` : ''}
          <div class="mwg-bn-main">${esc(promoStr)}</div>
          <div class="mwg-bn-name">${esc(tenSP)}</div>
        </div>`;
    } else if (shape === 'gc_gach_3') {
      inner = `${TICKET_SVG}
        <div class="mwg-inner mwg-inner-ticket">
          ${hasOrig ? `<div class="mwg-bn-old">${esc(origStr)}</div>` : ''}
          <div class="mwg-bn-main">${esc(promoStr)}</div>
          <div class="mwg-bn-name">${esc(tenSP)}</div>
        </div>`;
    } else if (shape === 'gc_giam_1') {
      inner = `<div class="mwg-banner-box">
          <div class="mwg-bn-tag">${esc(titleOverride && titleOverride !== 'GIÁ SỐC' ? titleOverride : 'GIẢM NGAY')}</div>
          <div class="mwg-bn-main">${esc(diffStr)}</div>
          <div class="mwg-bn-name">${esc(tenSP)}</div>
        </div>`;
    } else if (shape === 'gc_giam_2') {
      inner = `${TICKET_SVG}
        <div class="mwg-inner mwg-inner-ticket">
          <div class="mwg-bn-tag">${esc(titleOverride && titleOverride !== 'GIÁ SỐC' ? titleOverride : 'GIẢM NGAY')}</div>
          <div class="mwg-bn-main">${esc(diffStr)}</div>
          <div class="mwg-bn-name">${esc(tenSP)}</div>
        </div>`;
    } else if (shape === 'tc_0_ict') {
      inner = `${PENNANT_SVG}
        <div class="mwg-inner mwg-inner-shield">
          <div class="mwg-sh-pill-top">thegioididong</div>
          <div class="mwg-tc-head">TRẢ CHẬM</div>
          <div class="mwg-tc-zero"><span>0</span><i class="mwg-tc-pct">%</i></div>
        </div>`;
    } else if (shape === 'tc_0_ce') {
      inner = `${octagonDoubleSvg(true)}
        <div class="mwg-inner mwg-inner-oct">
          <div class="mwg-tc-head">TRẢ CHẬM</div>
          <div class="mwg-tc-ce-row">
            <span class="mwg-tc-ls">LÃI<br/>SUẤT</span>
            <span class="mwg-tc-zero-ce"><span>0</span><i class="mwg-tc-pct">%</i></span>
          </div>
          ${DUAL_LOGO_BAR}
        </div>`;
    } else if (shape === 'bh_roivo') {
      inner = `${SHIELD_DOUBLE_SVG}
        <div class="mwg-inner mwg-inner-shield">
          <div class="mwg-sh-ribbon">ĐƯỢC MUA KÈM</div>
          <div class="mwg-sh-title">BẢO HIỂM<br/>RƠI VỠ</div>
          <div class="mwg-sh-price">${esc(subNote || `${promoStr}Đ`)}</div>
          <div class="mwg-sh-foot">THAY LINH KIỆN MIỄN PHÍ<br/>TRONG 12 THÁNG</div>
        </div>`;
    } else if (shape === 'bh_morong') {
      inner = `${SHIELD_DOUBLE_SVG}
        <div class="mwg-inner mwg-inner-shield">
          <div class="mwg-sh-title">THÊM<br/><b>1 NĂM</b><br/>BẢO HÀNH</div>
          <div class="mwg-sh-foot">CHỈ TỪ:</div>
          <div class="mwg-sh-price">${esc(subNote || `${promoStr}đ`)}</div>
        </div>`;
    } else if (shape === 'tang_bh') {
      const yrs = subNote || '2 NĂM';
      inner = `${SHIELD_DOUBLE_SVG}
        <div class="mwg-inner mwg-inner-shield">
          <div class="mwg-sh-ribbon">ĐƯỢC TẶNG THÊM</div>
          <div class="mwg-sh-title"><b>${esc(yrs)}</b><br/>BẢO HÀNH</div>
          <div class="mwg-sh-box">BẢO HÀNH ĐẾN<br/><b>${esc(dateLine !== '01.12 - 31.12' ? dateLine : '3 NĂM')}</b></div>
        </div>`;
    } else if (shape === 'bh_1doi1') {
      inner = `${SHIELD_DOUBLE_SVG}
        <div class="mwg-inner mwg-inner-shield">
          <div class="mwg-sh-ribbon">ĐƯỢC MUA KÈM</div>
          <div class="mwg-sh-title"><b>1 ĐỔI 1</b><br/>TRONG 1 NĂM</div>
          <div class="mwg-sh-foot">CHỈ TỪ:</div>
          <div class="mwg-sh-price">${esc(subNote || `${promoStr}Đ`)}</div>
        </div>`;
    } else if (shape === 'sp_dq_ict') {
      inner = `${PENNANT_SVG}
        <div class="mwg-inner mwg-inner-shield">
          <div class="mwg-star-ring">★</div>
          <div class="mwg-dq-ict">ĐẶC<br/>QUYỀN</div>
        </div>`;
    } else if (shape === 'sp_dq_ce') {
      inner = `${octagonDoubleSvg(false)}
        <div class="mwg-inner mwg-inner-oct">
          <div class="mwg-dq-ce">SẢN PHẨM<br/><b>ĐẶC QUYỀN</b></div>
          ${DUAL_LOGO_BAR}
        </div>`;
    } else if (shape === 'tro_gia') {
      inner = `<div class="mwg-trogia-card">
          <div class="mwg-tg-top">TRỢ GIÁ</div>
          <div class="mwg-tg-val">${esc(subNote || `${diffStr}đ`)}</div>
          <div class="mwg-tg-bot">LÊN ĐỜI !</div>
        </div>`;
    } else if (shape === 'bclm') {
      inner = `${SCALLOP_SVG}
        <div class="mwg-inner mwg-inner-scallop">
          <div class="mwg-bclm-top">BỎ CŨ<br/>LẤY MỚI</div>
          <div class="mwg-bclm-bar">GIẢM THÊM</div>
          <div class="mwg-bclm-val">${esc(subNote || `${diffStr}đ`)}</div>
        </div>`;
    }

    return `<div class="stk-container stk-slot-${size}">
      <div class="stk-card stk-mwg-card stk-mwg-${shape} stk-text-${size}" style="${cardBaseStyle}">
        ${inner}
      </div>
    </div>`;
  }

  // CSS dùng chung cho CẢ modal xem trước LẪN cửa sổ in độc lập (1:1 tuyệt đối!)
  const MWG_PRINT_CSS = `
    .stk-slot-banner3 { width: 190mm; height: 88mm; }
    .stk-slot-quad4 { width: 92mm; height: 132mm; }
    .stk-slot-ict16 { width: 45mm; height: 66mm; }
    .stk-page-banner3 { flex-direction: column; align-items: center; justify-content: flex-start; gap: 6mm; }
    .stk-page-quad4 { gap: 4mm; align-content: center; }
    .stk-page-ict16 { gap: 3mm; align-content: flex-start; }

    .stk-mwg-card { border: none !important; padding: 0 !important; background: transparent !important; overflow: visible; color: #000; }
    .mwg-bg-svg { position: absolute; inset: 0; width: 100%; height: 100%; z-index: 0; pointer-events: none; }
    .mwg-crest-svg { width: 100%; height: 100%; display: block; }
    .mwg-inner { position: relative; z-index: 2; width: 100%; height: 100%; display: flex; flex-direction: column; align-items: center; justify-content: center; text-align: center; box-sizing: border-box; }
    .mwg-inner-oct { padding: 24% 12% 14%; gap: 2px; }
    .mwg-oct-title { font-weight: 900; font-size: 1.55em; line-height: 1; text-transform: uppercase; letter-spacing: 0.01em; }
    .mwg-oct-name { font-weight: 700; font-size: 0.62em; line-height: 1.15; max-width: 86%; text-transform: uppercase; overflow: hidden; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; margin: 2px 0; }
    .mwg-oct-pct { font-weight: 900; line-height: 0.9; display: flex; align-items: baseline; justify-content: center; }
    .mwg-pct-num { font-size: 3.1em; letter-spacing: -0.04em; }
    .mwg-pct-sym { font-size: 1.55em; }
    .mwg-oct-old { font-weight: 700; font-size: 1.15em; text-decoration: line-through; text-decoration-thickness: 2.5px; line-height: 1.05; white-space: nowrap; }
    .mwg-oct-price { font-weight: 900; font-size: 1.85em; line-height: 0.98; letter-spacing: -0.03em; white-space: nowrap; }
    .mwg-oct-pmh-lbl { font-weight: 900; font-size: 0.62em; line-height: 1.1; text-transform: uppercase; margin-top: 2px; }
    .mwg-dual-bar { display: inline-flex; align-items: center; border: 1.5px solid #000; border-radius: 2px; overflow: hidden; margin: 3px 0 2px; font-size: 0.44em; font-weight: 900; line-height: 1; white-space: nowrap; }
    .mwg-dual-tgdd { background: #000; color: #fff; padding: 2px 5px; font-style: italic; }
    .mwg-dual-dmx { background: #fff; color: #000; padding: 2px 5px; font-style: italic; }
    .mwg-oct-date-lbl { font-size: 0.44em; font-weight: 800; line-height: 1.05; }
    .mwg-oct-date { font-size: 0.56em; font-weight: 900; line-height: 1.05; }

    /* Giá chéo ngang */
    .mwg-banner-box { width: 100%; height: 100%; border: 4px solid #000; background: #fff; display: flex; flex-direction: column; align-items: center; justify-content: center; padding: 4% 5%; text-align: center; box-sizing: border-box; }
    .mwg-inner-ticket { padding: 4% 8%; gap: 2px; }
    .mwg-bn-tag { font-weight: 900; font-size: 1.7em; line-height: 1; text-transform: uppercase; }
    .mwg-bn-main { font-weight: 900; font-size: 3.4em; line-height: 0.94; letter-spacing: -0.03em; white-space: nowrap; }
    .mwg-bn-old { font-weight: 600; font-size: 2.35em; line-height: 0.96; text-decoration: line-through; text-decoration-thickness: 4px; white-space: nowrap; }
    .mwg-bn-name { font-weight: 700; font-size: 0.65em; text-transform: uppercase; margin-top: 4px; max-width: 92%; overflow: hidden; white-space: nowrap; text-overflow: ellipsis; }

    /* Trả chậm & Khiên Bảo hiểm / Bảo hành */
    .mwg-inner-shield { padding: 14% 12% 20%; gap: 4px; }
    .mwg-sh-pill-top { background: #000; color: #fff; font-size: 0.48em; font-weight: 900; font-style: italic; padding: 2px 8px; border-radius: 3px; }
    .mwg-tc-head { font-weight: 900; font-size: 1.25em; line-height: 1; }
    .mwg-tc-zero, .mwg-tc-zero-ce { position: relative; font-weight: 900; line-height: 0.85; display: inline-flex; align-items: flex-end; }
    .mwg-tc-zero span { font-size: 5.2em; }
    .mwg-tc-zero-ce span { font-size: 3.8em; }
    .mwg-tc-pct { font-style: normal; background: #000; color: #fff; border-radius: 50%; width: 1.25em; height: 1.25em; display: inline-flex; align-items: center; justify-content: center; font-size: 1.1em; font-weight: 900; margin-left: -0.15em; margin-bottom: 0.25em; }
    .mwg-tc-ce-row { display: flex; align-items: center; justify-content: center; gap: 6px; margin: 2px 0; }
    .mwg-tc-ls { background: #000; color: #fff; font-size: 0.66em; font-weight: 900; padding: 4px 6px; line-height: 1.05; border-radius: 3px; }

    .mwg-sh-ribbon { background: #000; color: #fff; font-size: 0.62em; font-weight: 900; padding: 3px 10px; border-radius: 3px; text-transform: uppercase; white-space: nowrap; }
    .mwg-sh-title { font-weight: 900; font-size: 1.25em; line-height: 1.04; text-transform: uppercase; }
    .mwg-sh-title b { font-size: 1.22em; }
    .mwg-sh-price { font-weight: 900; font-size: 1.32em; line-height: 1; white-space: nowrap; }
    .mwg-sh-foot { font-size: 0.48em; font-weight: 800; line-height: 1.15; text-transform: uppercase; }
    .mwg-sh-box { border: 2px solid #000; border-radius: 4px; padding: 3px 8px; font-size: 0.54em; font-weight: 800; line-height: 1.15; text-transform: uppercase; }
    .mwg-sh-box b { font-size: 1.35em; font-weight: 900; }

    .mwg-star-ring { width: 2.3em; height: 2.3em; border: 3px solid #000; border-radius: 50%; display: flex; align-items: center; justify-content: center; font-size: 1.3em; font-weight: 900; }
    .mwg-dq-ict { font-weight: 900; font-size: 1.6em; line-height: 1.02; margin-top: 6px; }
    .mwg-dq-ce { font-weight: 900; font-size: 1.5em; line-height: 1.05; text-transform: uppercase; margin: 4px 0; }
    .mwg-dq-ce b { font-size: 1.22em; }

    .mwg-trogia-card { width: 92%; background: #262626; color: #fff; border-radius: 14px; padding: 10% 8%; transform: rotate(-3deg); display: flex; flex-direction: column; align-items: center; justify-content: center; box-shadow: 0 3px 0 #000; }
    .mwg-tg-top { font-weight: 900; font-size: 1.4em; letter-spacing: 0.04em; background: #fff; color: #000; padding: 2px 10px; border-radius: 4px; margin-bottom: 4px; }
    .mwg-tg-val { font-weight: 900; font-size: 2.1em; line-height: 1; white-space: nowrap; }
    .mwg-tg-bot { font-weight: 900; font-size: 0.9em; align-self: flex-end; margin-top: 4px; font-style: italic; }

    .mwg-inner-scallop { padding: 18% 15%; gap: 4px; }
    .mwg-bclm-top { font-weight: 900; font-size: 1.35em; line-height: 1; }
    .mwg-bclm-bar { background: #000; color: #fff; font-size: 0.65em; font-weight: 900; padding: 2px 10px; border-radius: 4px; }
    .mwg-bclm-val { border: 2.5px solid #000; border-radius: 6px; padding: 2px 8px; font-weight: 900; font-size: 1.15em; white-space: nowrap; }

    /* Tỷ lệ font gốc theo từng kích thước giấy A4 */
    .stk-mwg-card.stk-text-landscape { font-size: 28pt; }
    .stk-mwg-card.stk-text-xlarge { font-size: 21pt; }
    .stk-mwg-card.stk-text-banner3 { font-size: 20pt; }
    .stk-mwg-card.stk-text-quad4 { font-size: 14.5pt; }
    .stk-mwg-card.stk-text-large { font-size: 11.5pt; }
    .stk-mwg-card.stk-text-small { font-size: 7.4pt; }
    .stk-mwg-card.stk-text-ict16 { font-size: 7.4pt; }
  `;

  window.DMXMwgFrames = {
    MWG_STYLE_GROUPS,
    MWG_META,
    isMwgTemplate,
    getSuggestedSize,
    buildPickerHtml,
    buildMwgCardHtml,
    MWG_PRINT_CSS,
  };
})();
