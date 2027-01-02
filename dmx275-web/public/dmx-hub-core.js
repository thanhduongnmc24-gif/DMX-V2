/* ============================================================================
 * DMX HUB CORE ENGINE (Shared Business Logic for Web 275 PC & Mobile PWA)
 * Đồng bộ 100% công thức với KhoDuLieu (App iOS) & renderer.mjs (Bot VPS)
 * ============================================================================ */
(function () {
  'use strict';

  function num(v) {
    if (typeof v === 'number') return Number.isFinite(v) ? v : 0;
    if (typeof v !== 'string') return 0;
    let s = v.replace(/[%\s]/g, '').replace(/[−–—﹣－]/g, '-').trim();
    if (!s || s === '-') return 0;
    if (s.includes(',') && s.includes('.')) {
      s = s.lastIndexOf(',') > s.lastIndexOf('.')
        ? s.replace(/\./g, '').replace(',', '.')
        : s.replace(/,/g, '');
    } else if (s.includes(',')) {
      s = /^-?\d{1,3}(,\d{3})+$/.test(s) ? s.replace(/,/g, '') : s.replace(',', '.');
    }
    const n = Number(s);
    return Number.isFinite(n) ? n : 0;
  }

  function fmtNum(v, digits = 2) {
    const n = num(v);
    return n.toLocaleString('vi-VN', {
      minimumFractionDigits: 0,
      maximumFractionDigits: digits,
    });
  }

  function fmtPct(v, digits = 2) {
    return `${fmtNum(v, digits)}%`;
  }

  function normalizeMaNV(raw) {
    return String(raw || '')
      .trim()
      .toUpperCase()
      .replace(/^ID\s*:\s*/i, '')
      .replace(/[^A-Z0-9._-]/g, '');
  }

  function normalizeKey(raw) {
    return String(raw || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[đĐ]/g, 'd')
      .toLowerCase()
      .replace(/[^a-z0-9]/g, '');
  }

  /**
   * Chuẩn hóa khóa môn thi đua khớp 100% với KhoDuLieu.chuanHoaKhoaLienMachThiDua trên App iOS:
   * Bỏ tiền tố tháng (T12 -, Tháng 12 -, [T12], ...) trước khi chuẩn hóa không dấu.
   */
  function normalizeSubjectKey(raw) {
    let s = String(raw || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[đĐ]/g, 'd')
      .toLowerCase()
      .trim();
    s = s
      .replace(/^\s*\[?\s*(?:thang|thg|t)\s*0?(?:1[0-2]|[1-9])(?:\s*\/\s*\d{2,4})?\s*\]?\s*[-–—:|./]?\s*/i, '')
      .replace(/\b(?:thang|thg|t)\s*0?(?:1[0-2]|[1-9])\b/gi, ' ');
    return s.replace(/[^a-z0-9]/g, '');
  }

  const DEFAULT_COMP_GROUPS = [
    { id: 'nhom_ce', ten: 'NHÓM CE – ĐIỆN MÁY', maMau: 'xanh_duong' },
    { id: 'nhom_ict', ten: 'NHÓM ICT – ĐIỆN THOẠI, PHỤ KIỆN', maMau: 'vang_cam' },
    { id: 'nhom_dv', ten: 'NHÓM DỊCH VỤ', maMau: 'xanh_la' },
  ];

  function suggestDefaultGroupId(ten) {
    const s = String(ten || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[đĐ]/g, 'd')
      .toLowerCase();
    const dv = [
      'bao hiem', 'sim', 'vas', 'vay tien', 'mo the', 'tra cham', 'tra gop',
      'vi tra sau', 'home credit', 'fe credit', 'hd saison', 'thu ho',
      'dich vu', 'tai chinh', 'bao hanh',
    ];
    if (dv.some((w) => s.includes(w))) return 'nhom_dv';
    const ict = [
      'laptop', 'dien thoai', 'smartphone', 'vivo', 'realme', 'iphone',
      'oppo', 'xiaomi', 'redmi', 'dong ho', 'smartwatch', 'tablet',
      'may tinh bang', 'loa', 'phu kien', 'tai nghe', 'sac ', 'cap ',
      'chuot', 'ban phim', 'may in', 'man hinh may tinh', 'ict',
    ];
    if (ict.some((w) => s.includes(w))) return 'nhom_ict';
    const ce = [
      'den nlmt', 'nang luong mat troi', 'hut bui', 'loc kk', 'loc khong khi',
      'hut am', 'tao am', 'tu lanh', 'tu dong', 'tu mat', 'may loc nuoc',
      'loc nuoc', 'ce samsung', 'dien tu', 'tivi', 'tv ', 'may lanh',
      'dieu hoa', 'may giat', 'may say', 'may rua chen', 'gia dung',
      'noi ', 'bep ', 'quat', 'ban ui', 'may nuoc nong', 'lo vi song',
      'dien may', 'ce ',
    ];
    if (ce.some((w) => s.includes(w))) return 'nhom_ce';
    return '';
  }

  /**
   * Quy tắc tự co giãn số lượng Top & Bottom theo quy mô nhân sự siêu thị:
   * - <= 0 NV: 0 Top, 0 Bottom
   * - 1 NV: 1 Top, 0 Bottom
   * - 2..5 NV: 1 Top, 1 Bottom (VD 5 NV -> 1 Top, 3 Giữa, 1 Bottom)
   * - 6..7 NV: 2 Top, 2 Bottom
   * - >= 8 NV: 3 Top, 3 Bottom
   */
  function getTopBottomQuota(totalCount) {
    const n = Math.max(0, Math.floor(Number(totalCount) || 0));
    if (n <= 0) return { topCount: 0, bottomCount: 0 };
    if (n === 1) return { topCount: 1, bottomCount: 0 };
    const k = n <= 5 ? 1 : n <= 7 ? 2 : 3;
    return { topCount: k, bottomCount: k };
  }

  function getMedalOrRank(rank, topCount = 3) {
    if (topCount > 0 && rank >= 1 && rank <= topCount) {
      if (rank === 1) return '🥇';
      if (rank === 2) return '🥈';
      if (rank === 3) return '🥉';
    }
    return String(rank);
  }

  function getColumnBadge(rankNum, totalCount) {
    if (!rankNum || rankNum < 1) return null;
    const { topCount, bottomCount } = getTopBottomQuota(totalCount);
    if (topCount > 0 && rankNum <= topCount) return { text: `TOP ${rankNum}`, isTop: true };
    if (bottomCount > 0 && rankNum > totalCount - bottomCount) return { text: 'BOTTOM', isTop: false };
    return null;
  }

  function stripFilterPhrases(name, filterWords) {
    let out = String(name || '').trim();
    if (!Array.isArray(filterWords) || !filterWords.length) return out;
    for (const w of filterWords) {
      const cleanW = String(w || '').trim();
      if (!cleanW) continue;
      const escaped = cleanW.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      out = out.replace(new RegExp(escaped, 'gi'), ' ');
    }
    return out.replace(/\s{2,}/g, ' ').replace(/^[\s\-–•:]+|[\s\-–•:]+$/g, '').trim() || String(name || '').trim();
  }

  function monthForecastFactor(ngayYmd, doanhThuObj) {
    const daQua = num(doanhThuObj?.soNgayDaQua);
    const tongNgay = num(doanhThuObj?.tongSoNgay);
    if (daQua > 0 && tongNgay >= daQua) {
      return tongNgay / daQua;
    }
    if (/^\d{4}-\d{2}-\d{2}$/.test(String(ngayYmd || ''))) {
      const [y, m, d] = String(ngayYmd).split('-').map(Number);
      const daysInMonth = new Date(y, m, 0).getDate();
      return daysInMonth / Math.max(1, d);
    }
    return 1;
  }

  /* ==================== 1. TỔNG QUAN DOANH THU ==================== */

  function computeRevenueOverview(duLieu, caiDat, ngayYmd, { realtime = false } = {}) {
    const rev = (realtime ? duLieu?.doanhThuRealtime : duLieu?.doanhThu) || {};
    const ptAdj = realtime
      ? (num(caiDat?.phanTramTargetRealtime) > 0 ? num(caiDat.phanTramTargetRealtime) : 100)
      : (num(caiDat?.phanTramTargetLuyKe) > 0 ? num(caiDat.phanTramTargetLuyKe) : 100);

    const factor = monthForecastFactor(ngayYmd, duLieu?.doanhThu);
    const dtQD = num(rev.doanhThuQuyDoi);
    const targetQDGoc = num(rev.targetQuyDoi);
    const targetQD = targetQDGoc * (ptAdj / 100);
    const duKienQD = num(rev.duKienQuyDoi) > 0 ? num(rev.duKienQuyDoi) : (realtime ? dtQD : dtQD * factor);
    const ptHTQD = targetQD > 0.0001 ? (dtQD / targetQD) * 100 : num(rev.phanTramHTQuyDoi);
    const ptDuKienQD =
      !realtime && Math.abs(ptAdj - 100) < 0.001 && num(rev.phanTramHTQuyDoi) > 0
        ? num(rev.phanTramHTQuyDoi)
        : targetQD > 0.0001
        ? (duKienQD / targetQD) * 100
        : ptHTQD;

    const dtThuc = num(rev.doanhThuThuc);
    const targetThuc = num(rev.targetThuc) * (ptAdj / 100);
    const duKienThuc = num(rev.duKienThuc) > 0 ? num(rev.duKienThuc) : (realtime ? dtThuc : dtThuc * factor);
    const ptHTThuc = targetThuc > 0.0001 ? (dtThuc / targetThuc) * 100 : num(rev.phanTramHTThuc);

    const tyLeQD = dtThuc > 0.0001 ? (dtQD / dtThuc) * 100 : 0;
    const phanTramQuyDoi = dtThuc > 0.0001 && dtQD > 0.0001 ? ((dtQD - dtThuc) / dtThuc) * 100 : 0;

    return {
      dtQD,
      targetQDGoc,
      targetQD,
      duKienQD,
      ptHTQD,
      ptDuKienQD,
      conThieuQD: Math.max(0, targetQD - dtQD),
      vuotQD: Math.max(0, dtQD - targetQD),
      dtThuc,
      targetThuc,
      duKienThuc,
      ptHTThuc,
      tyLeQD,
      phanTramQuyDoi,
      phanTramTraGop: num(rev.phanTramTraGop),
      doanhThuTraGop: num(rev.doanhThuTraGop),
      luotKhach: num(rev.luotKhach),
      soBill: num(rev.soBill),
      phanTramPVTC: num(rev.phanTramPVTC),
      tangGiamCungKy: num(rev.tangGiamCungKy),
      coTangGiam: Boolean(rev.coTangGiam),
      tb3Thang: num(rev.tb3Thang),
      soNgayDaQua: num(rev.soNgayDaQua),
      tongSoNgay: num(rev.tongSoNgay),
      phanTramTienDoThang: num(rev.phanTramTienDoThang),
      ptAdj,
    };
  }

  /* ==================== 2. BẢNG THI ĐUA NGÀNH HÀNG ==================== */

  function computeCompetitionBoard(duLieu, caiDat, ngayYmd, { realtime = false, sortMode = 'pct_desc', onlyTracked = false } = {}) {
    const rawList = Array.isArray(realtime ? duLieu?.danhSachThiDuaRealtime : duLieu?.danhSachThiDua)
      ? (realtime ? duLieu.danhSachThiDuaRealtime : duLieu.danhSachThiDua)
      : [];
    const filterWords = Array.isArray(caiDat?.danhSachCumTuLocBo) ? caiDat.danhSachCumTuLocBo : [];

    // Khớp dấu sao (*) theo cả khóa đầy đủ và khóa bỏ tiền tố tháng (đồng bộ 100% App iOS)
    const starSet = new Set();
    for (const rawStar of Array.isArray(caiDat?.monThiDuaDanhDauSao) ? caiDat.monThiDuaDanhDauSao : []) {
      const k1 = normalizeKey(rawStar);
      const k2 = normalizeSubjectKey(rawStar);
      if (k1) starSet.add(k1);
      if (k2) starSet.add(k2);
    }

    // Khớp bộ lọc môn đang theo dõi từ App iOS (monThiDuaTheoDoiLuyKe / Realtime)
    const trackedRaw = realtime
      ? (Array.isArray(caiDat?.monThiDuaTheoDoiRealtime) ? caiDat.monThiDuaTheoDoiRealtime : [])
      : (Array.isArray(caiDat?.monThiDuaTheoDoiLuyKe) ? caiDat.monThiDuaTheoDoiLuyKe : []);
    const trackedSet = new Set();
    for (const rawT of trackedRaw) {
      const k1 = normalizeKey(rawT);
      const k2 = normalizeSubjectKey(rawT);
      if (k1) trackedSet.add(k1);
      if (k2) trackedSet.add(k2);
    }

    // Khớp phân nhóm môn thi đua theo cả khóa gốc & khóa không tháng
    const groupMap = caiDat?.phanNhomMonThiDua && typeof caiDat.phanNhomMonThiDua === 'object' ? caiDat.phanNhomMonThiDua : {};
    const groupLookup = new Map();
    for (const [gk, gv] of Object.entries(groupMap)) {
      const gid = String(gv || '').trim();
      if (!gid) continue;
      const k1 = normalizeKey(gk);
      const k2 = normalizeSubjectKey(gk);
      if (k1) groupLookup.set(k1, gid);
      if (k2) groupLookup.set(k2, gid);
    }

    const groupsDefRaw = Array.isArray(caiDat?.nhomMonThiDua) && caiDat.nhomMonThiDua.length
      ? caiDat.nhomMonThiDua
      : DEFAULT_COMP_GROUPS;
    const groupsDef = groupsDefRaw
      .map((g) => ({
        id: String(g?.id || ''),
        ten: String(g?.ten || g?.tenNhom || g?.id || 'Nhóm thi đua'),
        maMau: String(g?.maMau || g?.mauSac || 'xanh_duong'),
      }))
      .filter((g) => g.id);
    const validGroupIds = new Set(groupsDef.map((g) => g.id));
    const factor = monthForecastFactor(ngayYmd, duLieu?.doanhThu);

    // Khi đang xem Realtime: ánh xạ số Thừa/Thiếu của Lũy kế để tính "Thừa/Thiếu LK sau trừ Realtime"
    const lkByKey = new Map();
    if (realtime && Array.isArray(duLieu?.danhSachThiDua)) {
      for (const lkItem of duLieu.danhSachThiDua) {
        const lkGoc = String(lkItem?.tenNganhHangGoc || lkItem?.tenNganhHang || '').trim();
        const lkThucHien = num(lkItem?.thucHien);
        const lkTargetGoc = num(lkItem?.targetGoc) > 0 ? num(lkItem?.targetGoc) : num(lkItem?.target);
        const lkPtDC = num(lkItem?.phanTramDieuChinhTarget) >= 50 && num(lkItem?.phanTramDieuChinhTarget) <= 200
          ? num(lkItem.phanTramDieuChinhTarget)
          : 100;
        const lkTarget = num(lkItem?.target) > 0 ? num(lkItem.target) : lkTargetGoc * (lkPtDC / 100);
        const info = { thucHien: lkThucHien, target: lkTarget, chenhLech: lkThucHien - lkTarget };
        const k1 = normalizeSubjectKey(lkGoc);
        const k2 = normalizeKey(lkGoc);
        if (k1) lkByKey.set(k1, info);
        if (k2) lkByKey.set(k2, info);
      }
    }

    const allRows = rawList.map((item, idx) => {
      const goc = String(item?.tenNganhHangGoc || item?.tenNganhHang || '').trim();
      const tenHienThi = stripFilterPhrases(goc || item?.tenNganhHang, filterWords);
      const key = normalizeKey(goc || tenHienThi);
      const loai = item?.loaiChiTieu === 'SL' ? 'SL' : 'DT';
      const thucHien = num(item?.thucHien);
      const targetGoc = num(item?.targetGoc) > 0 ? num(item.targetGoc) : num(item?.target);
      const ptDieuChinh = num(item?.phanTramDieuChinhTarget) >= 50 && num(item?.phanTramDieuChinhTarget) <= 200
        ? num(item.phanTramDieuChinhTarget)
        : 100;
      const target = num(item?.target) > 0 ? num(item.target) : targetGoc * (ptDieuChinh / 100);
      const phanTramHT = target > 0.0001 ? (thucHien / target) * 100 : num(item?.phanTramHTGoc);
      const phanTramDuBao = realtime
        ? phanTramHT
        : num(item?.phanTramDuBaoGoc) > 0.0001
        ? num(item.phanTramDuBaoGoc)
        : phanTramHT * factor;
      const duKien = realtime
        ? thucHien
        : num(item?.duKienGoc) > 0.0001
        ? num(item.duKienGoc)
        : target > 0.0001
        ? (target * phanTramDuBao) / 100
        : thucHien * factor;

      const subjectKey = normalizeSubjectKey(goc || tenHienThi) || key;
      const dispKey = normalizeSubjectKey(tenHienThi) || normalizeKey(tenHienThi);
      let groupId =
        groupLookup.get(subjectKey) ||
        groupLookup.get(key) ||
        groupLookup.get(dispKey) ||
        groupMap[goc] ||
        '';
      if (!groupId || !validGroupIds.has(groupId)) {
        const suggested = suggestDefaultGroupId(tenHienThi || goc);
        groupId = suggested && validGroupIds.has(suggested) ? suggested : '';
      }
      const isStarred =
        starSet.has(subjectKey) ||
        starSet.has(key) ||
        starSet.has(dispKey) ||
        starSet.has(normalizeKey(tenHienThi));
      const isTracked =
        trackedSet.size === 0 ||
        trackedSet.has(subjectKey) ||
        trackedSet.has(key) ||
        trackedSet.has(dispKey);
      const lkMatch = realtime ? (lkByKey.get(subjectKey) || lkByKey.get(key) || lkByKey.get(dispKey) || null) : null;
      const lkChenhLechGoc = lkMatch ? lkMatch.chenhLech : null;
      // Thừa/Thiếu Lũy kế sau khi cộng thêm số bán được của Realtime hôm nay (nếu đang thiếu -20, bán thêm 5 -> còn thiếu -15)
      const lkThuaThieuSauRT = lkMatch ? lkMatch.chenhLech + thucHien : null;

      return {
        idx,
        id: item?.id || `mon-${idx}`,
        key,
        subjectKey,
        tenNganhHangGoc: goc || tenHienThi,
        tenNganhHang: tenHienThi,
        loaiChiTieu: loai,
        thucHien,
        target,
        targetGoc,
        phanTramDieuChinhTarget: ptDieuChinh,
        phanTramHT,
        duKien,
        phanTramDuBao,
        chenhLech: thucHien - target,
        conThieu: Math.max(0, target - thucHien),
        lkChenhLechGoc,
        lkThuaThieuSauRT,
        daDat: phanTramHT >= 99.995,
        daDatDuBao: phanTramDuBao >= 99.995,
        isStarred,
        isTracked,
        groupId,
      };
    });

    const rows = onlyTracked && trackedSet.size > 0 ? allRows.filter((r) => r.isTracked) : allRows;

    const sorted = [...rows].sort((a, b) => {
      if (a.isStarred !== b.isStarred) return a.isStarred ? -1 : 1;
      const metricA = realtime ? a.phanTramHT : a.phanTramDuBao;
      const metricB = realtime ? b.phanTramHT : b.phanTramDuBao;
      if (sortMode === 'pct_asc') return metricA - metricB;
      if (sortMode === 'name_az') return a.tenNganhHang.localeCompare(b.tenNganhHang, 'vi');
      if (sortMode === 'gap_desc') return b.conThieu - a.conThieu;
      return metricB - metricA;
    });

    const withTarget = rows.filter((r) => r.target > 0.0001);
    const soDat = withTarget.filter((r) => (realtime ? r.daDat : r.daDatDuBao)).length;
    const tbHT = withTarget.length
      ? withTarget.reduce((s, r) => s + Math.min(200, realtime ? r.phanTramHT : r.phanTramDuBao), 0) / withTarget.length
      : 0;

    // Tổng hợp theo nhóm ngành hàng nếu có chia nhóm
    const groupSummaries = groupsDef.map((g) => {
      const members = sorted.filter((r) => r.groupId === g.id);
      const memWithTg = members.filter((r) => r.target > 0.0001);
      const datCnt = memWithTg.filter((r) => (realtime ? r.daDat : r.daDatDuBao)).length;
      const avgPct = memWithTg.length
        ? memWithTg.reduce((s, r) => s + (realtime ? r.phanTramHT : r.phanTramDuBao), 0) / memWithTg.length
        : 0;
      return {
        id: g.id,
        ten: g.ten,
        tenNhom: g.ten,
        maMau: g.maMau,
        mauSac: g.maMau,
        members,
        soDat: datCnt,
        tongMon: memWithTg.length,
        avgPct,
      };
    });

    return {
      rows: sorted,
      rawCount: allRows.length,
      hasTrackedFilter: trackedSet.size > 0,
      trackedCount: trackedSet.size > 0 ? allRows.filter((r) => r.isTracked).length : allRows.length,
      groupsDef,
      tongMonCoTarget: withTarget.length,
      soMonDat: soDat,
      soMonChuaDat: Math.max(0, withTarget.length - soDat),
      tbPhanTram: tbHT,
      groups: groupSummaries,
    };
  }

  /* ==================== 2B. THEO DÕI MÔN (ĐỢT THI ĐUA KHOẢNG NGÀY) & BIỂU ĐỒ REALTIME ==================== */

  function listDatesInRange(startYmd, endYmd) {
    const m1 = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(startYmd || ''));
    const m2 = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(endYmd || ''));
    if (!m1 || !m2) return [];
    let d1 = new Date(Number(m1[1]), Number(m1[2]) - 1, Number(m1[3]));
    let d2 = new Date(Number(m2[1]), Number(m2[2]) - 1, Number(m2[3]));
    if (d1 > d2) {
      const tmp = d1;
      d1 = d2;
      d2 = tmp;
    }
    const out = [];
    const cur = new Date(d1.getTime());
    let guard = 0;
    while (cur <= d2 && guard < 62) {
      const y = cur.getFullYear();
      const mo = String(cur.getMonth() + 1).padStart(2, '0');
      const da = String(cur.getDate()).padStart(2, '0');
      out.push(`${y}-${mo}-${da}`);
      cur.setDate(cur.getDate() + 1);
      guard += 1;
    }
    return out;
  }

  function computeTrackedCampaignReport(dot, monthDays, ngayYmd) {
    if (!dot || typeof dot !== 'object') return null;
    const dates = listDatesInRange(dot.ngayBatDau, dot.ngayKetThuc);
    const today = /^\d{4}-\d{2}-\d{2}$/.test(String(ngayYmd || '')) ? String(ngayYmd) : dates[dates.length - 1] || '';
    const daKetThuc = Boolean(dot.ngayKetThuc && today > dot.ngayKetThuc);
    const soNgayConLai = daKetThuc ? 0 : dates.filter((d) => d >= today).length;
    const dsMon = Array.isArray(dot.danhSachMon) ? dot.danhSachMon : [];

    let soNgayCoSoRealtime = 0;
    const bySubjectSum = new Map();
    const bySubjectDays = new Map();

    for (const d of dates) {
      const dayData = monthDays?.[d];
      const rtList = Array.isArray(dayData?.danhSachThiDuaRealtime) ? dayData.danhSachThiDuaRealtime : [];
      if (rtList.length > 0) soNgayCoSoRealtime += 1;
      for (const item of rtList) {
        const val = num(item?.thucHien);
        const k1 = normalizeSubjectKey(item?.tenNganhHangGoc || item?.tenNganhHang);
        const k2 = normalizeKey(item?.tenNganhHangGoc || item?.tenNganhHang);
        if (k1) {
          bySubjectSum.set(k1, (bySubjectSum.get(k1) || 0) + val);
          if (val > 0) bySubjectDays.set(k1, (bySubjectDays.get(k1) || 0) + 1);
        }
        if (k2 && k2 !== k1) {
          bySubjectSum.set(k2, (bySubjectSum.get(k2) || 0) + val);
          if (val > 0) bySubjectDays.set(k2, (bySubjectDays.get(k2) || 0) + 1);
        }
      }
    }

    const cacDong = dsMon
      .map((m, idx) => {
        const k1 = normalizeSubjectKey(m?.khoaMon || m?.tenMon);
        const k2 = normalizeKey(m?.khoaMon || m?.tenMon);
        const daDat = bySubjectSum.get(k1) ?? bySubjectSum.get(k2) ?? 0;
        const soNgayCoSo = bySubjectDays.get(k1) ?? bySubjectDays.get(k2) ?? 0;
        const target = Math.max(0, num(m?.targetRieng));
        const conThieu = Math.max(0, target - daDat);
        const phanTramHT = target > 0.0001 ? (daDat / target) * 100 : daDat > 0 ? 100 : 0;
        const canChayMoiNgay = soNgayConLai > 0 ? conThieu / soNgayConLai : conThieu;
        return {
          idx,
          khoaMon: String(m?.khoaMon || k1 || ''),
          tenMon: String(m?.tenMon || m?.khoaMon || 'Môn thi đua'),
          loaiChiTieu: m?.loaiChiTieu === 'SL' ? 'SL' : 'DT',
          daDat,
          target,
          conThieu,
          phanTramHT,
          canChayMoiNgay,
          soNgayConLai,
          soNgayCoSo,
          daKetThuc,
          datTarget: target > 0.0001 && daDat >= target - 0.0001,
        };
      })
      .sort((a, b) => b.phanTramHT - a.phanTramHT);

    const coTarget = cacDong.filter((r) => r.target > 0.0001);
    const soMonDat = coTarget.filter((r) => r.datTarget).length;
    const tbPhanTramHT = coTarget.length ? coTarget.reduce((s, r) => s + r.phanTramHT, 0) / coTarget.length : 0;

    return {
      dot,
      tongSoNgay: dates.length,
      soNgayCoSoRealtime,
      soNgayConLai,
      daKetThuc,
      cacDong,
      soMonDat,
      tongMonCoTarget: coTarget.length,
      tbPhanTramHT,
    };
  }

  function computeMonthlyRealtimeChart(monthDays, ngayYmd, duLieu, caiDat) {
    const baseYmd = /^\d{4}-\d{2}-\d{2}$/.test(String(ngayYmd || '')) ? String(ngayYmd) : '';
    const monthPrefix = baseYmd ? baseYmd.slice(0, 7) : Object.keys(monthDays || {}).sort()[0]?.slice(0, 7) || '';
    if (!monthPrefix) {
      return { monthPrefix: '', daysInMonth: 30, days: [], activeCount: 0, totalDT: 0, avgDT: 0, targetPerDay: 0, maxDT: 1, passDays: 0 };
    }

    const [y, m] = monthPrefix.split('-').map(Number);
    const daysInMonth = new Date(y, m, 0).getDate();
    const ov = computeRevenueOverview(duLieu, caiDat, baseYmd || `${monthPrefix}-01`, { realtime: false });
    const targetPerDay = ov.targetThang > 0 ? ov.targetThang / daysInMonth : 0;

    const days = [];
    for (let d = 1; d <= daysInMonth; d++) {
      const ymd = `${monthPrefix}-${String(d).padStart(2, '0')}`;
      const dd = monthDays?.[ymd];
      const rt = dd?.doanhThuRealtime;
      const dtQD = num(rt?.doanhThuQuyDoi);
      const dtThuc = num(rt?.doanhThuThuc);
      const tgNgay = num(rt?.target) > 0 ? num(rt?.target) : targetPerDay;
      const hasData =
        dtQD > 0.0001 ||
        dtThuc > 0.0001 ||
        (Array.isArray(dd?.danhSachThiDuaRealtime) && dd.danhSachThiDuaRealtime.length > 0);
      days.push({
        day: d,
        ymd,
        dtQD,
        dtThuc,
        target: tgNgay,
        pct: tgNgay > 0.0001 ? (dtQD / tgNgay) * 100 : 0,
        hasData,
        isSelected: ymd === baseYmd,
      });
    }

    const activeDays = days.filter((x) => x.hasData);
    const totalDT = activeDays.reduce((s, x) => s + x.dtQD, 0);
    const avgDT = activeDays.length ? totalDT / activeDays.length : 0;
    const maxDT = Math.max(targetPerDay, ...days.map((x) => x.dtQD), 1);
    const passDays = activeDays.filter((x) => x.target > 0 && x.dtQD >= x.target).length;

    return {
      monthPrefix,
      daysInMonth,
      days,
      activeCount: activeDays.length,
      totalDT,
      avgDT,
      targetPerDay,
      maxDT,
      passDays,
    };
  }

  /* ==================== 3. BẢNG XẾP HẠNG & SỨC KHỎE NHÂN VIÊN ==================== */

  function computeEmployeeRanking(duLieu, caiDat, { realtime = false, sortBy = 'dt_desc' } = {}) {
    const dsQuanLy = Array.isArray(caiDat?.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];
    const dtRaw = Array.isArray(realtime ? duLieu?.doanhThuNhanVienRealtime : duLieu?.doanhThuNhanVien)
      ? (realtime ? duLieu.doanhThuNhanVienRealtime : duLieu.doanhThuNhanVien)
      : [];
    const cacMon = (Array.isArray(realtime ? duLieu?.danhSachThiDuaRealtime : duLieu?.danhSachThiDua)
      ? (realtime ? duLieu.danhSachThiDuaRealtime : duLieu.danhSachThiDua)
      : []
    ).filter((m) => num(m?.target) > 0.0001);
    const bangTDNV = (realtime ? duLieu?.thiDuaNhanVienRealtime : duLieu?.thiDuaNhanVien) || {};

    const hasOfficialRoster = dsQuanLy.length > 0;
    const nvMap = new Map();
    const nvByNormName = new Map();
    for (const q of dsQuanLy) {
      const k = normalizeMaNV(q?.maNV);
      if (!k) continue;
      const entry = {
        maKey: k,
        maNV: String(q?.maNV || k).trim(),
        hoTen: String(q?.hoTen || k).trim(),
        taiKhoanLine: String(q?.taiKhoanLine || '').trim(),
        dtQD: 0,
        soLuong: 0,
        dtVay: 0,
        phanTramTiTrongGoc: 0,
        gioCongTaiST: 0,
        gioCongHoTro: 0,
        _bestScore: -1,
      };
      nvMap.set(k, entry);
      const nk = normalizeKey(entry.hoTen);
      if (nk) nvByNormName.set(nk, k);
    }

    for (const item of dtRaw) {
      const rawK = normalizeMaNV(item?.maNV);
      let targetKey = rawK && nvMap.has(rawK) ? rawK : '';
      if (!targetKey && hasOfficialRoster) {
        const nk = normalizeKey(item?.hoTen);
        if (nk && nvByNormName.has(nk)) {
          targetKey = nvByNormName.get(nk);
        }
      }
      // Giống hệt App iOS (KhoDuLieu.tongHopNhanVien): khi siêu thị đã khai báo danh sách nhân viên,
      // chỉ tính các nhân viên thuộc danh sách đó (bỏ qua người ngoài / quản lý bị quét dư từ ảnh BI).
      if (hasOfficialRoster && !targetKey) continue;
      const k = targetKey || rawK;
      if (!k) continue;

      const cur = nvMap.get(k) || {
        maKey: k,
        maNV: String(item?.maNV || k).trim(),
        hoTen: String(item?.hoTen || k).trim(),
        taiKhoanLine: '',
        dtQD: 0,
        soLuong: 0,
        dtVay: 0,
        phanTramTiTrongGoc: 0,
        gioCongTaiST: 0,
        gioCongHoTro: 0,
        _bestScore: -1,
      };
      if (!cur.hoTen || cur.hoTen === k) cur.hoTen = String(item?.hoTen || k).trim();

      const itemDT = num(item?.doanhThuQD);
      const itemSL = num(item?.soLuong);
      const itemVay = num(item?.dtQDKhoanVay ?? item?.dtKhoanVay);
      const itemTT = num(item?.phanTramTiTrong ?? item?.phanTramQuyDoi);
      const itemGC = num(item?.gioCong ?? item?.gioCongTaiST);
      const itemGCHT = num(item?.gioCongHoTro);
      const score = Math.abs(itemDT) * 1000 + Math.abs(itemSL) * 10 + Math.abs(itemTT);

      // Khử trùng lặp khi 2 ảnh quét giao nhau cùng 1 nhân viên (ưu tiên bản ghi đầy đủ hơn, không cộng dồn gấp đôi)
      if (score >= cur._bestScore) {
        cur._bestScore = score;
        if (Math.abs(itemDT) > 0.0001 || Math.abs(cur.dtQD) < 0.0001) cur.dtQD = itemDT;
        if (Math.abs(itemSL) > 0.0001 || Math.abs(cur.soLuong) < 0.0001) cur.soLuong = itemSL;
        if (Math.abs(itemVay) > 0.0001 || Math.abs(cur.dtVay) < 0.0001) cur.dtVay = itemVay;
        if (Math.abs(itemTT) > 0.0001 || Math.abs(cur.phanTramTiTrongGoc) < 0.0001) cur.phanTramTiTrongGoc = itemTT;
      } else {
        if (Math.abs(cur.dtQD) < 0.0001 && Math.abs(itemDT) > 0.0001) cur.dtQD = itemDT;
        if (Math.abs(cur.soLuong) < 0.0001 && Math.abs(itemSL) > 0.0001) cur.soLuong = itemSL;
        if (Math.abs(cur.dtVay) < 0.0001 && Math.abs(itemVay) > 0.0001) cur.dtVay = itemVay;
        if (Math.abs(cur.phanTramTiTrongGoc) < 0.0001 && Math.abs(itemTT) > 0.0001) cur.phanTramTiTrongGoc = itemTT;
      }
      cur.gioCongTaiST = Math.max(cur.gioCongTaiST, itemGC);
      cur.gioCongHoTro = Math.max(cur.gioCongHoTro, itemGCHT);
      nvMap.set(k, cur);
    }

    const baseList = Array.from(nvMap.values());
    const totalStaff = baseList.length;
    const tongDTDuong = baseList.reduce((s, x) => s + (x.dtQD > 0 ? x.dtQD : 0), 0);
    const tongDTQD = baseList.reduce((s, x) => s + x.dtQD, 0);

    const revST = (realtime ? duLieu?.doanhThuRealtime : duLieu?.doanhThu) || {};
    const ptAdj = realtime
      ? (num(caiDat?.phanTramTargetRealtime) > 0 ? num(caiDat.phanTramTargetRealtime) : 100)
      : (num(caiDat?.phanTramTargetLuyKe) > 0 ? num(caiDat.phanTramTargetLuyKe) : 100);
    const targetSieuThi = (num(revST.targetQuyDoi) || num(revST.targetThuc)) * (ptAdj / 100);
    const targetMoiNV = totalStaff > 0 && targetSieuThi > 0 ? targetSieuThi / totalStaff : 0;

    const stripMonthPrefix = (s) =>
      String(s || '')
        .replace(/^[★⭐+\s]+/, '')
        .replace(/^t\d{1,2}\s*[-–—:.\s]+/i, '')
        .replace(/\s*\((?:DT|SL)\)\s*$/i, '')
        .trim();

    const filterWords = Array.isArray(caiDat?.danhSachCumTuLocBo) ? caiDat.danhSachCumTuLocBo : [];
    const bangEntries = Object.entries(bangTDNV).map(([rawK, val]) => ({
      rawK,
      kFull: normalizeKey(rawK),
      kClean: normalizeKey(stripMonthPrefix(rawK)),
      kLoc: normalizeKey(stripFilterPhrases(rawK, filterWords)),
      val,
    }));

    const tokenizeSubjectWords = (s) =>
      String(s || '')
        .normalize('NFD')
        .replace(/[\u0300-\u036f]/g, '')
        .replace(/[đĐ]/g, 'D')
        .toUpperCase()
        .replace(/^T\s*\d{1,2}\s*[-–—−]+\s*/, '')
        .replace(/[^A-Z0-9]+/g, ' ')
        .trim()
        .split(' ')
        .filter((w) => w.length >= 2);
    const BRAND_QUALIFIERS = new Set(['SAMSUNG', 'TCL', 'OPPO', 'VIVO', 'REALME', 'HOME', 'CREDIT', 'NCC', 'ANDROID', 'APPLE', 'IPHONE', 'IPAD', 'MACBOOK']);

    const findMapForMon = (mon) => {
      const goc = String(mon.tenNganhHangGoc || mon.tenNganhHang || '').trim();
      const ten = String(mon.tenNganhHang || goc).trim();
      const cands = new Set(
        [
          normalizeKey(goc),
          normalizeKey(ten),
          normalizeKey(stripMonthPrefix(goc)),
          normalizeKey(stripMonthPrefix(ten)),
          normalizeKey(stripFilterPhrases(goc, filterWords)),
          normalizeKey(stripMonthPrefix(stripFilterPhrases(goc, filterWords))),
        ].filter(Boolean)
      );
      // 1. Khớp chính xác theo bất kỳ biến thể khóa nào (có hoặc không có "T12 - ")
      for (const e of bangEntries) {
        if (cands.has(e.kFull) || cands.has(e.kClean) || cands.has(e.kLoc)) {
          return e.val;
        }
      }
      // 2. Khớp tiền tố/chứa nhau cho tên môn dài bị dấu "..." (vd: "Hút bụi / Máy Lọc KK / ...")
      for (const e of bangEntries) {
        const ek = e.kClean || e.kFull;
        if (!ek || ek.length < 6) continue;
        for (const ck of cands) {
          if (ck.length >= 6 && (ek.includes(ck) || ck.includes(ek))) {
            return e.val;
          }
        }
      }
      // 3. Khớp tập con từ khóa cho tên rút gọn / thiếu 1 vế (vd: "TU LANH TU MAT" <-> "T12 - Tủ lạnh, Tủ đông, Tủ mát")
      const targetTokens = new Set(tokenizeSubjectWords(ten || goc));
      if (targetTokens.size >= 2) {
        const hits = [];
        for (const e of bangEntries) {
          const candTokens = new Set(tokenizeSubjectWords(e.rawK));
          if (candTokens.size < 2) continue;
          const brandConflict = [...BRAND_QUALIFIERS].some((b) => candTokens.has(b) !== targetTokens.has(b));
          if (brandConflict) continue;
          const candInTarget = candTokens.size >= 3 && [...candTokens].every((t) => targetTokens.has(t));
          const targetInCand = targetTokens.size >= 3 && [...targetTokens].every((t) => candTokens.has(t));
          const shared = [...candTokens].filter((t) => targetTokens.has(t)).length;
          const union = new Set([...candTokens, ...targetTokens]).size;
          const jaccard = union > 0 ? shared / union : 0;
          if (candInTarget || targetInCand || (shared >= 2 && jaccard >= 0.45)) {
            hits.push({ val: e.val, score: (candInTarget || targetInCand ? 10 : 0) + shared + jaccard });
          }
        }
        if (hits.length === 1) return hits[0].val;
        if (hits.length > 1) {
          hits.sort((a, b) => b.score - a.score);
          if (hits[0].score > hits[1].score + 0.01) return hits[0].val;
        }
      }
      return null;
    };

    const readValFromMapMon = (mapMon, nv) => {
      if (!mapMon || typeof mapMon !== 'object') return 0;
      let raw = mapMon[nv.maNV] ?? mapMon[nv.maKey] ?? mapMon[nv.maKey.toLowerCase()];
      if (raw === undefined) {
        const foundK = Object.keys(mapMon).find((k) => !k.startsWith('__') && normalizeMaNV(k) === nv.maKey);
        if (foundK) raw = mapMon[foundK];
      }
      if (raw && typeof raw === 'object') return num(raw.thucHien ?? raw.value ?? raw.val);
      return num(raw);
    };

    const chiaTargetMap = caiDat?.chiaTargetNganhHang && typeof caiDat.chiaTargetNganhHang === 'object' ? caiDat.chiaTargetNganhHang : {};
    const chiaTargetEntries = Object.entries(chiaTargetMap).map(([k, list]) => ({
      kFull: normalizeKey(k),
      kClean: normalizeKey(stripMonthPrefix(k)),
      set: new Set((Array.isArray(list) ? list : []).map(normalizeMaNV).filter(Boolean)),
    }));

    const findAssignedSetForMon = (mon) => {
      const goc = String(mon.tenNganhHangGoc || mon.tenNganhHang || '').trim();
      const k1 = normalizeKey(goc);
      const k2 = normalizeKey(stripMonthPrefix(goc));
      const hit = chiaTargetEntries.find((e) => (e.set.size > 0) && (e.kFull === k1 || e.kClean === k2 || e.kFull === k2));
      return hit ? hit.set : null;
    };

    // Tính điểm thi đua từng môn cho mỗi NV
    const enriched = baseList.map((nv) => {
      let soMonDat = 0;
      let tongPTMon = 0;
      let tongMonDuocGiao = 0;
      const chiTietMon = [];

      for (const mon of cacMon) {
        const goc = String(mon.tenNganhHangGoc || mon.tenNganhHang || '').trim();
        const keyNorm = normalizeKey(goc);
        const mapMon = findMapForMon(mon);
        const assignedSet = findAssignedSetForMon(mon);
        const duocGiao = !assignedSet || assignedSet.has(nv.maKey);
        const soNguoiChia = assignedSet ? assignedSet.size : totalStaff;
        const tgCaNhan = duocGiao && soNguoiChia > 0 ? num(mon.target) / soNguoiChia : 0;
        const thCaNhan = readValFromMapMon(mapMon, nv);
        const ptMon = tgCaNhan > 0.0001 ? (thCaNhan / tgCaNhan) * 100 : 0;
        if (duocGiao) {
          tongMonDuocGiao++;
          if (ptMon >= 99.995) soMonDat++;
          tongPTMon += Math.min(200, Math.max(0, ptMon));
        }
        chiTietMon.push({
          khoaMon: keyNorm,
          tenMon: stripFilterPhrases(goc, filterWords),
          loaiChiTieu: mon.loaiChiTieu || 'DT',
          thucHienMonST: num(mon.thucHien),
          thucHien: thCaNhan,
          targetCaNhan: tgCaNhan,
          phanTramHT: ptMon,
          daDat: duocGiao && ptMon >= 99.995,
        });
      }

      const phanTramHTTB = tongMonDuocGiao > 0 ? tongPTMon / tongMonDuocGiao : 0;
      const phanTramHTDT = targetMoiNV > 0.0001 ? (nv.dtQD / targetMoiNV) * 100 : null;
      const phanTramTiTrong = Math.abs(nv.phanTramTiTrongGoc) > 0.001
        ? nv.phanTramTiTrongGoc
        : tongDTDuong > 0.0001
        ? (nv.dtQD / tongDTDuong) * 100
        : 0;

      const diemSucKhoe = tongMonDuocGiao > 0 && phanTramHTDT !== null
        ? phanTramHTDT * 0.55 + phanTramHTTB * 0.45
        : phanTramHTDT !== null
        ? phanTramHTDT
        : phanTramHTTB;

      return {
        ...nv,
        soMonDat,
        tongMonGiao: tongMonDuocGiao || cacMon.length,
        phanTramHTTB,
        phanTramHTDT,
        phanTramTiTrong,
        diemSucKhoe,
        chiTietMon,
      };
    });

    // Thứ hạng độc lập theo cột DT QĐ và % HT TB để gắn pill TOP/BOTTOM co giãn
    const byDT = [...enriched].sort((a, b) =>
      Math.abs(b.dtQD - a.dtQD) > 0.001
        ? b.dtQD - a.dtQD
        : b.soMonDat !== a.soMonDat
        ? b.soMonDat - a.soMonDat
        : a.hoTen.localeCompare(b.hoTen, 'vi')
    );
    const rankDTMap = new Map();
    byDT.forEach((r, i) => rankDTMap.set(r.maKey, i + 1));

    const byPTTB = [...enriched].sort((a, b) =>
      Math.abs(b.phanTramHTTB - a.phanTramHTTB) > 0.001
        ? b.phanTramHTTB - a.phanTramHTTB
        : b.soMonDat !== a.soMonDat
        ? b.soMonDat - a.soMonDat
        : a.hoTen.localeCompare(b.hoTen, 'vi')
    );
    const rankPTTBMap = new Map();
    byPTTB.forEach((r, i) => rankPTTBMap.set(r.maKey, i + 1));

    const sorted = [...enriched].sort((a, b) => {
      if (sortBy === 'name_az') return a.hoTen.localeCompare(b.hoTen, 'vi');
      if (sortBy === 'mon_desc') return b.soMonDat - a.soMonDat || b.dtQD - a.dtQD;
      if (sortBy === 'pttb_desc') return b.phanTramHTTB - a.phanTramHTTB || b.dtQD - a.dtQD;
      if (sortBy === 'gio_desc') return b.gioCongTaiST - a.gioCongTaiST || b.dtQD - a.dtQD;
      if (sortBy === 'health_desc') return b.diemSucKhoe - a.diemSucKhoe || b.dtQD - a.dtQD;
      return Math.abs(b.dtQD - a.dtQD) > 0.001
        ? b.dtQD - a.dtQD
        : b.soMonDat !== a.soMonDat
        ? b.soMonDat - a.soMonDat
        : a.hoTen.localeCompare(b.hoTen, 'vi');
    });

    const quota = getTopBottomQuota(sorted.length);
    const finalRows = sorted.map((r, idx) => {
      const hang = idx + 1;
      const fromBottom = sorted.length - 1 - idx;
      const isTop = quota.topCount > 0 && hang <= quota.topCount;
      const isBottom = !isTop && quota.bottomCount > 0 && fromBottom < quota.bottomCount;
      return {
        ...r,
        hang,
        fromBottom,
        isTop,
        isBottom,
        medalText: getMedalOrRank(hang, quota.topCount),
        badgeDT: getColumnBadge(rankDTMap.get(r.maKey), sorted.length),
        badgePTTB: !realtime && r.tongMonGiao > 0 ? getColumnBadge(rankPTTBMap.get(r.maKey), sorted.length) : null,
      };
    });

    return {
      rows: finalRows,
      quota,
      totalStaff: finalRows.length,
      soMonThang: cacMon.length,
      targetSieuThi,
      targetMoiNV,
      tongDTQD,
      tongSL: finalRows.reduce((s, r) => s + r.soLuong, 0),
      tongVay: finalRows.reduce((s, r) => s + r.dtVay, 0),
      tongGioST: finalRows.reduce((s, r) => s + r.gioCongTaiST, 0),
      tongGioHT: finalRows.reduce((s, r) => s + r.gioCongHoTro, 0),
      tbHT: finalRows.length ? finalRows.reduce((s, r) => s + r.phanTramHTTB, 0) / finalRows.length : 0,
    };
  }

  function computeSubjectEmployeeBreakdown(subjectRow, duLieu, caiDat, { realtime = false } = {}) {
    if (!subjectRow) return null;
    const rk = computeEmployeeRanking(duLieu, caiDat, { realtime, sortBy: 'dt_desc' });
    const filterWords = Array.isArray(caiDat?.danhSachCumTuLocBo) ? caiDat.danhSachCumTuLocBo : [];
    const stripMonthPrefix = (s) =>
      String(s || '')
        .replace(/^[★⭐+\s]+/, '')
        .replace(/^t\d{1,2}\s*[-–—:.\s]+/i, '')
        .replace(/\s*\((?:DT|SL)\)\s*$/i, '')
        .trim();

    const goc = String(subjectRow.tenNganhHangGoc || subjectRow.tenNganhHang || '').trim();
    const ten = String(subjectRow.tenNganhHang || stripFilterPhrases(goc, filterWords) || goc).trim();
    const khoaMon = normalizeKey(goc || ten);
    const subjKey = normalizeSubjectKey(goc || ten);

    const bangTDNV = (realtime ? duLieu?.thiDuaNhanVienRealtime : duLieu?.thiDuaNhanVien) || {};
    const bangEntries = Object.entries(bangTDNV).map(([rawK, val]) => ({
      rawK,
      kFull: normalizeKey(rawK),
      kClean: normalizeKey(stripMonthPrefix(rawK)),
      kSubj: normalizeSubjectKey(rawK),
      kLoc: normalizeKey(stripFilterPhrases(rawK, filterWords)),
      val,
    }));

    const cands = new Set(
      [
        khoaMon,
        normalizeKey(ten),
        subjKey,
        normalizeKey(stripMonthPrefix(goc)),
        normalizeKey(stripMonthPrefix(ten)),
        normalizeKey(stripFilterPhrases(goc, filterWords)),
        normalizeKey(stripMonthPrefix(stripFilterPhrases(goc, filterWords))),
      ].filter(Boolean)
    );

    let mapMon = null;
    for (const e of bangEntries) {
      if (cands.has(e.kFull) || cands.has(e.kClean) || cands.has(e.kSubj) || cands.has(e.kLoc)) {
        mapMon = e.val;
        break;
      }
    }
    if (!mapMon) {
      for (const e of bangEntries) {
        const ek = e.kClean || e.kFull;
        if (!ek || ek.length < 6) continue;
        for (const ck of cands) {
          if (ck.length >= 6 && (ek.includes(ck) || ck.includes(ek))) {
            mapMon = e.val;
            break;
          }
        }
        if (mapMon) break;
      }
    }
    if (!mapMon) {
      const tok = (s) =>
        String(s || '')
          .normalize('NFD')
          .replace(/[\u0300-\u036f]/g, '')
          .replace(/[đĐ]/g, 'D')
          .toUpperCase()
          .replace(/^T\s*\d{1,2}\s*[-–—−]+\s*/, '')
          .replace(/[^A-Z0-9]+/g, ' ')
          .trim()
          .split(' ')
          .filter((w) => w.length >= 2);
      const BRAND_Q = new Set(['SAMSUNG', 'TCL', 'OPPO', 'VIVO', 'REALME', 'HOME', 'CREDIT', 'NCC', 'ANDROID', 'APPLE', 'IPHONE', 'IPAD', 'MACBOOK']);
      const targetTokens = new Set(tok(ten || goc));
      if (targetTokens.size >= 2) {
        const hits = [];
        for (const e of bangEntries) {
          const candTokens = new Set(tok(e.rawK));
          if (candTokens.size < 2) continue;
          if ([...BRAND_Q].some((b) => candTokens.has(b) !== targetTokens.has(b))) continue;
          const candInTarget = candTokens.size >= 3 && [...candTokens].every((t) => targetTokens.has(t));
          const targetInCand = targetTokens.size >= 3 && [...targetTokens].every((t) => candTokens.has(t));
          const shared = [...candTokens].filter((t) => targetTokens.has(t)).length;
          const union = new Set([...candTokens, ...targetTokens]).size;
          const jaccard = union > 0 ? shared / union : 0;
          if (candInTarget || targetInCand || (shared >= 2 && jaccard >= 0.45)) {
            hits.push({ val: e.val, score: (candInTarget || targetInCand ? 10 : 0) + shared + jaccard });
          }
        }
        if (hits.length === 1) mapMon = hits[0].val;
        else if (hits.length > 1) {
          hits.sort((a, b) => b.score - a.score);
          if (hits[0].score > hits[1].score + 0.01) mapMon = hits[0].val;
        }
      }
    }

    const chiaTargetMap =
      caiDat?.chiaTargetNganhHang && typeof caiDat.chiaTargetNganhHang === 'object' ? caiDat.chiaTargetNganhHang : {};
    let assignedSet = null;
    for (const [k, list] of Object.entries(chiaTargetMap)) {
      const s = new Set((Array.isArray(list) ? list : []).map(normalizeMaNV).filter(Boolean));
      if (!s.size) continue;
      const k1 = normalizeKey(k);
      const k2 = normalizeKey(stripMonthPrefix(k));
      const k3 = normalizeSubjectKey(k);
      if (cands.has(k1) || cands.has(k2) || cands.has(k3)) {
        assignedSet = s;
        break;
      }
    }

    const readVal = (nv) => {
      if (!mapMon || typeof mapMon !== 'object') return 0;
      let raw = mapMon[nv.maNV] ?? mapMon[nv.maKey] ?? mapMon[nv.maKey.toLowerCase()];
      if (raw === undefined) {
        const foundK = Object.keys(mapMon).find((k) => !k.startsWith('__') && normalizeMaNV(k) === nv.maKey);
        if (foundK) raw = mapMon[foundK];
      }
      if (raw && typeof raw === 'object') return num(raw.thucHien ?? raw.value ?? raw.val);
      return num(raw);
    };

    const targetST = num(subjectRow.target);
    const thucHienST = num(subjectRow.thucHien);
    const totalStaff = rk.rows.length;
    const soNguoiChia = assignedSet ? assignedSet.size : totalStaff;
    const targetMoiNV = soNguoiChia > 0 && targetST > 0.0001 ? targetST / soNguoiChia : 0;

    const rawRows = rk.rows.map((nv) => {
      const duocGiao = !assignedSet || assignedSet.has(nv.maKey);
      const thucHien = readVal(nv);
      const targetCaNhan = duocGiao ? targetMoiNV : 0;
      const chenhLech = thucHien - targetCaNhan;
      const conThieu = Math.max(0, targetCaNhan - thucHien);
      const phanTramHT = targetCaNhan > 0.0001 ? (thucHien / targetCaNhan) * 100 : 0;
      return {
        maNV: nv.maNV,
        maKey: nv.maKey,
        hoTen: nv.hoTen,
        dtQDNV: nv.dtQD,
        duocGiao,
        thucHien,
        targetCaNhan,
        chenhLech,
        conThieu,
        phanTramHT,
        daDat: duocGiao && targetCaNhan > 0.0001 && phanTramHT >= 99.995,
      };
    });

    const tongThucHienNV = rawRows.reduce((s, r) => s + (r.thucHien > 0 ? r.thucHien : 0), 0);
    const mauSoDongGop = thucHienST > 0.0001 ? thucHienST : tongThucHienNV;

    rawRows.sort((a, b) => {
      if (Math.abs(b.thucHien - a.thucHien) > 0.0001) return b.thucHien - a.thucHien;
      if (Math.abs(b.phanTramHT - a.phanTramHT) > 0.01) return b.phanTramHT - a.phanTramHT;
      return a.hoTen.localeCompare(b.hoTen, 'vi');
    });

    const quota = getTopBottomQuota(rawRows.length);
    const rows = rawRows.map((r, idx) => {
      const hang = idx + 1;
      const fromBottom = rawRows.length - 1 - idx;
      const isTop = quota.topCount > 0 && hang <= quota.topCount && r.thucHien > 0.0001;
      const isBottom = !isTop && quota.bottomCount > 0 && fromBottom < quota.bottomCount && mauSoDongGop > 0.0001;
      const tyTrongDongGop = mauSoDongGop > 0.0001 ? (r.thucHien / mauSoDongGop) * 100 : 0;
      return {
        ...r,
        hang,
        fromBottom,
        isTop,
        isBottom,
        medalText: getMedalOrRank(hang, quota.topCount),
        tyTrongDongGop,
      };
    });

    return {
      subject: subjectRow,
      tenMon: ten,
      tenMonGoc: goc || ten,
      khoaMon,
      loaiChiTieu: subjectRow.loaiChiTieu === 'SL' ? 'SL' : 'DT',
      isStarred: Boolean(subjectRow.isStarred),
      thucHienST,
      targetST,
      phanTramST: num(subjectRow.phanTramHT) || (targetST > 0.0001 ? (thucHienST / targetST) * 100 : 0),
      phanTramDuBaoST: num(subjectRow.phanTramDuBao),
      soNguoiChia,
      targetMoiNV,
      tongThucHienNV,
      soNVDat: rows.filter((r) => r.daDat).length,
      totalStaff: rows.length,
      rows,
    };
  }

  function computeTeamHealthReport(monthDays, activeDate, duLieu, caiDat) {
    const rankHealth = computeEmployeeRanking(duLieu, caiDat, { realtime: false, sortBy: 'health_desc' });
    const dayKeys = Object.keys(monthDays || {})
      .filter((d) => d <= activeDate)
      .sort((a, b) => b.localeCompare(a)); // Mới nhất -> cũ nhất

    // Tính chuỗi ngày yếu liên tiếp (< 75 điểm) cho từng NV
    const streakByMa = new Map();
    if (dayKeys.length > 0) {
      const perDayScores = dayKeys.map((d) => {
        const dl = monthDays[d] || {};
        const rk = computeEmployeeRanking(dl, caiDat, { realtime: false });
        const m = new Map();
        rk.rows.forEach((r) => m.set(r.maKey, r.diemSucKhoe));
        return m;
      });
      for (const nv of rankHealth.rows) {
        let streak = 0;
        for (const dayMap of perDayScores) {
          const sc = dayMap.get(nv.maKey);
          if (sc !== undefined && sc > 0.01 && sc < 75) {
            streak++;
          } else {
            break;
          }
        }
        streakByMa.set(nv.maKey, streak);
      }
    }

    const list = rankHealth.rows.map((r) => {
      const muc = r.diemSucKhoe >= 95 ? 'KHỎE' : r.diemSucKhoe >= 75 ? 'TRUNG BÌNH' : 'YẾU';
      const soNgayYeuLienTiep = streakByMa.get(r.maKey) || (muc === 'YẾU' ? 1 : 0);
      return {
        ...r,
        mucSucKhoe: muc,
        soNgayYeuLienTiep,
      };
    });

    const weakAlerts = list
      .filter((r) => r.mucSucKhoe === 'YẾU' || r.soNgayYeuLienTiep >= 2)
      .sort((a, b) => b.soNgayYeuLienTiep - a.soNgayYeuLienTiep || a.diemSucKhoe - b.diemSucKhoe)
      .slice(0, 5);

    return {
      rows: list,
      quota: rankHealth.quota,
      khoeCount: list.filter((x) => x.mucSucKhoe === 'KHỎE').length,
      tbCount: list.filter((x) => x.mucSucKhoe === 'TRUNG BÌNH').length,
      yeuCount: list.filter((x) => x.mucSucKhoe === 'YẾU').length,
      tbDiemDoiNgu: list.length ? list.reduce((s, x) => s + x.diemSucKhoe, 0) / list.length : 0,
      weakAlerts,
    };
  }

  /* ==================== 4. EVENT NHÂN VIÊN KHOẢNG NGÀY ==================== */

  function computeEventRanking(eventDef, monthDays, caiDat, activeDate) {
    if (!eventDef) return null;
    const bd = String(eventDef.ngayBatDau || activeDate);
    const kt = String(eventDef.ngayKetThuc || activeDate);
    const dsQuanLy = Array.isArray(caiDat?.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];
    const targetChung = num(eventDef.targetDoanhThuNV);
    const targetRiengMap = eventDef.targetTheoNhanVien && typeof eventDef.targetTheoNhanVien === 'object'
      ? eventDef.targetTheoNhanVien
      : {};

    const validDates = Object.keys(monthDays || {})
      .filter((d) => d >= bd && d <= kt)
      .sort();

    const nvTotals = new Map();
    for (const nv of dsQuanLy) {
      const k = normalizeMaNV(nv.maNV);
      if (!k) continue;
      nvTotals.set(k, {
        maKey: k,
        maNV: String(nv.maNV || k),
        hoTen: String(nv.hoTen || k),
        tongDT: 0,
        tongSL: 0,
        soNgayCoSo: 0,
        target: num(targetRiengMap[nv.maNV] ?? targetRiengMap[k]) > 0
          ? num(targetRiengMap[nv.maNV] ?? targetRiengMap[k])
          : targetChung,
      });
    }

    let soNgayCoSoST = 0;
    for (const d of validDates) {
      const dl = monthDays[d] || {};
      const rtList = Array.isArray(dl.doanhThuNhanVienRealtime) ? dl.doanhThuNhanVienRealtime : [];
      if (rtList.length > 0) soNgayCoSoST++;
      for (const rec of rtList) {
        const k = normalizeMaNV(rec.maNV);
        if (!k) continue;
        const cur = nvTotals.get(k) || {
          maKey: k,
          maNV: String(rec.maNV || k),
          hoTen: String(rec.hoTen || k),
          tongDT: 0,
          tongSL: 0,
          soNgayCoSo: 0,
          target: targetChung,
        };
        const v = num(rec.doanhThuQD);
        cur.tongDT += v;
        cur.tongSL += num(rec.soLuong);
        if (Math.abs(v) > 0.0001) cur.soNgayCoSo++;
        nvTotals.set(k, cur);
      }
    }

    const todayMs = Date.parse(`${activeDate}T00:00:00Z`) || Date.now();
    const endMs = Date.parse(`${kt}T00:00:00Z`) || todayMs;
    const startMs = Date.parse(`${bd}T00:00:00Z`) || todayMs;
    const tongSoNgay = Math.max(1, Math.round((endMs - startMs) / 86400000) + 1);
    const soNgayConLai = Math.max(0, Math.round((endMs - todayMs) / 86400000));

    const sorted = Array.from(nvTotals.values()).sort((a, b) =>
      Math.abs(b.tongDT - a.tongDT) > 0.001 ? b.tongDT - a.tongDT : a.hoTen.localeCompare(b.hoTen, 'vi')
    );
    const quota = getTopBottomQuota(sorted.length);
    const tongDTST = sorted.reduce((s, r) => s + r.tongDT, 0);
    const tongTarget = num(eventDef.targetTongEvent) > 0
      ? num(eventDef.targetTongEvent)
      : sorted.reduce((s, r) => s + r.target, 0);

    const rows = sorted.map((r, idx) => {
      const hang = idx + 1;
      const fromBottom = sorted.length - 1 - idx;
      const isTop = quota.topCount > 0 && hang <= quota.topCount && Math.abs(r.tongDT) > 0.0001;
      const isBottom = !isTop && quota.bottomCount > 0 && fromBottom < quota.bottomCount && tongDTST > 0.0001;
      const pt = r.target > 0.0001 ? (r.tongDT / r.target) * 100 : 0;
      const conThieu = Math.max(0, r.target - r.tongDT);
      return {
        ...r,
        hang,
        isTop,
        isBottom,
        medalText: getMedalOrRank(hang, quota.topCount),
        phanTramHT: pt,
        conThieu,
        canMoiNgay: soNgayConLai > 0 && conThieu > 0 ? conThieu / soNgayConLai : 0,
      };
    });

    return {
      event: eventDef,
      rows,
      quota,
      tongDT: tongDTST,
      tongTarget,
      phanTramTong: tongTarget > 0.0001 ? (tongDTST / tongTarget) * 100 : 0,
      soDat: rows.filter((r) => r.target > 0.0001 && r.phanTramHT >= 99.995).length,
      soNgayCoSoST,
      tongSoNgay,
      soNgayConLai,
    };
  }

  /* ==================== 5. VĂN BẢN BÁO CÁO ĐẦU CA / CUỐI CA ==================== */

  function buildShiftReportText(duLieu, caiDat, ngayYmd, shiftType = 'dau_ca') {
    const [y, m, d] = String(ngayYmd || '').split('-');
    const ngayStr = d && m && y ? `${d}/${m}/${y}` : ngayYmd;
    const lkOv = computeRevenueOverview(duLieu, caiDat, ngayYmd, { realtime: false });
    const rtOv = computeRevenueOverview(duLieu, caiDat, ngayYmd, { realtime: true });
    const tdLK = computeCompetitionBoard(duLieu, caiDat, ngayYmd, { realtime: false });
    const tdRT = computeCompetitionBoard(duLieu, caiDat, ngayYmd, { realtime: true });

    const nhomTot = tdLK.rows.filter((r) => r.target > 0 && r.thucHien > 0).slice(0, 6);
    const nhomKem = [...tdLK.rows]
      .filter((r) => r.target > 0 && !r.daDatDuBao)
      .sort((a, b) => a.phanTramDuBao - b.phanTramDuBao)
      .slice(0, 6);

    if (shiftType === 'cuoi_ca') {
      const rkRT = computeEmployeeRanking(duLieu, caiDat, { realtime: true });
      const useRK = rkRT.tongDTQD > 0.01 ? rkRT : computeEmployeeRanking(duLieu, caiDat, { realtime: false });
      const bottomList = [...useRK.rows].slice(-Math.min(5, useRK.rows.length)).reverse();
      return [
        `📊 BÁO CÁO KINH DOANH CUỐI CA NGÀY ${ngayStr}`,
        '━━━━━━━━━━━━━━━━━━',
        '1. ⚡ DOANH THU REALTIME TRONG NGÀY',
        `• DT quy đổi ngày: ${fmtNum(rtOv.dtQD)} / Target ngày: ${fmtNum(rtOv.targetQD)} (${fmtPct(rtOv.ptHTQD)})`,
        `• Trả góp: ${fmtPct(rtOv.phanTramTraGop)} · Khách: ${fmtNum(rtOv.luotKhach, 0)} · Bill: ${fmtNum(rtOv.soBill, 0)}`,
        `• Lũy kế tháng: ${fmtNum(lkOv.dtQD)} / ${fmtNum(lkOv.targetQD)} (Dự kiến ${fmtPct(lkOv.ptDuKienQD)})`,
        '━━━━━━━━━━━━━━━━━━',
        `2. 🎯 THI ĐUA REALTIME (Đạt ${tdRT.soMonDat}/${tdRT.tongMonCoTarget} môn)`,
        ...(tdRT.rows.slice(0, 8).map((r) => `• ${r.tenNganhHang}: ${fmtNum(r.thucHien)}/${fmtNum(r.target)} (${fmtPct(r.phanTramHT)})`) || ['• Chưa có số liệu Realtime']),
        '━━━━━━━━━━━━━━━━━━',
        '3. 📌 NHÂN SỰ CẦN ĐẨY SỐ CA TIẾP THEO',
        ...(bottomList.length
          ? bottomList.map((nv, i) => `• ${i + 1}. ${nv.hoTen}: ${fmtNum(nv.dtQD)} QĐ · ${fmtNum(nv.soLuong, 0)} SL`)
          : ['• Chưa có dữ liệu']),
      ].join('\n');
    }

    const rkLK = computeEmployeeRanking(duLieu, caiDat, { realtime: false });
    const medals = ['🥇 TOP 1', '🥈 TOP 2', '🥉 TOP 3', '🏅 TOP 4', '🏅 TOP 5'];
    const top5 = rkLK.rows.slice(0, Math.min(5, rkLK.rows.length));

    return [
      `📊 BÁO CÁO KINH DOANH NGÀY ${ngayStr}`,
      '━━━━━━━━━━━━━━━━━━',
      '1. 💰 TÌNH HÌNH DOANH THU LŨY KẾ',
      `• DT quy đổi: ${fmtNum(lkOv.dtQD)} / Target: ${fmtNum(lkOv.targetQD)}`,
      `• Dự kiến cuối tháng: ${fmtNum(lkOv.duKienQD)} (${fmtPct(lkOv.ptDuKienQD)} Target)`,
      `• Trả góp: ${fmtPct(lkOv.phanTramTraGop)} · Khách: ${fmtNum(lkOv.luotKhach, 0)} · Bill: ${fmtNum(lkOv.soBill, 0)}`,
      '━━━━━━━━━━━━━━━━━━',
      '2. 🔥 NHÓM HÀNG BÁN TỐT',
      ...(nhomTot.length
        ? nhomTot.map((r) => `• ${r.tenNganhHang}: ${fmtNum(r.thucHien)}/${fmtNum(r.target)} (DK ${fmtPct(r.phanTramDuBao)})`)
        : ['• Chưa có nhóm hàng có số bán']),
      '━━━━━━━━━━━━━━━━━━',
      '3. ⚠️ NHÓM HÀNG CẦN TĂNG TỐC (Dưới Target)',
      ...(nhomKem.length
        ? nhomKem.map((r) => `• ${r.tenNganhHang}: thiếu ${fmtNum(r.conThieu)} (DK ${fmtPct(r.phanTramDuBao)})`)
        : ['• Tất cả nhóm có target đều đã đạt']),
      '━━━━━━━━━━━━━━━━━━',
      '4. 🏆 NHÂN VIÊN DẪN ĐẦU DOANH THU',
      ...(top5.length
        ? top5.map((nv, i) => `${medals[i]}: ${nv.hoTen} – ${fmtNum(nv.dtQD)} QĐ · ${fmtNum(nv.soLuong, 0)} SL`)
        : ['• Chưa có dữ liệu']),
      '━━━━━━━━━━━━━━━━━━',
      '🔥 MỤC TIÊU: TĂNG TỐC DOANH THU – ĐẨY MẠNH NHÓM HÀNG – HOÀN THÀNH 100% TARGET!',
    ].join('\n');
  }

  /* ==================== 6. GỘP KẾT QUẢ QUÉT OCR GEMINI & TSV EXCEL ==================== */

  function mergeOcrJsonIntoSections(existingDuLieu, ocr, defaultMode = 'luy_ke') {
    const isRT = ocr?.cheDoAnh === 'realtime' || (!ocr?.cheDoAnh && defaultMode === 'realtime');
    const sections = {};
    const summaryTags = [];

    if (ocr?.capNhatLuc) sections.capNhatLuc = String(ocr.capNhatLuc);
    if (ocr?.thongTinDonVi) sections.thongTinDonVi = String(ocr.thongTinDonVi);

    // 1. Doanh thu hợp nhất
    const dt = ocr?.doanhThu;
    if (dt && (num(dt.doanhThuQuyDoi) > 0 || num(dt.targetQuyDoi) > 0 || num(dt.doanhThuThuc) > 0)) {
      const key = isRT ? 'doanhThuRealtime' : 'doanhThu';
      sections[key] = {
        ...((existingDuLieu && existingDuLieu[key]) || {}),
        doanhThuThuc: num(dt.doanhThuThuc) || num(existingDuLieu?.[key]?.doanhThuThuc),
        targetThuc: num(dt.targetThuc) || num(existingDuLieu?.[key]?.targetThuc),
        duKienThuc: num(dt.duKienThuc),
        phanTramHTThuc: num(dt.phanTramHTThuc),
        doanhThuQuyDoi: num(dt.doanhThuQuyDoi),
        targetQuyDoi: num(dt.targetQuyDoi) || num(existingDuLieu?.[key]?.targetQuyDoi),
        duKienQuyDoi: num(dt.duKienQuyDoi),
        phanTramHTQuyDoi: num(dt.phanTramHTQuyDoi),
        phanTramTraGop: num(dt.phanTramTraGop),
        luotKhach: num(dt.luotKhach),
        soBill: num(dt.soBill),
        phanTramPVTC: num(dt.phanTramPVTC),
        tangGiamCungKy: num(dt.tangGiamCungKy),
        coTangGiam: Boolean(dt.coTangGiam),
        tb3Thang: num(dt.tb3Thang),
        soNgayDaQua: num(dt.soNgayDaQua),
        tongSoNgay: num(dt.tongSoNgay),
        phanTramTienDoThang: num(dt.phanTramTienDoThang),
      };
      summaryTags.push(`Doanh thu ${isRT ? 'Realtime' : 'Lũy kế'}: ${fmtNum(dt.doanhThuQuyDoi)} QĐ`);
    }

    // 2. Bảng thi đua siêu thị
    if (Array.isArray(ocr?.nganhHang) && ocr.nganhHang.some((x) => String(x?.ten || '').trim())) {
      const key = isRT ? 'danhSachThiDuaRealtime' : 'danhSachThiDua';
      const list = ocr.nganhHang
        .filter((x) => String(x?.ten || '').trim())
        .map((x, i) => ({
          id: `ocr-${Date.now()}-${i}`,
          tenNganhHangGoc: String(x.ten).trim(),
          tenNganhHang: String(x.ten).trim(),
          loaiChiTieu: String(x.loai || '').toUpperCase().includes('SL') ? 'SL' : 'DT',
          thucHien: num(x.thucHien),
          target: num(x.target),
          targetGoc: num(x.target),
          phanTramHTGoc: num(x.phanTramHT),
          duKienGoc: num(x.duKien),
          phanTramDuBaoGoc: num(x.phanTramDuKien),
        }));
      sections[key] = list;
      summaryTags.push(`Thi đua ${isRT ? 'Realtime' : 'Lũy kế'}: ${list.length} môn`);
    }

    // 3. Doanh thu nhân viên & Giờ công
    const nvArr = Array.isArray(ocr?.nhanVien) ? ocr.nhanVien.filter((x) => normalizeMaNV(x?.maNV)) : [];
    const gioArr = Array.isArray(ocr?.gioCongNhanVien) ? ocr.gioCongNhanVien.filter((x) => normalizeMaNV(x?.maNV)) : [];
    if (nvArr.length > 0 || gioArr.length > 0) {
      const key = isRT ? 'doanhThuNhanVienRealtime' : 'doanhThuNhanVien';
      const prevList = Array.isArray(existingDuLieu?.[key]) ? existingDuLieu[key] : [];
      const map = new Map();
      for (const p of prevList) {
        const k = normalizeMaNV(p?.maNV);
        if (k) map.set(k, { ...p });
      }
      for (const r of nvArr) {
        const k = normalizeMaNV(r.maNV);
        const prev = map.get(k) || {};
        map.set(k, {
          ...prev,
          maNV: k,
          hoTen: String(r.hoTen || prev.hoTen || k).trim(),
          soLuong: num(r.soLuong),
          doanhThuQD: num(r.doanhThuQD),
          dtQDKhoanVay: num(r.dtKhoanVay),
          phanTramTiTrong: num(r.phanTramTiTrong),
          gioCong: num(r.gioCongTaiST) || num(prev.gioCong),
          gioCongHoTro: num(r.gioCongHoTro) || num(prev.gioCongHoTro),
        });
      }
      for (const g of gioArr) {
        const k = normalizeMaNV(g.maNV);
        const prev = map.get(k) || { maNV: k, hoTen: String(g.hoTen || k).trim(), doanhThuQD: 0, soLuong: 0 };
        prev.gioCong = num(g.gioCongTaiST);
        prev.gioCongHoTro = num(g.gioCongHoTro);
        map.set(k, prev);
      }
      sections[key] = Array.from(map.values());
      summaryTags.push(`Nhân viên ${isRT ? 'Realtime' : 'Lũy kế'}: ${map.size} NV`);
    }

    // 4. Ma trận thi đua nhân viên
    const mt = ocr?.maTranThiDuaNV;
    if (mt && Array.isArray(mt.cot) && mt.cot.length > 0 && Array.isArray(mt.hang) && mt.hang.length > 0) {
      const key = isRT ? 'thiDuaNhanVienRealtime' : 'thiDuaNhanVien';
      const matOut = existingDuLieu?.[key] && typeof existingDuLieu[key] === 'object' ? { ...existingDuLieu[key] } : {};
      mt.cot.forEach((colName, cIdx) => {
        const kMon = normalizeKey(colName);
        if (!kMon) return;
        const monMap = matOut[kMon] ? { ...matOut[kMon] } : {};
        for (const row of mt.hang) {
          const ma = normalizeMaNV(row?.[0]);
          const vals = Array.isArray(row?.[2]) ? row[2] : [];
          if (ma && cIdx < vals.length) {
            monMap[ma] = num(vals[cIdx]);
          }
        }
        matOut[kMon] = monMap;
      });
      sections[key] = matOut;
      summaryTags.push(`Ma trận Thi đua NV: ${mt.cot.length} môn × ${mt.hang.length} NV`);
    }

    return { isRealtime: isRT, sections, summaryTags };
  }

  function parsePastedTsv(tsvText, type = 'thi_dua') {
    const lines = String(tsvText || '')
      .split(/\r?\n/)
      .map((l) => l.trim())
      .filter(Boolean);
    if (!lines.length) return [];

    if (type === 'nhan_vien') {
      const out = [];
      for (const line of lines) {
        const cells = line.split(/\t|\s{2,}|\|/).map((c) => c.trim());
        if (cells.length < 2) continue;
        if (/^(stt|hạng|nhân viên|mã nv)/i.test(cells[0])) continue;
        // Hỗ trợ: "24939 | Phan Hoàng Sơn | 185.5 | 18" hoặc "Phan Hoàng Sơn - 24939 \t 18 \t 185.5"
        let maNV = '';
        let hoTen = '';
        let nums = [];
        for (const c of cells) {
          const mId = c.match(/(?:id\s*:?\s*)?(\d{4,10})/i);
          if (!maNV && mId && c.replace(/\D/g, '') === mId[1]) {
            maNV = mId[1];
          } else if (!hoTen && /[a-zA-ZÀ-ỹ]/.test(c)) {
            const inlineId = c.match(/^(.*?)[-\s(]+(\d{4,10})\)?$/);
            if (inlineId && !maNV) {
              hoTen = inlineId[1].trim();
              maNV = inlineId[2];
            } else {
              hoTen = c;
            }
          } else {
            nums.push(num(c));
          }
        }
        if (!maNV && !hoTen) continue;
        if (!maNV) maNV = normalizeKey(hoTen).slice(0, 10).toUpperCase();
        out.push({
          maNV,
          hoTen: hoTen || maNV,
          doanhThuQD: nums.length >= 2 ? Math.max(nums[0], nums[1]) : (nums[0] || 0),
          soLuong: nums.length >= 2 ? Math.min(nums[0], nums[1]) : 0,
          gioCong: nums[2] || 0,
        });
      }
      return out;
    }

    // Mặc định: Bảng thi đua ngành hàng (Tên môn | Thực hiện | Target | [Loại DT/SL])
    const subjects = [];
    lines.forEach((line, idx) => {
      const cells = line.split(/\t|\|/).map((c) => c.trim()).filter(Boolean);
      if (cells.length < 2) return;
      if (/^(chương trình|ngành hàng|stt|môn thi đua)/i.test(cells[0])) return;
      const rawName = cells[0];
      const loai = /\(SL\)|\bSL\b/i.test(rawName) || /^SL$/i.test(cells[3] || '') ? 'SL' : 'DT';
      const cleanName = rawName.replace(/\((?:DT|SL)\)/gi, '').trim();
      const thucHien = num(cells[1]);
      const target = num(cells[2]);
      subjects.push({
        id: `tsv-${Date.now()}-${idx}`,
        tenNganhHangGoc: cleanName,
        tenNganhHang: cleanName,
        loaiChiTieu: loai,
        thucHien,
        target,
        targetGoc: target,
      });
    });
    return subjects;
  }

  /* ==================== 7. THI ĐUA TỈNH (VTB) & LỌC TỒN KHO EXCEL ==================== */

  function parseProvinceExcelRows(sheetJson) {
    if (!Array.isArray(sheetJson) || sheetJson.length < 2) return { stores: [], headers: [] };
    // Tìm dòng tiêu đề có chứa "Siêu thị" / "Đơn vị" / "Mã ST"
    let headerIdx = 0;
    for (let i = 0; i < Math.min(10, sheetJson.length); i++) {
      const rowStr = (sheetJson[i] || []).join(' ').toLowerCase();
      if (rowStr.includes('siêu thị') || rowStr.includes('đơn vị') || rowStr.includes('tên st')) {
        headerIdx = i;
        break;
      }
    }
    const headers = (sheetJson[headerIdx] || []).map((h) => String(h || '').trim());
    const nameCol = Math.max(
      0,
      headers.findIndex((h) => /siêu thị|đơn vị|tên st|cửa hàng/i.test(h))
    );
    const dtCol = headers.findIndex((h) => /doanh thu|dt qđ|thực hiện/i.test(h));
    const tgCol = headers.findIndex((h) => /target|mục tiêu/i.test(h));
    const pctCol = headers.findIndex((h) => /%\s*ht|%\s*hoàn thành|%\s*dự kiến|tỷ lệ/i.test(h));

    const stores = [];
    for (let r = headerIdx + 1; r < sheetJson.length; r++) {
      const row = sheetJson[r];
      if (!Array.isArray(row)) continue;
      const tenST = String(row[nameCol] || '').trim();
      if (!tenST || /^(tổng|trung bình|stt)/i.test(tenST)) continue;
      const dt = dtCol >= 0 ? num(row[dtCol]) : num(row[nameCol + 1]);
      const tg = tgCol >= 0 ? num(row[tgCol]) : num(row[nameCol + 2]);
      let pct = pctCol >= 0 ? num(row[pctCol]) : (tg > 0 ? (dt / tg) * 100 : 0);
      if (pct > 0 && pct <= 2.5 && tg > 0 && Math.abs(dt / tg - pct) < 0.05) {
        pct *= 100; // Cột dạng 0.95 -> 95%
      }
      stores.push({ tenSieuThi: tenST, thucHien: dt, target: tg, phanTramHT: pct });
    }

    stores.sort((a, b) => b.phanTramHT - a.phanTramHT || b.thucHien - a.thucHien);
    const top35Cutoff = Math.max(1, Math.ceil(stores.length * 0.35));
    const bottomCutoff = Math.max(top35Cutoff + 1, stores.length - Math.max(1, Math.floor(stores.length * 0.25)) + 1);
    return {
      headers,
      top35Count: top35Cutoff,
      stores: stores.map((s, idx) => {
        const hang = idx + 1;
        const nhom = hang <= top35Cutoff ? 'TOP 35%' : hang >= bottomCutoff ? 'BOTTOM' : 'GIỮA';
        return { ...s, hang, nhom };
      }),
    };
  }

  /* ==================== 8. VẼ ẢNH BÁO CÁO HIGH-DPI PNG & XUẤT EXCEL ==================== */

  function roundRect(ctx, x, y, w, h, r) {
    const rad = Math.min(r, w / 2, h / 2);
    ctx.beginPath();
    ctx.moveTo(x + rad, y);
    ctx.arcTo(x + w, y, x + w, y + h, rad);
    ctx.arcTo(x + w, y + h, x, y + h, rad);
    ctx.arcTo(x, y + h, x, y, rad);
    ctx.arcTo(x, y, x + w, y, rad);
    ctx.closePath();
  }

  function drawStickerPill(ctx, x, y, text, bg, fg, fontSize = 11) {
    ctx.save();
    ctx.font = `800 ${fontSize}px system-ui, -apple-system, sans-serif`;
    const tw = ctx.measureText(text).width;
    const pw = Math.max(44, tw + 14);
    const ph = 20;
    roundRect(ctx, x, y - 14, pw, ph, 10);
    ctx.fillStyle = bg;
    ctx.fill();
    ctx.fillStyle = fg;
    ctx.fillText(text, x + (pw - tw) / 2, y);
    ctx.restore();
    return pw;
  }

  const APP_GROUP_PALETTE = {
    xanh_duong: { header: '#0D2B6B', lightBg: '#F0F7FF', bar: '#CCE0FD', text: '#0F3073' },
    vang_cam: { header: '#FFD43B', headerText: '#0F172A', lightBg: '#FFFAED', bar: '#FCE894', text: '#9E5E05' },
    xanh_la: { header: '#17784D', lightBg: '#EDFAF2', bar: '#C4EDD4', text: '#146640' },
    tim: { header: '#6D28D9', lightBg: '#F7F2FF', bar: '#DBCFFC', text: '#5C21B5' },
    do_san_ho: { header: '#B91C1C', lightBg: '#FFF5F5', bar: '#FCCCCC', text: '#991C1C' },
    xanh_ngoc: { header: '#0F766E', lightBg: '#EDFAFA', bar: '#BAEBDF', text: '#125E59' },
    xam: { header: '#475569', lightBg: '#F7FAFC', bar: '#DBE3ED', text: '#334054' },
  };

  function getExportGroupPalette(maMau) {
    return APP_GROUP_PALETTE[String(maMau || '').trim().toLowerCase()] || APP_GROUP_PALETTE.xam;
  }

  function fmtDateVNExport(ymd) {
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(ymd || '').trim());
    return m ? `${m[3]}/${m[2]}/${m[1]}` : String(ymd || '');
  }

  function wrapCanvasLines(ctx, text, maxW, maxLines = 3) {
    const words = String(text || '').trim().split(/\s+/).filter(Boolean);
    if (!words.length) return [''];
    const lines = [];
    let cur = '';
    for (const w of words) {
      const test = cur ? `${cur} ${w}` : w;
      if (ctx.measureText(test).width <= maxW || !cur) {
        cur = test;
      } else {
        lines.push(cur);
        cur = w;
        if (lines.length >= maxLines - 1) break;
      }
    }
    if (cur) {
      const usedCount = lines.join(' ').split(/\s+/).filter(Boolean).length;
      const rest = words.slice(usedCount).join(' ');
      lines.push(rest || cur);
    }
    if (lines.length > maxLines) {
      lines.length = maxLines;
    }
    const lastIdx = lines.length - 1;
    if (lastIdx >= 0 && ctx.measureText(lines[lastIdx]).width > maxW) {
      let s = lines[lastIdx];
      while (s.length > 3 && ctx.measureText(`${s}…`).width > maxW) {
        s = s.slice(0, -1);
      }
      lines[lastIdx] = `${s}…`;
    }
    return lines;
  }

  function fitTextCentered(ctx, text, cx, y, maxW, baseSize, weight = '800', minSize = 11) {
    let sz = baseSize;
    while (sz > minSize) {
      ctx.font = `${weight} ${sz}px system-ui, -apple-system, "Segoe UI", sans-serif`;
      if (ctx.measureText(text).width <= maxW) break;
      sz -= 0.5;
    }
    ctx.font = `${weight} ${sz}px system-ui, -apple-system, "Segoe UI", sans-serif`;
    ctx.textAlign = 'center';
    ctx.fillText(text, cx, y);
    ctx.textAlign = 'left';
  }

  function drawAppMetricCardCanvas(ctx, {
    x,
    y,
    w,
    h,
    label,
    mainVal,
    subVal,
    accentColor,
    headerTint,
    gradFrom = '',
    gradTo = '',
    mainColor = '#0F172A',
    isRow1 = false,
  }) {
    const isGrad = Boolean(gradFrom && gradTo);
    const headH = Math.round(h * 0.31);
    const yDiv = Math.round(y + h * 0.68);
    const yMid = Math.round(y + headH + (yDiv - (y + headH)) * 0.66);
    const ySub = Math.round(yDiv + (y + h - yDiv) * 0.64);

    ctx.save();
    roundRect(ctx, x, y, w, h, 11);
    if (isGrad) {
      const g = ctx.createLinearGradient(x, y, x + w, y + h);
      g.addColorStop(0, gradFrom);
      g.addColorStop(1, gradTo);
      ctx.fillStyle = g;
    } else {
      ctx.fillStyle = '#FFFFFF';
    }
    ctx.fill();
    ctx.clip();

    // Dải nền tiêu đề phía trên giống TheDoanhThuView
    ctx.fillStyle = isGrad ? 'rgba(255,255,255,0.14)' : headerTint;
    ctx.fillRect(x + 4, y, w - 4, headH);

    // Vạch nhấn dọc bên trái
    ctx.fillStyle = isGrad ? 'rgba(255,255,255,0.75)' : accentColor;
    ctx.fillRect(x, y, 4.5, h);

    // Tiêu đề thẻ
    ctx.fillStyle = isGrad ? '#F8FAFC' : '#334155';
    fitTextCentered(ctx, label, x + w / 2 + 2, y + Math.round(headH * 0.68), w - 16, isRow1 ? 14 : 12.5, '800', 10);

    // Con số chính lớn & đậm giống CumChiSoChinhView(coLon: true)
    ctx.fillStyle = isGrad ? '#FFFFFF' : mainColor;
    fitTextCentered(ctx, mainVal, x + w / 2 + 2, yMid, w - 16, isRow1 ? 28 : 24, '800', 15);

    // Đường kẻ ngang phân tách
    ctx.strokeStyle = isGrad ? 'rgba(255,255,255,0.28)' : '#E2E8F0';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(x + 12, yDiv);
    ctx.lineTo(x + w - 10, yDiv);
    ctx.stroke();

    // Dòng chi tiết / target phía dưới
    ctx.fillStyle = isGrad ? 'rgba(255,255,255,0.92)' : '#475569';
    fitTextCentered(ctx, subVal, x + w / 2 + 2, ySub, w - 16, isRow1 ? 13 : 12, '700', 9.5);
    ctx.restore();

    // Viền ngoài sắc nét
    ctx.save();
    roundRect(ctx, x, y, w, h, 11);
    ctx.strokeStyle = isGrad ? accentColor : '#CBD5E1';
    ctx.lineWidth = 1.1;
    ctx.stroke();
    ctx.restore();
  }

  /**
   * Cụm 7 thẻ Doanh thu "Chỉ Số Chính" giống 100% `CumChiSoChinhView(coLon: true)` trên App iOS
   * Hàng 1: 3 thẻ lớn (DT Quy đổi, % HT QĐ Dự kiến / Target Ngày, Thi đua hoàn thành)
   * Hàng 2: 4 thẻ chỉ số phụ (% Trả góp, Lượt khách & Bill/PVTC, % Quy đổi, Tăng/giảm cùng kỳ & TB3T)
   */
  function drawAppCumChiSoChinhCanvas(ctx, { x, y, w, ov, soDat, tongMon, isRT }) {
    const gap = 10;
    const row1H = 122;
    const row2H = 112;
    const w1 = (w - gap * 2) / 3;
    const w2 = (w - gap * 3) / 4;
    const y2 = y + row1H + gap;

    const tyLeTD = tongMon > 0 ? Math.round((soDat / tongMon) * 100) : 0;
    const ptHTChinh = isRT ? ov.ptHTQD : ov.ptDuKienQD;
    const subDTQD =
      ov.targetQD > 0 && ov.ptHTQD > 0
        ? `TARGET: ${fmtNum(ov.targetQD)} (${fmtPct(ov.ptHTQD)})`
        : `TARGET: ${fmtNum(ov.targetQD)}`;
    const subHTDK = isRT
      ? `DT QĐ / TARGET: ${fmtNum(ov.dtQD)} / ${fmtNum(ov.targetQD)}`
      : `DTQĐ DK: ${fmtNum(ov.duKienQD)}`;

    const dauTG = ov.tangGiamCungKy > 0 ? '+' : '';
    const tgColor = ov.tangGiamCungKy > 0 ? '#127D3B' : ov.tangGiamCungKy < 0 ? '#BA1C1C' : '#0F172A';

    // Hàng 1: 3 thẻ lớn
    drawAppMetricCardCanvas(ctx, {
      x,
      y,
      w: w1,
      h: row1H,
      label: '🎯 DT QUY ĐỔI',
      mainVal: fmtNum(ov.dtQD),
      subVal: subDTQD,
      accentColor: '#17A34A',
      headerTint: '#E8F7EE',
      gradFrom: '#17A34A',
      gradTo: '#056E47',
      isRow1: true,
    });
    drawAppMetricCardCanvas(ctx, {
      x: x + w1 + gap,
      y,
      w: w1,
      h: row1H,
      label: isRT ? '📈 % HT TARGET NGÀY' : '📈 % HT QĐ DỰ KIẾN',
      mainVal: fmtPct(ptHTChinh),
      subVal: subHTDK,
      accentColor: '#4F46E5',
      headerTint: '#EEF2FF',
      gradFrom: '#4F46E5',
      gradTo: '#3730A3',
      isRow1: true,
    });
    drawAppMetricCardCanvas(ctx, {
      x: x + (w1 + gap) * 2,
      y,
      w: w1,
      h: row1H,
      label: '🏆 THI ĐUA HOÀN THÀNH',
      mainVal: `${soDat}/${tongMon}`,
      subVal: `TỶ LỆ: ${tyLeTD}%`,
      accentColor: '#17A34A',
      headerTint: '#E8F7EE',
      mainColor: '#0F172A',
      isRow1: true,
    });

    // Hàng 2: 4 thẻ phụ
    drawAppMetricCardCanvas(ctx, {
      x,
      y: y2,
      w: w2,
      h: row2H,
      label: '💳 % TRẢ GÓP',
      mainVal: fmtPct(ov.phanTramTraGop),
      subVal: `DT: ${fmtNum(ov.doanhThuTraGop)}`,
      accentColor: '#F59E0B',
      headerTint: '#FEF6E4',
      mainColor: '#0F172A',
    });
    drawAppMetricCardCanvas(ctx, {
      x: x + w2 + gap,
      y: y2,
      w: w2,
      h: row2H,
      label: '👥 LƯỢT KHÁCH',
      mainVal: fmtNum(ov.luotKhach, 0),
      subVal: `BILL: ${fmtNum(ov.soBill, 0)} | PVTC: ${fmtPct(ov.phanTramPVTC)}`,
      accentColor: '#0284C7',
      headerTint: '#E6F4FE',
      mainColor: '#0F172A',
    });
    drawAppMetricCardCanvas(ctx, {
      x: x + (w2 + gap) * 2,
      y: y2,
      w: w2,
      h: row2H,
      label: '🔄 % QUY ĐỔI',
      mainVal: fmtPct(ov.phanTramQuyDoi),
      subVal: 'MỤC TIÊU: 50%',
      accentColor: '#EAB308',
      headerTint: '#FEFCE8',
      mainColor: '#0F172A',
    });
    drawAppMetricCardCanvas(ctx, {
      x: x + (w2 + gap) * 3,
      y: y2,
      w: w2,
      h: row2H,
      label: '📈 TĂNG/GIẢM CÙNG KỲ',
      mainVal: `${dauTG}${fmtPct(ov.tangGiamCungKy)}`,
      subVal: `TB3T: ${fmtNum(ov.tb3Thang)}`,
      accentColor: '#4F46E5',
      headerTint: '#EEF2FF',
      mainColor: tgColor,
    });

    return row1H + gap + row2H;
  }

  function formatShortEmployeeNames(rows) {
    const normKey = (s) =>
      String(s || '')
        .normalize('NFD')
        .replace(/[\u0300-\u036f]/g, '')
        .replace(/[đĐ]/g, 'd')
        .toLowerCase()
        .replace(/\s+/g, ' ')
        .trim();
    const parsed = (rows || []).map((r) => {
      const raw = String(r?.hoTen || r?.ten || r?.maNV || '').replace(/\s+/g, ' ').trim();
      const parts = raw ? raw.split(' ') : ['NV'];
      const last = parts[parts.length - 1];
      const midLast = parts.length >= 2 ? `${parts[parts.length - 2]} ${last}` : last;
      const surInitial = parts.length >= 3 ? `${parts[0].charAt(0).toUpperCase()}. ${parts.slice(1).join(' ')}` : raw;
      return { raw, last, midLast, surInitial };
    });
    const countBy = (arrVals) => {
      const m = new Map();
      for (const v of arrVals) {
        const k = normKey(v);
        m.set(k, (m.get(k) || 0) + 1);
      }
      return m;
    };
    const cLast = countBy(parsed.map((p) => p.last));
    const stage2 = parsed.map((p) => ((cLast.get(normKey(p.last)) || 0) > 1 ? p.midLast : p.last));
    const cMid = countBy(stage2);
    const stage3 = parsed.map((p, i) => {
      if ((cLast.get(normKey(p.last)) || 0) <= 1) return p.last;
      if ((cMid.get(normKey(stage2[i])) || 0) > 1) return p.surInitial;
      return p.midLast;
    });
    const cSur = countBy(stage3);
    return parsed.map((p, i) => ((cSur.get(normKey(stage3[i])) || 0) > 1 ? p.raw : stage3[i]));
  }

  function splitIntoThreeBalancedColumns(rows) {
    const list = Array.isArray(rows) ? rows : [];
    const n = list.length;
    const c1 = Math.ceil(n / 3);
    const rem = n - c1;
    const c2 = Math.ceil(rem / 2);
    return [list.slice(0, c1), list.slice(c1, c1 + c2), list.slice(c1 + c2)];
  }

  function buildCompetitionEmpRowsForCanvas(duLieu, caiDat, isRT) {
    const rawList = Array.isArray(isRT ? duLieu?.doanhThuNhanVienRealtime : duLieu?.doanhThuNhanVien)
      ? (isRT ? duLieu.doanhThuNhanVienRealtime : duLieu.doanhThuNhanVien)
      : [];
    const dsQL = Array.isArray(caiDat?.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];
    const dtMap = new Map();
    for (const r of rawList) {
      const ma = String(r?.maNV || '').trim();
      if (!ma) continue;
      const dt = Number(r?.doanhThuQD || 0);
      const prev = dtMap.get(ma);
      if (!prev || Math.abs(dt) > Math.abs(Number(prev.doanhThuQD || 0))) {
        dtMap.set(ma, { maNV: ma, hoTen: String(r?.hoTen || ma).trim(), doanhThuQD: dt });
      }
    }
    const list = [];
    if (dsQL.length > 0) {
      for (const nv of dsQL) {
        const ma = String(nv?.maNV || '').trim();
        if (!ma) continue;
        const rec = dtMap.get(ma);
        list.push({ maNV: ma, hoTen: String(nv?.hoTen || rec?.hoTen || ma).trim(), doanhThuQD: Number(rec?.doanhThuQD || 0) });
      }
    } else {
      for (const rec of dtMap.values()) list.push(rec);
    }
    const tong = list.reduce((s, r) => s + Math.max(0, Number(r.doanhThuQD || 0)), 0);
    return list
      .map((r) => ({ ...r, phanTramTiTrong: tong > 0 ? (r.doanhThuQD / tong) * 100 : 0 }))
      .sort((a, b) => (Math.abs(b.doanhThuQD - a.doanhThuQD) > 0.001 ? b.doanhThuQD - a.doanhThuQD : a.hoTen.localeCompare(b.hoTen, 'vi')));
  }

  function measureDmxDashboardTopCanvas({ empCount, canDichCount, nguyCoCount }) {
    const hdrH = 92;
    const h1 = 132;
    const h2 = 94;
    const hTime = 84;
    const empBlockH = empCount > 0 ? (38 + Math.ceil(empCount / 3) * 30 + 14 + 12) : 0;
    const hlRows = Math.max(1, canDichCount, nguyCoCount);
    const sumSectionH = 30 + 80 + 12 + (46 + hlRows * 26 + 10) + 14;
    return hdrH + 14 + h1 + 12 + h2 + 12 + hTime + 12 + empBlockH + sumSectionH;
  }

  let cachedDmxLogoImgPromise = null;
  function loadDmxLogoImage() {
    if (!cachedDmxLogoImgPromise) {
      cachedDmxLogoImgPromise = new Promise((resolve) => {
        const img = new Image();
        img.onload = () => resolve(img);
        img.onerror = () => resolve(null);
        img.src = '/assets/logo-dmx.png';
      });
    }
    return cachedDmxLogoImgPromise;
  }

  function drawDmxDashboardTopCanvas(ctx, { W, PAD, bodyW = null, frameH = null, storeName, ngayVN, capNhatLuc, ov, rows, empRows, isRT, dungDK, isEvent, logoImg }) {
    const innerPad = frameH ? 12 : 0;
    const CW = (bodyW || (W - PAD * 2)) - innerPad * 2;
    const soDatThucTe = rows.filter((r) => r.daDat).length;
    const tyLeThucTe = rows.length > 0 ? Math.round((soDatThucTe / rows.length) * 100) : 0;
    const soDatDuKien = rows.filter((r) => r.daDatDuBao).length;
    const tyLeDuKien = rows.length > 0 ? Math.round((soDatDuKien / rows.length) * 100) : 0;
    const soDat = dungDK ? soDatDuKien : soDatThucTe;
    const soChuaDat = Math.max(0, rows.length - soDat);
    const tyLeDat = dungDK ? tyLeDuKien : tyLeThucTe;
    const dateShort = ngayVN.length >= 5 ? ngayVN.slice(0, 5) : ngayVN;
    const monthVN = ngayVN.length >= 10 ? ngayVN.slice(3, 10) : ngayVN;
    const updatedTime = /\d{2}:\d{2}/.exec(String(capNhatLuc || ''))?.[0] || String(capNhatLuc || '—');
    const ptBig = isRT ? ov.ptHTQD : ov.ptDuKienQD;

    // 1. Header Banner ĐMX
    const hdrH = 92;
    const gHdr = ctx.createLinearGradient(0, 0, W, 0);
    gHdr.addColorStop(0, '#083A8C');
    gHdr.addColorStop(0.65, '#0E56BD');
    gHdr.addColorStop(1, '#093988');
    ctx.fillStyle = gHdr;
    ctx.fillRect(0, 0, W, hdrH);

    const diagX = W - 216;
    ctx.fillStyle = '#FFD400';
    ctx.beginPath();
    ctx.moveTo(diagX, 0); ctx.lineTo(diagX + 18, 0); ctx.lineTo(diagX - 8, hdrH); ctx.lineTo(diagX - 26, hdrH);
    ctx.closePath(); ctx.fill();
    ctx.fillStyle = 'rgba(7, 45, 107, 0.72)';
    ctx.beginPath();
    ctx.moveTo(diagX + 18, 0); ctx.lineTo(W, 0); ctx.lineTo(W, hdrH); ctx.lineTo(diagX - 8, hdrH);
    ctx.closePath(); ctx.fill();

    const centerX = Math.round((diagX - 26) / 2);
    ctx.textAlign = 'center';
    ctx.fillStyle = '#FFFFFF';
    ctx.font = '900 26px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText(isRT ? 'BÁO CÁO THI ĐUA – REALTIME' : 'BÁO CÁO THI ĐUA – LŨY KẾ', centerX, 42);
    ctx.fillStyle = '#E0F2FE';
    ctx.font = '700 16px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText(storeName || 'Điện Máy Xanh', centerX, 70);

    ctx.textAlign = 'left';
    ctx.fillStyle = '#FFFFFF';
    ctx.font = '700 14.5px system-ui, -apple-system, sans-serif';
    ctx.fillText(`📅 Ngày: ${ngayVN}`, diagX + 14, 34);
    ctx.fillStyle = '#E0F2FE';
    ctx.fillText(`🕒 Cập nhật: ${updatedTime}`, diagX + 14, 65);

    let y = hdrH + 14;
    if (frameH) {
      const boxW = bodyW || (W - PAD * 2);
      ctx.save();
      ctx.shadowColor = 'rgba(15, 23, 42, 0.11)';
      ctx.shadowBlur = 14;
      ctx.shadowOffsetY = 4;
      roundRect(ctx, PAD, y, boxW, frameH, 14);
      ctx.fillStyle = '#FFFFFF';
      ctx.fill();
      ctx.restore();
      roundRect(ctx, PAD, y, boxW, frameH, 14);
      ctx.strokeStyle = '#94A3B8';
      ctx.lineWidth = 1.8;
      ctx.stroke();
      ctx.save();
      ctx.translate(innerPad, innerPad);
    }

    // 2. Hàng 1: 3 thẻ lớn
    const g1 = 12;
    const w1 = (CW - g1 * 2) / 3;
    const h1 = 132;
    const drawCanvasKpiIcon = (kind, ox, oy) => {
      ctx.save();
      if (kind === 'coins') {
        ctx.strokeStyle = '#FFFFFF';
        ctx.lineWidth = 2.3;
        ctx.beginPath();
        ctx.ellipse(ox + 18, oy + 12, 14, 5.5, 0, 0, Math.PI * 2);
        ctx.stroke();
        ctx.beginPath();
        ctx.moveTo(ox + 4, oy + 12); ctx.lineTo(ox + 4, oy + 22);
        ctx.ellipse(ox + 18, oy + 22, 14, 5.5, 0, Math.PI, 0, true);
        ctx.lineTo(ox + 32, oy + 12);
        ctx.stroke();
        ctx.beginPath();
        ctx.moveTo(ox + 4, oy + 22); ctx.lineTo(ox + 4, oy + 32);
        ctx.ellipse(ox + 18, oy + 32, 14, 5.5, 0, Math.PI, 0, true);
        ctx.lineTo(ox + 32, oy + 22);
        ctx.stroke();
      } else if (kind === 'bars_white' || kind === 'bars_blue') {
        ctx.fillStyle = kind === 'bars_white' ? '#FFFFFF' : '#0284C7';
        const sc = kind === 'bars_white' ? 1 : 0.76;
        roundRect(ctx, ox + 4, oy + 24 * sc, 6 * sc, 14 * sc, 1.5); ctx.fill();
        roundRect(ctx, ox + 4 + 9 * sc, oy + 16 * sc, 6 * sc, 22 * sc, 1.5); ctx.fill();
        roundRect(ctx, ox + 4 + 18 * sc, oy + 6 * sc, 6 * sc, 32 * sc, 1.5); ctx.fill();
      } else if (kind === 'trophy') {
        ctx.strokeStyle = '#F59E0B';
        ctx.lineWidth = 2.5;
        ctx.beginPath();
        ctx.moveTo(ox + 9, oy + 8); ctx.lineTo(ox + 3, oy + 8);
        ctx.quadraticCurveTo(ox + 3, oy + 20, ox + 10.5, oy + 20);
        ctx.stroke();
        ctx.beginPath();
        ctx.moveTo(ox + 31, oy + 8); ctx.lineTo(ox + 37, oy + 8);
        ctx.quadraticCurveTo(ox + 37, oy + 20, ox + 29.5, oy + 20);
        ctx.stroke();
        ctx.fillStyle = '#F59E0B';
        ctx.beginPath();
        ctx.moveTo(ox + 9, oy + 5); ctx.lineTo(ox + 31, oy + 5); ctx.lineTo(ox + 31, oy + 17);
        ctx.quadraticCurveTo(ox + 31, oy + 30, ox + 20, oy + 30);
        ctx.quadraticCurveTo(ox + 9, oy + 30, ox + 9, oy + 17);
        ctx.closePath(); ctx.fill();
        ctx.fillStyle = '#D97706';
        ctx.fillRect(ox + 17, oy + 29, 6, 8);
        roundRect(ctx, ox + 10, oy + 37, 20, 4.5, 2); ctx.fill();
      } else if (kind === 'users') {
        ctx.fillStyle = '#0284C7';
        ctx.beginPath(); ctx.arc(ox + 10, oy + 8, 4.5, 0, Math.PI * 2); ctx.fill();
        ctx.beginPath(); ctx.ellipse(ox + 10, oy + 22, 8, 6.5, 0, Math.PI, 0); ctx.fill();
        ctx.fillStyle = '#38BDF8';
        ctx.beginPath(); ctx.arc(ox + 21, oy + 10, 3.6, 0, Math.PI * 2); ctx.fill();
        ctx.beginPath(); ctx.ellipse(ox + 21, oy + 22, 6, 5, 0, Math.PI, 0); ctx.fill();
      } else if (kind === 'cart') {
        ctx.fillStyle = '#D97706';
        ctx.strokeStyle = '#D97706';
        ctx.lineWidth = 2.2;
        ctx.lineJoin = 'round';
        ctx.lineCap = 'round';
        ctx.beginPath();
        ctx.moveTo(ox + 2, oy + 4); ctx.lineTo(ox + 6.5, oy + 4);
        ctx.lineTo(ox + 9.5, oy + 17.5); ctx.lineTo(ox + 23.5, oy + 17.5);
        ctx.lineTo(ox + 26.5, oy + 8); ctx.lineTo(ox + 8, oy + 8);
        ctx.closePath(); ctx.fill(); ctx.stroke();
        ctx.beginPath(); ctx.arc(ox + 11.5, oy + 22.5, 2.5, 0, Math.PI * 2); ctx.fill();
        ctx.beginPath(); ctx.arc(ox + 21.5, oy + 22.5, 2.5, 0, Math.PI * 2); ctx.fill();
      } else if (kind === 'trend') {
        ctx.strokeStyle = '#DC2626';
        ctx.lineWidth = 2.6;
        ctx.lineCap = 'round';
        ctx.lineJoin = 'round';
        ctx.beginPath();
        ctx.moveTo(ox + 3, oy + 21); ctx.lineTo(ox + 11, oy + 12);
        ctx.lineTo(ox + 16, oy + 16); ctx.lineTo(ox + 25, oy + 5);
        ctx.moveTo(ox + 19, oy + 5); ctx.lineTo(ox + 25, oy + 5); ctx.lineTo(ox + 25, oy + 11);
        ctx.stroke();
      }
      ctx.restore();
    };

    const bigCards = [
      { x: PAD, from: '#0B6B3A', to: '#168A4E', border: null, icon: 'coins', lbl: 'DT QUY ĐỔI', val: `${fmtNum(ov.dtQD, 0)} tr`, sub: ov.duKienQD > 0 ? `DTDK: ${fmtNum(ov.duKienQD, 0)} tr` : `Target: ${fmtNum(ov.targetQD, 0)} tr`, subClr: '#FFD43B', white: true },
      { x: PAD + w1 + g1, from: '#0D52A1', to: '#1570D1', border: null, icon: 'bars_white', lbl: isRT ? '% HT TARGET NGÀY' : '% HT TARGET THÁNG', val: fmtPct(ptBig, 1), sub: isRT ? `Target ngày: ${fmtNum(ov.targetQD, 0)} tr` : `Target tháng: ${fmtNum(ov.targetQD, 0)} tr`, subClr: '#FFD43B', white: true },
      { x: PAD + (w1 + g1) * 2, from: '#FFF9E0', to: '#FEF5CC', border: '#E8C97A', icon: 'trophy', lbl: 'THI ĐUA HOÀN THÀNH', val: `${soDatThucTe}/${rows.length}`, tyLe: `Tỷ lệ: ${tyLeThucTe}%`, sub: `Dự kiến: ${soDatDuKien}/${rows.length} (${tyLeDuKien}%)`, subClr: '#0D52A1', white: false },
    ];
    for (const c of bigCards) {
      roundRect(ctx, c.x, y, w1, h1, 12);
      const gr = ctx.createLinearGradient(c.x, y, c.x + w1, y + h1);
      gr.addColorStop(0, c.from); gr.addColorStop(1, c.to);
      ctx.fillStyle = gr; ctx.fill();
      if (c.border) { ctx.strokeStyle = c.border; ctx.lineWidth = 1.4; ctx.stroke(); }
      drawCanvasKpiIcon(c.icon, c.x + 14, y + 40);
      ctx.textAlign = 'center';
      const tx = c.x + w1 * 0.57;
      ctx.fillStyle = c.white ? 'rgba(255,255,255,0.92)' : '#1E293B';
      ctx.font = '800 16.5px system-ui, -apple-system, sans-serif';
      ctx.fillText(c.lbl, tx, y + 29);
      if (c.tyLe) {
        ctx.fillStyle = '#0F172A';
        ctx.font = '900 38px system-ui, -apple-system, sans-serif';
        ctx.fillText(c.val, c.x + w1 * 0.43, y + 80);
        ctx.strokeStyle = '#D4B45A'; ctx.lineWidth = 1.5;
        ctx.beginPath(); ctx.moveTo(c.x + w1 * 0.62, y + 48); ctx.lineTo(c.x + w1 * 0.62, y + 86); ctx.stroke();
        ctx.fillStyle = '#1E293B';
        ctx.font = '800 19px system-ui, -apple-system, sans-serif';
        ctx.fillText(c.tyLe, c.x + w1 * 0.81, y + 74);
        ctx.fillStyle = c.subClr;
        ctx.font = '800 17px system-ui, -apple-system, sans-serif';
        ctx.fillText(c.sub, tx, y + 114);
      } else {
        ctx.fillStyle = '#FFFFFF';
        ctx.font = '900 45px system-ui, -apple-system, sans-serif';
        ctx.fillText(c.val, tx, y + 82);
        ctx.fillStyle = c.subClr;
        ctx.font = '800 18.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(c.sub, tx, y + 114);
      }
    }
    y += h1 + 12;

    // 3. Hàng 2: 4 thẻ phụ
    const g2 = 10;
    const w2 = (CW - g2 * 3) / 4;
    const h2 = 94;
    const tgVal = Math.abs(ov.tangGiamCungKy) > 0.001 ? `${ov.tangGiamCungKy > 0 ? '+' : ''}${fmtPct(ov.tangGiamCungKy, 1)}` : '—';
    const tgClr = ov.tangGiamCungKy > 0 ? '#127D3B' : ov.tangGiamCungKy < 0 ? '#BA1C1C' : '#0F172A';
    const subCards = [
      { bg: '#F2F8FF', bd: '#D4E5F9', ic: 'bars_blue', lbl: isRT ? 'SSG HÔM NAY' : 'SSG LŨY KẾ', val: tgVal, clr: tgClr, sub: ov.tb3Thang > 0 ? `TB3T: ${fmtNum(ov.tb3Thang, 0)}` : '—' },
      { bg: '#F2F8FF', bd: '#D4E5F9', ic: 'users', lbl: 'LƯỢT KHÁCH', val: fmtNum(ov.luotKhach, 0), clr: '#0F172A', sub: `BILL: ${fmtNum(ov.soBill, 0)}` },
      { bg: '#FFFDF2', bd: '#F3E4B5', ic: 'cart', lbl: isRT ? 'TLPVTC HÔM NAY' : 'TLPVTC LŨY KẾ', val: fmtPct(ov.phanTramPVTC, 1), clr: '#0F172A', sub: `${fmtNum(ov.soBill, 0)} bill / ${fmtNum(ov.luotKhach, 0)} khách` },
      { bg: '#F8FAFC', bd: '#DCE5F0', ic: 'trend', lbl: 'TĂNG/GIẢM CÙNG KỲ', val: tgVal, clr: tgClr, sub: ov.tb3Thang > 0 ? `TB3T: ${fmtNum(ov.tb3Thang, 0)}` : 'TB3T: —' },
    ];
    subCards.forEach((sc, idx) => {
      const sx = PAD + idx * (w2 + g2);
      roundRect(ctx, sx, y, w2, h2, 10);
      ctx.fillStyle = sc.bg; ctx.fill();
      ctx.strokeStyle = sc.bd; ctx.lineWidth = 1.2; ctx.stroke();
      drawCanvasKpiIcon(sc.ic, sx + 12, y + 28);
      ctx.textAlign = 'center';
      const tx = sx + w2 * 0.57;
      ctx.fillStyle = '#1E293B';
      ctx.font = '800 14.5px system-ui, -apple-system, sans-serif';
      ctx.fillText(sc.lbl, tx, y + 25);
      ctx.fillStyle = sc.clr;
      ctx.font = '900 29px system-ui, -apple-system, sans-serif';
      ctx.fillText(sc.val, tx, y + 59);
      ctx.fillStyle = '#475569';
      ctx.font = '700 15px system-ui, -apple-system, sans-serif';
      ctx.fillText(sc.sub, tx, y + 82);
    });
    y += h2 + 12;

    // 4. Hàng 3: Thanh quỹ giờ / quỹ thời gian
    const hTime = 84;
    const pctTime = Math.max(0, Math.min(100, Math.round(Number(ov.phanTramTienDoThang || 0) || (isRT ? 50 : (ov.tongSoNgay > 0 ? (ov.soNgayDaQua / ov.tongSoNgay) * 100 : 0)))));
    roundRect(ctx, PAD, y, CW, hTime, 10);
    ctx.fillStyle = '#FFFFFF'; ctx.fill();
    ctx.strokeStyle = '#DCE5F0'; ctx.lineWidth = 1.2; ctx.stroke();
    roundRect(ctx, PAD, y, 5, hTime, 2.5);
    ctx.fillStyle = '#FACC15'; ctx.fill();

    ctx.textAlign = 'left';
    ctx.fillStyle = '#1E293B';
    ctx.font = '800 14px system-ui, -apple-system, sans-serif';
    const timeTitle = isRT
      ? 'QUỸ GIỜ BÁN HÀNG TRONG NGÀY (08:00 – 22:00 = 100%)'
      : `QUỸ THỜI GIAN TRONG THÁNG (${Math.round(ov.soNgayDaQua || 0)}/${Math.round(ov.tongSoNgay || 30)} ngày = 100%)`;
    ctx.fillText(timeTitle, PAD + 16, y + 23);

    const pillW = 118;
    const barW = CW - 32 - pillW - 12;
    roundRect(ctx, PAD + 16, y + 34, barW, 15, 7.5);
    ctx.fillStyle = '#E2E8F0'; ctx.fill();
    if (pctTime > 0) {
      roundRect(ctx, PAD + 16, y + 34, Math.max(15, Math.round((barW * pctTime) / 100)), 15, 7.5);
      ctx.fillStyle = '#22A94B'; ctx.fill();
    }
    roundRect(ctx, PAD + 16 + barW + 12, y + 28, pillW, 27, 8);
    ctx.fillStyle = '#EDF2F7'; ctx.fill();
    ctx.strokeStyle = '#CBD5E1'; ctx.lineWidth = 1; ctx.stroke();
    ctx.textAlign = 'center';
    ctx.fillStyle = '#0F172A';
    ctx.font = '800 14px system-ui, -apple-system, sans-serif';
    ctx.fillText(`Đã qua: ${pctTime}%`, PAD + 16 + barW + 12 + pillW / 2, y + 46);

    ctx.textAlign = 'left';
    ctx.fillStyle = '#475569';
    ctx.font = '600 13.5px system-ui, -apple-system, sans-serif';
    const remMins = Math.max(0, Math.round(14 * 60 * (1 - pctTime / 100)));
    const leftSub = isRT
      ? `${updatedTime !== '—' ? `Lúc ${updatedTime}: ` : ''}đã qua ${pctTime}% quỹ giờ – còn ${Math.floor(remMins / 60)}h${String(remMins % 60).padStart(2, '0')} bán hàng`
      : `Đã qua ${pctTime}% quỹ thời gian – còn ${Math.max(0, Math.round((ov.tongSoNgay || 30) - (ov.soNgayDaQua || 0)))} ngày bán hàng`;
    ctx.fillText(leftSub, PAD + 16, y + 72);

    const dkVal = ov.duKienQD > 0 ? ov.duKienQD : pctTime > 0 ? (ov.dtQD * 100) / pctTime : ov.dtQD;
    const dkPct = ov.targetQD > 0 ? Math.round((dkVal / ov.targetQD) * 100) : Math.round(ptBig);
    ctx.textAlign = 'right';
    ctx.fillStyle = '#0E56BD';
    ctx.font = '800 13.8px system-ui, -apple-system, sans-serif';
    ctx.fillText(`Dự kiến cuối ${isRT ? 'ngày' : 'tháng'} theo nhịp hiện tại: ${fmtNum(dkVal, 0)} tr (${dkPct}% target)`, PAD + CW - 14, y + 72);
    y += hTime + 12;

    // 5. Hàng 4: Bảng xếp hạng nhân viên 3 cột đều nhau
    if (empRows.length > 0) {
      const shortNames = formatShortEmployeeNames(empRows);
      const enriched = empRows.map((r, i) => ({ ...r, rank: i + 1, shortName: shortNames[i] || r.hoTen }));
      const cols3 = splitIntoThreeBalancedColumns(enriched);
      const maxPerCol = Math.max(1, cols3[0].length, cols3[1].length, cols3[2].length);
      const empHdrH = 38;
      const empRowH = 30;
      const empTotalH = empHdrH + maxPerCol * empRowH + 14;
      const tongDT = empRows.reduce((s, r) => s + Number(r.doanhThuQD || 0), 0);
      const perStaffTarget = ov.targetQD > 0 ? ov.targetQD / empRows.length : 0;
      const maxEmpDT = Math.max(1, ...empRows.map((r) => Math.max(0, Number(r.doanhThuQD || 0))));

      ctx.save();
      roundRect(ctx, PAD, y, CW, empTotalH, 10);
      ctx.fillStyle = '#FFFFFF'; ctx.fill();
      ctx.clip();
      ctx.fillStyle = '#FFD43B';
      ctx.fillRect(PAD, y, CW, empHdrH);
      ctx.textAlign = 'left';
      ctx.fillStyle = '#0F172A';
      ctx.font = '900 15.5px system-ui, -apple-system, sans-serif';
      ctx.fillText(isRT ? `DOANH THU NHÂN VIÊN TRONG NGÀY ${dateShort}` : `DOANH THU NHÂN VIÊN LŨY KẾ THÁNG ${monthVN}`, PAD + 14, y + 25);
      ctx.textAlign = 'right';
      ctx.font = '800 14.5px system-ui, -apple-system, sans-serif';
      ctx.fillText(`${isEvent ? '★ NGÀY EVENT   |   ' : ''}Tổng: ${fmtNum(tongDT, 0)} tr   |   ${empRows.length} NV`, PAD + CW - 14, y + 25);

      const colGap = 14;
      const colW3 = (CW - 24 - colGap * 2) / 3;
      const bodyStartY = y + empHdrH + 7;
      cols3.forEach((colList, ci) => {
        const cx = PAD + 12 + ci * (colW3 + colGap);
        if (ci > 0) {
          ctx.strokeStyle = '#E2E8F0'; ctx.lineWidth = 1;
          ctx.beginPath(); ctx.moveTo(cx - colGap / 2, bodyStartY); ctx.lineTo(cx - colGap / 2, bodyStartY + maxPerCol * empRowH - 4); ctx.stroke();
        }
        colList.forEach((emp, ri) => {
          const ry = bodyStartY + ri * empRowH;
          if (ri % 2 === 1) {
            ctx.fillStyle = '#F1F5F9';
            ctx.fillRect(cx - 4, ry, colW3 + 8, empRowH);
          }
          ctx.strokeStyle = '#E2E8F0';
          ctx.lineWidth = 0.9;
          ctx.beginPath();
          ctx.moveTo(cx - 4, ry + empRowH - 0.5);
          ctx.lineTo(cx + colW3 + 4, ry + empRowH - 0.5);
          ctx.stroke();
          const midY = ry + 19;
          ctx.textAlign = 'center';
          if (emp.rank <= 3) {
            ctx.fillStyle = emp.rank === 1 ? '#F59E0B' : emp.rank === 2 ? '#94A3B8' : '#D97706';
            ctx.beginPath(); ctx.arc(cx + 10, midY - 4.5, 9.5, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = '#FFFFFF';
            ctx.font = '900 12px system-ui, sans-serif';
            ctx.fillText(String(emp.rank), cx + 10, midY + 0.5);
          } else {
            ctx.fillStyle = '#475569';
            ctx.font = '700 13.5px system-ui, sans-serif';
            ctx.fillText(String(emp.rank), cx + 10, midY);
          }

          ctx.textAlign = 'left';
          ctx.fillStyle = '#0F172A';
          ctx.font = '800 13.8px system-ui, -apple-system, sans-serif';
          const nameW = Math.min(96, Math.round(colW3 * 0.30));
          const maxCh = Math.max(6, Math.floor(nameW / 7.2));
          const shortLbl = emp.shortName.length > maxCh ? `${emp.shortName.slice(0, maxCh - 1)}…` : emp.shortName;
          ctx.fillText(shortLbl, cx + 25, midY);

          const dtVal = Number(emp.doanhThuQD || 0);
          const empPct = perStaffTarget > 0 ? Math.round((dtVal / perStaffTarget) * 100) : Math.round(emp.phanTramTiTrong || 0);
          const barLeft = cx + 25 + nameW + 4;
          const barMaxW = Math.max(24, colW3 - (barLeft - cx) - 108);
          const ratio = Math.max(0, Math.min(1, dtVal / maxEmpDT));
          ctx.fillStyle = ratio <= 0.005 ? '#CBD5E1' : ((perStaffTarget > 0 ? empPct >= 100 : emp.rank <= 3) ? '#59B368' : '#F4C28E');
          roundRect(ctx, barLeft, ry + 7, ratio > 0.005 ? Math.max(5, Math.round(barMaxW * ratio)) : 3, 15, 3.5);
          ctx.fill();

          ctx.textAlign = 'right';
          ctx.fillStyle = dtVal < 0 ? '#DC2626' : '#0F172A';
          ctx.font = '800 13.8px system-ui, sans-serif';
          ctx.fillText(`${fmtNum(dtVal, 0)} tr`, cx + colW3 - 48, midY);
          ctx.fillStyle = (perStaffTarget > 0 ? empPct >= 100 : empPct >= 10) ? '#15803D' : '#DC2626';
          ctx.font = '800 13.5px system-ui, sans-serif';
          ctx.fillText(`${empPct}%`, cx + colW3, midY);
        });
      });
      ctx.restore();
      roundRect(ctx, PAD, y, CW, empTotalH, 10);
      ctx.strokeStyle = '#DCE5F0'; ctx.lineWidth = 1.2; ctx.stroke();
      y += empTotalH + 12;
    }

    // 6. Hàng 5: KẾT QUẢ THI ĐUA THEO MÔN (cỡ chữ lớn +2)
    ctx.textAlign = 'left';
    ctx.fillStyle = '#0F172A';
    ctx.font = '900 19px system-ui, -apple-system, sans-serif';
    ctx.fillText('KẾT QUẢ THI ĐUA THEO MÔN', PAD, y + 20);
    y += 30;

    const sumH = 80;
    const donutZoneW = 178;
    const sumCardsW = CW - donutZoneW - 14;
    const sumW = (sumCardsW - 20) / 3;
    const sumSpecs = [
      { bg: '#1D63D6', sym: '🎯', val: `${rows.length} môn`, sub: 'Tổng số môn thi đua', clr: '#0F172A' },
      { bg: '#229A48', sym: '✓', val: `${soDat} môn`, sub: dungDK ? 'ĐK đạt (≥100%)' : 'Đạt (≥100%)', clr: '#15803D' },
      { bg: '#DC2626', sym: '✕', val: `${soChuaDat} môn`, sub: dungDK ? 'ĐK chưa đạt' : 'Chưa đạt', clr: '#DC2626' },
    ];
    sumSpecs.forEach((sc, idx) => {
      const sx = PAD + idx * (sumW + 10);
      roundRect(ctx, sx, y, sumW, sumH, 10);
      ctx.fillStyle = '#FFFFFF'; ctx.fill();
      ctx.strokeStyle = '#DCE5F0'; ctx.lineWidth = 1.2; ctx.stroke();
      roundRect(ctx, sx + 12, y + 18, 44, 44, 10);
      ctx.fillStyle = sc.bg; ctx.fill();
      ctx.textAlign = 'center';
      ctx.fillStyle = '#FFFFFF';
      ctx.font = '900 21px system-ui, sans-serif';
      ctx.fillText(sc.sym, sx + 34, y + 47);
      ctx.textAlign = 'left';
      ctx.fillStyle = sc.clr;
      ctx.font = '900 26px system-ui, sans-serif';
      ctx.fillText(sc.val, sx + 66, y + 38);
      ctx.fillStyle = '#475569';
      ctx.font = '700 15.5px system-ui, sans-serif';
      ctx.fillText(sc.sub, sx + 66, y + 62);
    });

    const dcx = PAD + sumCardsW + 52;
    const dcy = y + sumH / 2;
    ctx.beginPath(); ctx.arc(dcx, dcy, 33, 0, Math.PI * 2);
    ctx.strokeStyle = '#CBD5E1'; ctx.lineWidth = 8; ctx.stroke();
    if (tyLeDat > 0) {
      ctx.beginPath(); ctx.arc(dcx, dcy, 33, -Math.PI / 2, -Math.PI / 2 + (Math.PI * 2 * Math.min(100, tyLeDat)) / 100);
      ctx.strokeStyle = '#229A48'; ctx.lineWidth = 8; ctx.lineCap = 'round'; ctx.stroke(); ctx.lineCap = 'butt';
    }
    ctx.textAlign = 'center';
    ctx.fillStyle = '#15803D';
    ctx.font = '900 18.5px system-ui, sans-serif';
    ctx.fillText(`${tyLeDat}%`, dcx, dcy + 6.5);
    ctx.textAlign = 'left';
    ctx.fillStyle = '#1E293B';
    ctx.font = '800 16px system-ui, sans-serif';
    ctx.fillText('Tỷ lệ môn', dcx + 44, dcy - 3);
    ctx.fillText('đạt', dcx + 44, dcy + 18);
    y += sumH + 12;

    const metricOf = (r) => (dungDK ? Number(r.phanTramDuBao || 0) : Number(r.phanTramHT || 0));
    const canDich = rows.filter((r) => { const p = metricOf(r); return p >= 85 && p < 99.995; }).sort((a, b) => metricOf(b) - metricOf(a)).slice(0, 3);
    const nguyCo = rows.filter((r) => metricOf(r) < 50).sort((a, b) => metricOf(a) - metricOf(b)).slice(0, 3);
    const hlRows = Math.max(1, canDich.length, nguyCo.length);
    const hlH = 46 + hlRows * 26 + 10;
    const hlW = (CW - 12) / 2;
    const pctTag = dungDK ? 'ĐK' : 'HT';

    roundRect(ctx, PAD, y, hlW, hlH, 10);
    ctx.fillStyle = '#EFF6FF'; ctx.fill();
    ctx.strokeStyle = '#BFDBFE'; ctx.lineWidth = 1.2; ctx.stroke();
    ctx.textAlign = 'left'; ctx.fillStyle = '#1D4ED8'; ctx.font = '800 16.5px system-ui, sans-serif';
    ctx.fillText(`🏆 Cận đích (${pctTag} 85–99%) – Ưu tiên bứt phá`, PAD + 14, y + 28);
    if (!canDich.length) {
      ctx.fillStyle = '#475569'; ctx.font = '600 16px system-ui, sans-serif';
      ctx.fillText('Không có môn nào', PAD + 36, y + 58);
    } else {
      canDich.forEach((d, idx) => {
        const ly = y + 58 + idx * 26;
        ctx.textAlign = 'left'; ctx.fillStyle = '#1E293B'; ctx.font = '700 16px system-ui, sans-serif';
        ctx.fillText(String(d.tenNganhHang || '').slice(0, 32), PAD + 36, ly);
        ctx.textAlign = 'right'; ctx.fillStyle = '#1D4ED8'; ctx.font = '800 16px system-ui, sans-serif';
        ctx.fillText(`${pctTag}: ${Math.round(metricOf(d))}%`, PAD + hlW - 14, ly);
      });
    }

    const rx2 = PAD + hlW + 12;
    roundRect(ctx, rx2, y, hlW, hlH, 10);
    ctx.fillStyle = '#FEF2F2'; ctx.fill();
    ctx.strokeStyle = '#FECACA'; ctx.lineWidth = 1.2; ctx.stroke();
    ctx.textAlign = 'left'; ctx.fillStyle = '#B91C1C'; ctx.font = '800 16.5px system-ui, sans-serif';
    ctx.fillText(`⚠️ Nguy cơ không đạt (${pctTag} dưới 50%)`, rx2 + 14, y + 28);
    if (!nguyCo.length) {
      ctx.fillStyle = '#15803D'; ctx.font = '600 16px system-ui, sans-serif';
      ctx.fillText('Không có môn nào dưới 50%', rx2 + 36, y + 58);
    } else {
      nguyCo.forEach((d, idx) => {
        const ly = y + 58 + idx * 26;
        ctx.textAlign = 'left'; ctx.fillStyle = '#1E293B'; ctx.font = '700 16px system-ui, sans-serif';
        ctx.fillText(String(d.tenNganhHang || '').slice(0, 32), rx2 + 36, ly);
        ctx.textAlign = 'right'; ctx.fillStyle = '#B91C1C'; ctx.font = '800 16px system-ui, sans-serif';
        ctx.fillText(`${pctTag}: ${Math.round(metricOf(d))}%`, rx2 + hlW - 14, ly);
      });
    }
    ctx.textAlign = 'left';
    if (frameH) ctx.restore();
    return y + hlH + 14;
  }

  function drawStoreFooterRibbonCanvas(ctx, { W, y, storeName }) {
    const fh = 38;
    ctx.fillStyle = '#F8FAFC';
    ctx.fillRect(0, y, W, fh);
    ctx.strokeStyle = '#E2E8F0'; ctx.lineWidth = 1;
    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(W, y); ctx.stroke();
    const label = String(storeName || '').trim();
    if (label) {
      const ribbonW = Math.min(Math.round(W * 0.56), Math.max(260, label.length * 9 + 64));
      const rx = W - ribbonW;
      ctx.fillStyle = '#0B4EA2';
      ctx.beginPath();
      ctx.moveTo(rx + 22, y); ctx.lineTo(W, y); ctx.lineTo(W, y + fh); ctx.lineTo(rx, y + fh);
      ctx.closePath(); ctx.fill();
      ctx.textAlign = 'center';
      ctx.fillStyle = '#FFFFFF';
      ctx.font = '800 14px system-ui, -apple-system, sans-serif';
      ctx.fillText(label, rx + 22 + (ribbonW - 22) / 2, y + 24.5);
      ctx.textAlign = 'left';
    }
    return fh;
  }

  function drawAppBannerCanvas(ctx, { W, kicker, title, subtitle }) {
    const H = 112;
    const g = ctx.createLinearGradient(0, 0, W, H);
    g.addColorStop(0, '#0D2B6B');
    g.addColorStop(1, '#1659E8');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, W, H);

    ctx.fillStyle = '#FFD914';
    ctx.fillRect(0, H - 5, W, 5);

    ctx.fillStyle = '#BAE6FD';
    ctx.font = '700 13.5px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText(kicker, 22, 30);

    ctx.fillStyle = '#FFFFFF';
    ctx.font = '800 22px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText(title, 22, 64);

    ctx.fillStyle = '#FDE047';
    ctx.font = '700 14px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText(subtitle, 22, 92);

    return H;
  }

  async function renderReportCanvasBlob({
    type,
    storeName,
    ngay,
    capNhatLuc,
    duLieu,
    caiDat,
    monthDays = {},
    activeDot = null,
    sortMode = 'pct_desc',
    onlyTracked = false,
    groupEnabled = true,
  }) {
    const isRT = type === 'xep_hang_nv_realtime' || type === 'thi_dua_realtime';
    const isStaff = type.startsWith('xep_hang_nv');
    const isHealth = type === 'suc_khoe_doi_ngu';
    const isTracked = type === 'theo_doi_mon';
    const ngayVN = fmtDateVNExport(ngay);
    const rawStoreName = String(storeName || '').trim();
    const normStore = rawStoreName.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/gi, 'd').toLowerCase().replace(/\s+/g, ' ');
    const isGenericStore = !normStore || normStore === 'sieu thi mac dinh' || normStore === 'default' || normStore === 'dmx hub';
    const resolvedStoreName = (!isGenericStore ? rawStoreName : '') || String(duLieu?.thongTinDonVi || '').trim() || rawStoreName || 'ĐIỆN MÁY XANH';
    const storeUpper = resolvedStoreName.toUpperCase();

    /* ---------- 1. XUẤT ẢNH ĐỢT THEO DÕI MÔN KHOẢNG NGÀY (GIỐNG BangThiDuaKhoangNgay.taoAnhBaoCao) ---------- */
    if (isTracked && activeDot) {
      const rep = computeTrackedCampaignReport(activeDot, monthDays, ngay);
      const W = 820;
      const PAD = 18;
      const CW = W - PAD * 2;
      const bannerH = 92;
      const kpiStripH = 74;
      const tblHeadH = 44;
      const rowH = 56;
      const rowsList = Array.isArray(rep?.cacDong) ? rep.cacDong : [];
      const bodyH = Math.max(1, rowsList.length) * rowH;
      const H = PAD + bannerH + kpiStripH + 14 + tblHeadH + bodyH + 42;

      const canvas = document.createElement('canvas');
      canvas.width = W * 2;
      canvas.height = H * 2;
      const ctx = canvas.getContext('2d');
      ctx.scale(2, 2);

      ctx.fillStyle = '#F4F6FA';
      ctx.fillRect(0, 0, W, H);

      // Thẻ đầu banner navy + 3 ô KPI
      ctx.save();
      roundRect(ctx, PAD, PAD, CW, bannerH + kpiStripH, 14);
      ctx.fillStyle = '#FFFFFF';
      ctx.fill();
      ctx.clip();

      ctx.fillStyle = '#0D2B6B';
      ctx.fillRect(PAD, PAD, CW, bannerH);
      ctx.fillStyle = '#FFD914';
      ctx.fillRect(PAD, PAD + bannerH - 4, CW, 4);

      ctx.fillStyle = '#FFD914';
      ctx.font = '800 21px system-ui, -apple-system, "Segoe UI", sans-serif';
      ctx.fillText(`🎯 ${String(activeDot.tenDot || 'ĐỢT THEO DÕI MÔN').toUpperCase()}`, PAD + 18, PAD + 38);

      const trangThai = rep.daKetThuc ? 'Đã kết thúc' : `Còn ${rep.soNgayConLai} ngày`;
      ctx.fillStyle = 'rgba(255,255,255,0.92)';
      ctx.font = '600 13.5px system-ui, -apple-system, "Segoe UI", sans-serif';
      ctx.fillText(
        `📅 ${fmtDateVNExport(activeDot.ngayBatDau)} → ${fmtDateVNExport(activeDot.ngayKetThuc)}  •  ${trangThai}  •  Có số Realtime ${rep.soNgayCoSoRealtime}/${rep.tongSoNgay} ngày`,
        PAD + 18,
        PAD + 68
      );

      const kpiGap = 10;
      const kpiW = (CW - 32 - kpiGap * 2) / 3;
      const kpiY = PAD + bannerH + 10;
      const kpiH = 54;
      const kpiItems = [
        { lbl: 'MÔN THEO DÕI', val: `${rowsList.length} môn`, clr: '#0F172A' },
        { lbl: 'ĐẠT MỤC TIÊU', val: `${rep.soMonDat}/${rep.tongMonCoTarget || rowsList.length}`, clr: '#15803D' },
        { lbl: 'TB % HT', val: fmtPct(rep.tbPhanTramHT), clr: '#1D4ED8' },
      ];
      kpiItems.forEach((it, idx) => {
        const kx = PAD + 16 + idx * (kpiW + kpiGap);
        roundRect(ctx, kx, kpiY, kpiW, kpiH, 9);
        ctx.fillStyle = '#F8FAFC';
        ctx.fill();
        ctx.strokeStyle = '#DCE4F0';
        ctx.stroke();
        ctx.fillStyle = '#64748B';
        fitTextCentered(ctx, it.lbl, kx + kpiW / 2, kpiY + 19, kpiW - 10, 11, '800', 9);
        ctx.fillStyle = it.clr;
        fitTextCentered(ctx, it.val, kx + kpiW / 2, kpiY + 44, kpiW - 10, 20, '800', 14);
      });
      ctx.restore();

      roundRect(ctx, PAD, PAD, CW, bannerH + kpiStripH, 14);
      ctx.strokeStyle = '#DCE4F0';
      ctx.stroke();

      // Bảng tiến độ các môn theo dõi
      const tblY = PAD + bannerH + kpiStripH + 14;
      ctx.save();
      roundRect(ctx, PAD, tblY, CW, tblHeadH + bodyH, 12);
      ctx.fillStyle = '#FFFFFF';
      ctx.fill();
      ctx.clip();

      ctx.fillStyle = '#FFD914';
      ctx.fillRect(PAD, tblY, CW, tblHeadH);
      ctx.fillStyle = '#0F172A';
      ctx.font = '800 13.5px system-ui, -apple-system, "Segoe UI", sans-serif';
      ctx.fillText('STT', PAD + 16, tblY + 27);
      ctx.fillText('Môn theo dõi', PAD + 60, tblY + 27);
      ctx.textAlign = 'right';
      ctx.fillText('Thực hiện / Target', PAD + CW - 148, tblY + 27);
      ctx.fillText('% Hoàn thành', PAD + CW - 16, tblY + 27);
      ctx.textAlign = 'left';

      let ry = tblY + tblHeadH;
      if (!rowsList.length) {
        ctx.fillStyle = '#64748B';
        ctx.font = '600 14px system-ui, -apple-system, sans-serif';
        ctx.fillText('Chưa có môn nào trong đợt theo dõi.', PAD + 24, ry + 34);
      } else {
        rowsList.forEach((r, idx) => {
          const ok = Boolean(r.datTarget);
          const daDat = num(r.daDat);
          const targetVal = num(r.target);
          const conThieu = num(r.conThieu);
          const canNgay = num(r.canChayMoiNgay);
          const pct = num(r.phanTramHT);

          // Nền trắng sạch để thanh tiến độ màu nổi bật rõ ràng
          ctx.fillStyle = idx % 2 === 0 ? '#FFFFFF' : '#FBFDFF';
          ctx.fillRect(PAD, ry, CW, rowH);

          // Thanh tiến độ mềm mại, có khe hở trên/dưới giữa các dòng và không có sọc dọc che chữ
          const progMaxW = CW - 135;
          const ratio = Math.max(0, Math.min(1, pct / 100));
          if (ratio > 0.002) {
            const bw = Math.max(14, Math.round(progMaxW * ratio));
            ctx.fillStyle = ok ? '#BBF7D0' : pct >= 70 ? '#FDE68A' : pct >= 40 ? '#BFDBFE' : '#FECACA';
            roundRect(ctx, PAD, ry + 4, bw, rowH - 8, 7);
            ctx.fill();
          }

          ctx.fillStyle = '#334155';
          ctx.font = '700 13px system-ui, -apple-system, sans-serif';
          ctx.fillText(String(idx + 1), PAD + 18, ry + 33);

          ctx.fillStyle = '#0F172A';
          ctx.font = '800 14px system-ui, -apple-system, sans-serif';
          ctx.fillText(String(r.tenMon || '').slice(0, 42), PAD + 60, ry + 25);
          ctx.fillStyle = '#475569';
          ctx.font = '600 11.5px system-ui, -apple-system, sans-serif';
          ctx.fillText(r.loaiChiTieu === 'SL' ? 'Chỉ tiêu Số lượng (SL)' : 'Chỉ tiêu Doanh thu (DT)', PAD + 60, ry + 44);

          ctx.textAlign = 'right';
          ctx.fillStyle = '#0F172A';
          ctx.font = '800 14px system-ui, -apple-system, sans-serif';
          ctx.fillText(`${fmtNum(daDat)} / ${fmtNum(targetVal)}`, PAD + CW - 148, ry + 25);
          ctx.fillStyle = ok || conThieu <= 0.005 ? '#15803D' : '#DC2626';
          ctx.font = '700 11.5px system-ui, -apple-system, sans-serif';
          const missLine =
            ok || conThieu <= 0.005
              ? 'Đã đạt chỉ tiêu ✓'
              : canNgay > 0.005 && !r.daKetThuc
              ? `Thiếu ${fmtNum(conThieu)} • Cần ${fmtNum(canNgay)}/ngày`
              : `Còn thiếu ${fmtNum(conThieu)}`;
          ctx.fillText(missLine, PAD + CW - 148, ry + 44);

          const fg = ok ? '#14532D' : pct >= 70 ? '#92400E' : '#991B1B';
          const bg = ok ? '#DCFCE7' : pct >= 70 ? '#FEF3C7' : '#FEE2E2';
          ctx.textAlign = 'left';
          const pctStr = `${fmtPct(pct)}${ok ? ' ✓' : ''}`;
          drawStickerPill(ctx, PAD + CW - 118, ry + 33, pctStr, bg, fg, 12.5);

          ctx.strokeStyle = '#E2E8F0';
          ctx.beginPath();
          ctx.moveTo(PAD, ry + rowH);
          ctx.lineTo(PAD + CW, ry + rowH);
          ctx.stroke();
          ry += rowH;
        });
      }
      ctx.restore();

      roundRect(ctx, PAD, tblY, CW, tblHeadH + bodyH, 12);
      ctx.strokeStyle = '#CBD5E1';
      ctx.stroke();

      ctx.fillStyle = '#0F3073';
      ctx.font = '800 13.5px system-ui, -apple-system, sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText(storeUpper, W / 2, H - 14);
      ctx.textAlign = 'left';

      return new Promise((resolve) => canvas.toBlob(resolve, 'image/png', 0.96));
    }

    /* ---------- 2. XUẤT ẢNH DOANH THU & THI ĐUA (GIỐNG 100% App iOS: Banner + 7 thẻ Doanh thu lớn + Bảng tiến độ theo nhóm) ---------- */
    if (!isStaff && !isHealth) {
      const td = computeCompetitionBoard(duLieu, caiDat, ngay, {
        realtime: isRT,
        sortMode,
        onlyTracked,
      });
      const ov = computeRevenueOverview(duLieu, caiDat, ngay, { realtime: isRT });
      const rows = td.rows || [];
      const dungDK = !isRT;
      const soDat = rows.filter((d) => (dungDK ? d.daDatDuBao : d.daDat)).length;
      const soKhongDat = rows.length - soDat;

      const useGroups =
        groupEnabled !== false &&
        caiDat?.batHienThiTheoNhomThiDua !== false &&
        Array.isArray(td.groupsDef) &&
        td.groupsDef.length > 0;
      let compBuckets = null;
      if (useGroups && rows.length > 0) {
        const byGid = new Map();
        for (const r of rows) {
          const gid = r.groupId || '__other__';
          if (!byGid.has(gid)) byGid.set(gid, []);
          byGid.get(gid).push(r);
        }
        compBuckets = [];
        let sttCursor = 1;
        for (const g of td.groupsDef) {
          const list = byGid.get(g.id);
          if (list && list.length) {
            compBuckets.push({
              title: String(g.ten || g.id).toUpperCase(),
              palette: getExportGroupPalette(g.maMau),
              rows: list,
              sttStart: sttCursor,
            });
            sttCursor += list.length;
            byGid.delete(g.id);
          }
        }
        const rest = byGid.get('__other__');
        if (rest && rest.length) {
          compBuckets.push({
            title: 'CÁC MÔN KHÁC',
            palette: getExportGroupPalette('xam'),
            rows: rest,
            sttStart: sttCursor,
          });
        }
      }

      // Xác định kiểu xuất ảnh: 'doc' (Kiểu 1: Ảnh dọc), 'luoi_2x2' (Kiểu 2: Lưới 2×2), hoặc 'cot_tien_do' (Kiểu 3: Cột tiến độ)
      const validLayouts = new Set(['doc', 'luoi_2x2', 'cot_tien_do']);
      let savedLayout = validLayouts.has(caiDat?.kieuBoCucXuatAnh) ? caiDat.kieuBoCucXuatAnh : '';
      if (!savedLayout) {
        try {
          const ls = typeof localStorage !== 'undefined' ? localStorage.getItem('dmx275_export_layout') : '';
          if (validLayouts.has(ls)) savedLayout = ls;
        } catch {}
      }
      if (!savedLayout) savedLayout = 'luoi_2x2';

      if (savedLayout === 'cot_tien_do') {
        // KIỂU 3: THANH TIẾN ĐỘ NGANG (Lưới 3 môn/hàng rõ dễ nhìn, đầu thanh là % thực hiện, ghi rõ % Dự kiến)
        const W = 1200;
        const PAD = 16;
        const CW = W - PAD * 2; // 1168
        const GROUP_HDR_H = 42;
        const GROUP_PAD = 10;
        const GROUP_GAP = 10;
        const CARD_GAP = 10;
        const COLS = 3;
        const CARD_W = (CW - GROUP_PAD * 2 - CARD_GAP * (COLS - 1)) / COLS; // 376px
        const CARD_H = 92;

        const groupsToDraw =
          compBuckets && compBuckets.length > 0
            ? compBuckets
            : [
                {
                  title: isRT ? 'DANH SÁCH MÔN THI ĐUA – REALTIME' : 'DANH SÁCH MÔN THI ĐUA – LŨY KẾ',
                  palette: getExportGroupPalette('xanh_duong'),
                  rows,
                  sttStart: 1,
                },
              ];

        const groupBoxes = groupsToDraw.map((b) => {
          const rowCount = Math.max(1, Math.ceil(b.rows.length / COLS));
          const bodyH = b.rows.length
            ? GROUP_PAD * 2 + rowCount * CARD_H + Math.max(0, rowCount - 1) * CARD_GAP
            : 66;
          return { bucket: b, rowCount, totalH: GROUP_HDR_H + bodyH };
        });

        const empRows = buildCompetitionEmpRowsForCanvas(duLieu, caiDat, isRT);
        const metricOf = (r) => (dungDK ? Number(r.phanTramDuBao || 0) : Number(r.phanTramHT || 0));
        const canDichCount = rows.filter((r) => { const p = metricOf(r); return p >= 85 && p < 99.995; }).slice(0, 3).length;
        const nguyCoCount = rows.filter((r) => metricOf(r) < 50).slice(0, 3).length;
        const topH = measureDmxDashboardTopCanvas({ empCount: empRows.length, canDichCount, nguyCoCount });
        const groupsTotalH =
          groupBoxes.reduce((acc, g) => acc + g.totalH, 0) + Math.max(0, groupBoxes.length - 1) * GROUP_GAP;
        const H = topH + groupsTotalH + 16;

        const scale = 2;
        const canvas = document.createElement('canvas');
        canvas.width = Math.round(W * scale);
        canvas.height = Math.round(H * scale);
        const ctx = canvas.getContext('2d');
        ctx.scale(scale, scale);

        ctx.fillStyle = '#DFE7F2';
        ctx.fillRect(0, 0, W, H);

        const logoImg = await loadDmxLogoImage();
        const isEvent =
          Array.isArray(caiDat?.danhSachEvent) &&
          caiDat.danhSachEvent.some(
            (ev) => ngay && ev?.ngayBatDau && ev?.ngayKetThuc && ngay >= String(ev.ngayBatDau).slice(0, 10) && ngay <= String(ev.ngayKetThuc).slice(0, 10)
          );

        let y = drawDmxDashboardTopCanvas(ctx, {
          W,
          PAD,
          storeName: storeName || storeUpper,
          ngayVN,
          capNhatLuc,
          ov,
          rows,
          empRows,
          isRT,
          dungDK,
          isEvent,
          logoImg,
        });

        const drawProgressCard = (r, stt, cx, cy) => {
          const pctHT = Number(r.phanTramHT || 0);
          const pctDK = Number(r.phanTramDuBao || 0);
          const isAchievedActual = r.daDat || pctHT >= 99.995;
          const isAchievedCard = r.daDatDuBao || isAchievedActual;
          const isMidActual = !isAchievedActual && pctHT >= 50;

          // Nền & viền thẻ
          const cardBg = isAchievedCard ? '#ECFDF3' : '#FFFFFF';
          const cardBorder = isAchievedCard ? '#86EFAC' : '#CBD5E1';
          roundRect(ctx, cx, cy, CARD_W, CARD_H, 10);
          ctx.fillStyle = cardBg;
          ctx.fill();
          ctx.strokeStyle = cardBorder;
          ctx.lineWidth = isAchievedCard ? 1.5 : 1.3;
          ctx.stroke();

          // Hàng 1: STT + sao đỏ + Tên môn (trái) | % THỰC HIỆN ĐƯỢC (phải, ngay trên đầu thanh tiến độ)
          const titleY = cy + 22;
          const innerPad = 11;
          const rightX = cx + CARD_W - innerPad;
          const pctHTTxt = fmtPct(pctHT, 1);
          ctx.font = '900 18px system-ui, -apple-system, "Segoe UI", sans-serif';
          const pctW = ctx.measureText(pctHTTxt).width;
          const rightReserve = pctW + (isAchievedActual ? 24 : 8);

          ctx.textAlign = 'right';
          ctx.fillStyle = isAchievedActual ? '#15803D' : isMidActual ? '#B45309' : '#DC2626';
          ctx.fillText(pctHTTxt, rightX, titleY);

          if (isAchievedActual) {
            const chkX = rightX - pctW - 11;
            const chkY = titleY - 5.5;
            ctx.beginPath();
            ctx.arc(chkX, chkY, 7.5, 0, Math.PI * 2);
            ctx.fillStyle = '#16A34A';
            ctx.fill();
            ctx.strokeStyle = '#FFFFFF';
            ctx.lineWidth = 1.9;
            ctx.lineCap = 'round';
            ctx.lineJoin = 'round';
            ctx.beginPath();
            ctx.moveTo(chkX - 3.4, chkY + 0.4);
            ctx.lineTo(chkX - 1.0, chkY + 2.8);
            ctx.lineTo(chkX + 3.6, chkY - 2.6);
            ctx.stroke();
          }

          const titleLeft = cx + innerPad;
          const maxTitleW = Math.max(90, CARD_W - innerPad * 2 - rightReserve - 6);
          const prefix = r.isStarred ? `${stt}. ★ ` : `${stt}. `;
          ctx.font = '800 15.5px system-ui, -apple-system, "Segoe UI", sans-serif';
          const fullTitle = `${prefix}${r.tenNganhHang}`;
          let drawTitle = fullTitle;
          while (drawTitle.length > 6 && ctx.measureText(drawTitle).width > maxTitleW) {
            drawTitle = `${drawTitle.slice(0, -2)}…`;
          }
          ctx.textAlign = 'left';
          if (r.isStarred) {
            const numPart = `${stt}. `;
            ctx.fillStyle = '#0F172A';
            ctx.fillText(numPart, titleLeft, titleY);
            const wNum = ctx.measureText(numPart).width;
            ctx.fillStyle = '#DC2626';
            ctx.fillText('★ ', titleLeft + wNum, titleY);
            const wStar = ctx.measureText('★ ').width;
            ctx.fillStyle = '#0F172A';
            ctx.fillText(drawTitle.slice(prefix.length), titleLeft + wNum + wStar, titleY);
          } else {
            ctx.fillStyle = '#0F172A';
            ctx.fillText(drawTitle, titleLeft, titleY);
          }

          // Hàng 2: Thanh tiến độ ngang theo % thực hiện được
          const barX = cx + innerPad;
          const barY = cy + 31;
          const barW = CARD_W - innerPad * 2;
          const barH = 12;
          const trackBg = isAchievedActual ? '#D1FAE5' : isMidActual ? '#FEF3C7' : '#FEE2E2';
          const fillLeft = isAchievedActual ? '#10B981' : isMidActual ? '#F59E0B' : '#EF4444';
          const fillRight = isAchievedActual ? '#16A34A' : isMidActual ? '#EA580C' : '#DC2626';

          ctx.save();
          roundRect(ctx, barX, barY, barW, barH, barH / 2);
          ctx.fillStyle = trackBg;
          ctx.fill();
          ctx.clip();
          const fillPct = Math.max(0, Math.min(100, pctHT));
          if (fillPct > 0.4) {
            const fw = Math.max(10, Math.round((barW * fillPct) / 100));
            const gBar = ctx.createLinearGradient(barX, barY, barX + fw, barY);
            gBar.addColorStop(0, fillLeft);
            gBar.addColorStop(1, fillRight);
            ctx.fillStyle = gBar;
            ctx.fillRect(barX, barY, fw, barH);
          }
          ctx.restore();

          roundRect(ctx, barX, barY, barW, barH, barH / 2);
          ctx.strokeStyle = isAchievedActual ? 'rgba(22,163,74,0.30)' : isMidActual ? 'rgba(217,119,6,0.30)' : 'rgba(220,38,38,0.24)';
          ctx.lineWidth = 1;
          ctx.stroke();

          // Hàng 3: Thực hiện / Target (trái) | Thừa/thiếu (phải)
          const row3Y = cy + 61;
          ctx.textAlign = 'left';
          ctx.fillStyle = '#1E293B';
          ctx.font = '700 13.5px system-ui, -apple-system, "Segoe UI", sans-serif';
          ctx.fillText(`Thực hiện: ${fmtNum(r.thucHien)} / ${fmtNum(r.target)}`, titleLeft, row3Y);

          const diff = Number(r.thucHien || 0) - Number(r.target || 0);
          const diffOk = diff >= -0.005;
          const diffTxt = diffOk ? `+${fmtNum(Math.max(0, diff))}` : `-${fmtNum(Math.abs(diff))}`;
          ctx.textAlign = 'right';
          ctx.fillStyle = diffOk ? '#15803D' : '#DC2626';
          ctx.font = '800 14px system-ui, -apple-system, "Segoe UI", sans-serif';
          ctx.fillText(diffTxt, rightX, row3Y);

          // Hàng 4: Ghi rõ % Dự kiến (trái) | Thừa thiếu lũy kế (Realtime, phải)
          const row4Y = cy + 81;
          const dkColor = pctDK >= 99.995 ? '#15803D' : pctDK >= 50 ? '#B45309' : '#DC2626';
          const dkLabel = isRT
            ? `Dự kiến: ${Math.round(pctDK)}%${r.daDatDuBao ? ' ✓' : ''}`
            : `Dự kiến cuối tháng: ${Math.round(pctDK)}%${r.daDatDuBao ? ' ✓' : ''}`;
          let lkFullText = '';
          let lkColor = '#15803D';
          if (isRT) {
            const lkVal = r.lkThuaThieuSauRT;
            if (lkVal !== null && lkVal !== undefined && Number.isFinite(Number(lkVal))) {
              const vLK = Number(lkVal);
              const lkStr = vLK >= -0.005 ? `+${fmtNum(Math.max(0, vLK))}` : `-${fmtNum(Math.abs(vLK))}`;
              lkColor = vLK >= -0.005 ? '#15803D' : '#DC2626';
              lkFullText = `Thừa thiếu lũy kế: ${lkStr}`;
            }
          }

          let r4FontSize = isRT && lkFullText ? 12.5 : 13.5;
          const innerW = rightX - titleLeft;
          if (isRT && lkFullText) {
            while (r4FontSize > 10.5) {
              ctx.font = `800 ${r4FontSize}px system-ui, -apple-system, "Segoe UI", sans-serif`;
              if (ctx.measureText(dkLabel).width + ctx.measureText(lkFullText).width <= innerW - 8) break;
              r4FontSize -= 0.5;
            }
          }
          ctx.font = `800 ${r4FontSize}px system-ui, -apple-system, "Segoe UI", sans-serif`;
          ctx.textAlign = 'left';
          ctx.fillStyle = dkColor;
          ctx.fillText(dkLabel, titleLeft, row4Y);

          if (lkFullText) {
            ctx.textAlign = 'right';
            ctx.fillStyle = lkColor;
            ctx.fillText(lkFullText, rightX, row4Y);
          }
          ctx.textAlign = 'left';
        };

        for (const gb of groupBoxes) {
          const b = gb.bucket;
          const datCnt = b.rows.filter((x) => (dungDK ? x.daDatDuBao : x.daDat)).length;

          // Bóng đổ nhẹ + khung trắng bọc nhóm
          ctx.save();
          ctx.shadowColor = 'rgba(15, 23, 42, 0.10)';
          ctx.shadowBlur = 10;
          ctx.shadowOffsetY = 3;
          roundRect(ctx, PAD, y, CW, gb.totalH, 12);
          ctx.fillStyle = '#FFFFFF';
          ctx.fill();
          ctx.restore();

          ctx.save();
          roundRect(ctx, PAD, y, CW, gb.totalH, 12);
          ctx.fillStyle = '#FFFFFF';
          ctx.fill();
          ctx.clip();

          // Thanh tiêu đề màu của nhóm
          ctx.fillStyle = b.palette.header;
          ctx.fillRect(PAD, y, CW, GROUP_HDR_H);
          ctx.fillStyle = b.palette.headerText || '#FFFFFF';
          ctx.font = '800 17px system-ui, -apple-system, "Segoe UI", sans-serif';
          ctx.textAlign = 'left';
          ctx.fillText(`${b.title} (${b.rows.length} môn)`, PAD + 14, y + 27);
          ctx.textAlign = 'right';
          ctx.fillText(`${dungDK ? 'Dự kiến đạt' : 'Đạt'}: ${datCnt}/${b.rows.length} môn`, PAD + CW - 14, y + 27);
          ctx.textAlign = 'left';

          if (!b.rows.length) {
            ctx.fillStyle = '#64748B';
            ctx.font = '600 14px system-ui, -apple-system, sans-serif';
            ctx.textAlign = 'center';
            ctx.fillText('Chưa có môn thi đua nào trong nhóm này.', W / 2, y + GROUP_HDR_H + 38);
            ctx.textAlign = 'left';
          } else {
            b.rows.forEach((r, idx) => {
              const colIdx = idx % COLS;
              const rowIdx = Math.floor(idx / COLS);
              const cardX = PAD + GROUP_PAD + colIdx * (CARD_W + CARD_GAP);
              const cardY = y + GROUP_HDR_H + GROUP_PAD + rowIdx * (CARD_H + CARD_GAP);
              drawProgressCard(r, b.sttStart + idx, cardX, cardY);
            });
          }

          ctx.restore();
          roundRect(ctx, PAD, y, CW, gb.totalH, 12);
          ctx.strokeStyle = '#94A3B8';
          ctx.lineWidth = 1.5;
          ctx.stroke();

          y += gb.totalH + GROUP_GAP;
        }

        return new Promise((resolve) => canvas.toBlob(resolve, 'image/png', 0.96));
      }

      const isDocLayout = savedLayout === 'doc';

      if (isDocLayout) {
        // KIỂU 1: ẢNH DỌC (1 cột dọc toàn chiều ngang W = 1100, giữ nguyên màu sắc & cấu trúc bảng)
        const W = 1100;
        const PAD = 18;
        const CW = W - PAD * 2; // 1064
        const colW = isRT ? [46, 286, 168, 126, 122, 138, 178] : [48, 366, 206, 152, 138, 154];
        const colX = [];
        let cxPos = PAD;
        for (const cw of colW) {
          colX.push(cxPos);
          cxPos += cw;
        }

        const measureCanvas = document.createElement('canvas');
        const mCtx = measureCanvas.getContext('2d');
        mCtx.font = '800 18.5px system-ui, -apple-system, "Segoe UI", sans-serif';
        const measureItem = (r) => {
          const maxW = colW[1] - (r.isStarred ? 40 : 20);
          const lines = wrapCanvasLines(mCtx, r.tenNganhHang, maxW, 3);
          const h = Math.max(56, lines.length * 24 + 20);
          return { lines, h };
        };

        const renderList = [];
        let bodyRowsH = 0;
        const tblHeadH = 54;
        const groupH = 46;
        if (!rows.length) {
          bodyRowsH = 58;
        } else if (compBuckets && compBuckets.length > 0) {
          for (const b of compBuckets) {
            renderList.push({ kind: 'group', bucket: b, h: groupH });
            bodyRowsH += groupH;
            b.rows.forEach((r, idx) => {
              const m = measureItem(r);
              renderList.push({ kind: 'row', stt: b.sttStart + idx, item: r, ...m });
              bodyRowsH += m.h;
            });
          }
        } else {
          rows.forEach((r, idx) => {
            const m = measureItem(r);
            renderList.push({ kind: 'row', stt: idx + 1, item: r, ...m });
            bodyRowsH += m.h;
          });
        }

        const empRows = buildCompetitionEmpRowsForCanvas(duLieu, caiDat, isRT);
        const metricOf = (r) => (dungDK ? Number(r.phanTramDuBao || 0) : Number(r.phanTramHT || 0));
        const canDichCount = rows.filter((r) => { const p = metricOf(r); return p >= 85 && p < 99.995; }).slice(0, 3).length;
        const nguyCoCount = rows.filter((r) => metricOf(r) < 50).slice(0, 3).length;
        const topH = measureDmxDashboardTopCanvas({ empCount: empRows.length, canDichCount, nguyCoCount });
        const tableH = tblHeadH + bodyRowsH;
        const H = topH + tableH + 18;

        const canvas = document.createElement('canvas');
        canvas.width = W * 2;
        canvas.height = H * 2;
        const ctx = canvas.getContext('2d');
        ctx.scale(2, 2);

        ctx.fillStyle = '#DFE7F2';
        ctx.fillRect(0, 0, W, H);

        const logoImg = await loadDmxLogoImage();
        const isEvent =
          Array.isArray(caiDat?.danhSachEvent) &&
          caiDat.danhSachEvent.some(
            (ev) => ngay && ev?.ngayBatDau && ev?.ngayKetThuc && ngay >= String(ev.ngayBatDau).slice(0, 10) && ngay <= String(ev.ngayKetThuc).slice(0, 10)
          );

        const y = drawDmxDashboardTopCanvas(ctx, {
          W,
          PAD,
          storeName: storeName || storeUpper,
          ngayVN,
          capNhatLuc,
          ov,
          rows,
          empRows,
          isRT,
          dungDK,
          isEvent,
          logoImg,
        });

        ctx.save();
        ctx.shadowColor = 'rgba(15, 23, 42, 0.11)';
        ctx.shadowBlur = 14;
        ctx.shadowOffsetY = 4;
        roundRect(ctx, PAD, y, CW, tableH, 12);
        ctx.fillStyle = '#FFFFFF';
        ctx.fill();
        ctx.restore();

        ctx.save();
        roundRect(ctx, PAD, y, CW, tableH, 12);
        ctx.fillStyle = '#FFFFFF';
        ctx.fill();
        ctx.clip();

        ctx.fillStyle = '#DCE6F2';
        ctx.fillRect(PAD, y, CW, tblHeadH);
        ctx.fillStyle = '#0F172A';
        ctx.font = '800 18px system-ui, -apple-system, "Segoe UI", sans-serif';
        const headLabels = isRT
          ? [
              { txt: 'STT', align: 'center', x: colX[0] + colW[0] / 2 },
              { txt: 'Môn thi đua', align: 'left', x: colX[1] + 10 },
              { txt: 'Thực hiện / Target', align: 'center', x: colX[2] + colW[2] / 2 },
              { txt: 'Thừa thiếu', align: 'center', x: colX[3] + colW[3] / 2 },
              { txt: 'Hoàn thành', align: 'center', x: colX[4] + colW[4] / 2 },
              { txt: 'DK cuối ngày', align: 'center', x: colX[5] + colW[5] / 2 },
              { txt: 'Thừa thiếu lũy kế', align: 'center', x: colX[6] + colW[6] / 2 },
            ]
          : [
              { txt: 'STT', align: 'center', x: colX[0] + colW[0] / 2 },
              { txt: 'Môn thi đua', align: 'left', x: colX[1] + 12 },
              { txt: 'Thực hiện / Target', align: 'center', x: colX[2] + colW[2] / 2 },
              { txt: 'Thừa thiếu', align: 'center', x: colX[3] + colW[3] / 2 },
              { txt: 'Hoàn thành', align: 'center', x: colX[4] + colW[4] / 2 },
              { txt: 'DK cuối tháng', align: 'center', x: colX[5] + colW[5] / 2 },
            ];
        headLabels.forEach((hl, idx) => {
          ctx.textAlign = hl.align;
          ctx.fillText(hl.txt, hl.x, y + 34);
          if (idx < headLabels.length - 1) {
            ctx.strokeStyle = 'rgba(100,116,139,0.55)';
            ctx.lineWidth = 1.1;
            ctx.beginPath();
            ctx.moveTo(colX[idx] + colW[idx], y + 4);
            ctx.lineTo(colX[idx] + colW[idx], y + tblHeadH - 4);
            ctx.stroke();
          }
        });
        ctx.fillStyle = '#64748B';
        ctx.fillRect(PAD, y + tblHeadH - 1.8, CW, 1.8);
        ctx.textAlign = 'left';

        let ry = y + tblHeadH;
        if (!rows.length) {
          ctx.fillStyle = '#64748B';
          ctx.font = '600 15px system-ui, -apple-system, sans-serif';
          ctx.textAlign = 'center';
          ctx.fillText('Chưa có môn thi đua nào trong danh sách.', W / 2, ry + 35);
          ctx.textAlign = 'left';
        } else {
          let visualIdx = 0;
          for (const entry of renderList) {
            if (entry.kind === 'group') {
              const b = entry.bucket;
              const datCnt = b.rows.filter((x) => (dungDK ? x.daDatDuBao : x.daDat)).length;
              ctx.fillStyle = b.palette.header;
              ctx.fillRect(PAD, ry, CW, entry.h);
              ctx.fillStyle = b.palette.headerText || '#FFFFFF';
              ctx.font = '800 18px system-ui, -apple-system, "Segoe UI", sans-serif';
              ctx.fillText(`${b.title} (${b.rows.length} môn)`, PAD + 14, ry + 30);
              ctx.textAlign = 'right';
              ctx.fillText(`${dungDK ? 'ĐK đạt' : 'Đạt'}: ${datCnt}/${b.rows.length} môn`, PAD + CW - 14, ry + 30);
              ctx.textAlign = 'left';
              ry += entry.h;
              continue;
            }
            const { stt, item: r, lines, h } = entry;
            const isAchieved = r.daDatDuBao || r.daDat;
            ctx.fillStyle = isAchieved ? '#E4F8EC' : (visualIdx % 2 === 0 ? '#FFFFFF' : '#F1F5F9');
            visualIdx += 1;
            ctx.fillRect(PAD, ry, CW, h);
            if (isAchieved) {
              ctx.fillStyle = '#16A34A';
              ctx.fillRect(PAD, ry, 4, h);
            }

            const midY = ry + h / 2 + 6.5;
            ctx.fillStyle = '#334155';
            ctx.font = '700 18px system-ui, -apple-system, sans-serif';
            ctx.textAlign = 'center';
            ctx.fillText(String(stt), colX[0] + colW[0] / 2, midY);
            ctx.textAlign = 'left';

            const lineStep = 24;
            const startY = ry + (h - (lines.length - 1) * lineStep) / 2 + 6.5;
            ctx.fillStyle = r.isStarred ? '#DC2626' : '#0F172A';
            ctx.font = '800 18.5px system-ui, -apple-system, "Segoe UI", sans-serif';
            lines.forEach((ln, li) => {
              ctx.fillText(r.isStarred && li === 0 ? `★ ${ln}` : ln, colX[1] + 12, startY + li * lineStep);
            });

            ctx.fillStyle = r.thucHien < 0 ? '#DC2626' : '#0F172A';
            fitTextCentered(ctx, `${fmtNum(r.thucHien)} / ${fmtNum(r.target)}`, colX[2] + colW[2] / 2, midY, colW[2] - 12, 18.5, '800', 13);

            const diff = r.thucHien - r.target;
            const diffOk = diff >= -0.005;
            ctx.fillStyle = diffOk ? '#15803D' : '#DC2626';
            fitTextCentered(ctx, diffOk ? `+${fmtNum(Math.max(0, diff))}` : `-${fmtNum(Math.abs(diff))}`, colX[3] + colW[3] / 2, midY, colW[3] - 12, 18.5, '800', 13);

            ctx.fillStyle = r.phanTramHT >= 100 ? '#15803D' : r.phanTramHT >= 85 ? '#B45309' : '#DC2626';
            fitTextCentered(ctx, fmtPct(r.phanTramHT), colX[4] + colW[4] / 2, midY, colW[4] - 10, 19, '800', 13);

            const dkVal = r.phanTramDuBao;
            ctx.fillStyle = dkVal >= 100 ? '#15803D' : dkVal >= 85 ? '#B45309' : '#DC2626';
            fitTextCentered(ctx, `${Math.round(dkVal)}%${r.daDatDuBao ? ' ✓' : ''}`, colX[5] + colW[5] / 2, midY, colW[5] - 10, 19, '800', 13);

            if (isRT) {
              const colMid = colX[6] + colW[6] / 2;
              const unitTxt = '';
              if (r.lkThuaThieuSauRT !== null && r.lkThuaThieuSauRT !== undefined) {
                const vLK = r.lkThuaThieuSauRT;
                const lkOk = vLK >= -0.005;
                ctx.fillStyle = lkOk ? '#15803D' : '#DC2626';
                fitTextCentered(ctx, lkOk ? `+${fmtNum(Math.max(0, vLK))}${unitTxt}` : `-${fmtNum(Math.abs(vLK))}${unitTxt}`, colMid, midY, colW[6] - 12, 18, '800', 13);
              } else {
                ctx.fillStyle = '#64748B';
                ctx.font = '700 18px system-ui, -apple-system, sans-serif';
                ctx.textAlign = 'center';
                ctx.fillText('—', colMid, midY);
              }
            }

            ctx.textAlign = 'left';
            ctx.strokeStyle = 'rgba(148, 163, 184, 0.55)';
            ctx.lineWidth = 1;
            for (let k = 0; k < colW.length - 1; k++) {
              const vx = colX[k] + colW[k];
              ctx.beginPath();
              ctx.moveTo(vx, ry);
              ctx.lineTo(vx, ry + h);
              ctx.stroke();
            }
            ctx.strokeStyle = '#CBD5E1';
            ctx.lineWidth = 1.2;
            ctx.beginPath();
            ctx.moveTo(PAD, ry + h - 0.6);
            ctx.lineTo(PAD + CW, ry + h - 0.6);
            ctx.stroke();
            ry += h;
          }
        }
        ctx.restore();

        roundRect(ctx, PAD, y, CW, tableH, 12);
        ctx.strokeStyle = '#94A3B8';
        ctx.lineWidth = 1.8;
        ctx.stroke();

        return new Promise((resolve) => canvas.toBlob(resolve, 'image/png', 0.96));
      }

      // KIỂU 2: Bố cục 2x2 Bento: luôn đảm bảo đủ 3 bảng (Góc trên phải = Bảng 1, Đáy trái = Bảng 2, Đáy phải = Bảng 3)
      const splitEvenlyIntoCards = (list, count, sttStart, titleBase = '', palette = null) => {
        const out = [];
        let offset = 0;
        for (let ci = 0; ci < count; ci++) {
          const remaining = list.length - offset;
          const cnt = remaining > 0 ? Math.ceil(remaining / (count - ci)) : 0;
          out.push({
            title: titleBase ? `${titleBase} (${ci + 1}/${count})` : '',
            palette,
            rows: list.slice(offset, offset + cnt),
            sttStart: sttStart + offset,
          });
          offset += cnt;
        }
        return out;
      };

      let tableCards = [];
      if (!rows.length) {
        tableCards = [
          { title: '', palette: null, rows: [], sttStart: 1 },
          { title: '', palette: null, rows: [], sttStart: 1 },
          { title: '', palette: null, rows: [], sttStart: 1 },
        ];
      } else if (compBuckets && compBuckets.length > 0) {
        if (compBuckets.length === 1) {
          const b = compBuckets[0];
          tableCards = splitEvenlyIntoCards(b.rows, 3, b.sttStart, b.title, b.palette);
        } else if (compBuckets.length === 2) {
          // Tách nhóm nhiều môn hơn thành 2 phần để đủ 3 bảng cân đối trong lưới 2x2
          const [b0, b1] = compBuckets;
          if (b0.rows.length >= b1.rows.length) {
            tableCards = [...splitEvenlyIntoCards(b0.rows, 2, b0.sttStart, b0.title, b0.palette), b1];
          } else {
            tableCards = [b0, ...splitEvenlyIntoCards(b1.rows, 2, b1.sttStart, b1.title, b1.palette)];
          }
        } else {
          tableCards = compBuckets;
        }
      } else {
        // Không chia nhóm: luôn tự động chia đều toàn bộ môn thành đúng 3 bảng
        tableCards = splitEvenlyIntoCards(rows, 3, 1, '', null);
      }

      const PAD = 18;
      const CARD_GAP = 16;
      const HDR_H = 92;
      // Mỗi nửa chiều ngang rộng 964px -> 2 cột + khe 16 + lề 36 = 1980px (scale 2x = 3960px, chuẩn sắc nét & an toàn iOS Safari)
      const colW = isRT ? [40, 234, 152, 112, 112, 128, 186] : [44, 316, 186, 138, 130, 150];
      const cardW = colW.reduce((a, b) => a + b, 0); // 964
      const W = PAD * 2 + cardW * 2 + CARD_GAP; // 1980

      const nameFontSize = 17.5;
      const numFontSize = 17.5;
      const pctFontSize = 18;
      const headFontSize = isRT ? 15.5 : 16.5;
      const lineStep = 23;
      const minRowH = 52;
      const tblHeadH = 48;
      const groupH = 44;

      // Đo chiều cao động từng dòng trong mỗi card
      const measureCanvas = document.createElement('canvas');
      const mCtx = measureCanvas.getContext('2d');
      mCtx.font = `800 ${nameFontSize}px system-ui, -apple-system, "Segoe UI", sans-serif`;
      const measureItem = (r) => {
        const padLeft = r.isStarred ? 34 : 18;
        const lines = wrapCanvasLines(mCtx, r.tenNganhHang, Math.max(80, colW[1] - padLeft), 3);
        const h = Math.max(minRowH, lines.length * lineStep + 18);
        return { lines, h };
      };

      const preparedCards = tableCards.map((card) => {
        const hasGrp = Boolean(card.title && card.palette);
        const measuredRows = card.rows.map((r, idx) => ({
          stt: card.sttStart + idx,
          item: r,
          ...measureItem(r),
        }));
        const rowsH = measuredRows.length ? measuredRows.reduce((s, m) => s + m.h, 0) : 58;
        const totalH = (hasGrp ? groupH : 0) + tblHeadH + rowsH;
        return { ...card, hasGrp, measuredRows, totalH };
      });

      const topRightCard = preparedCards[0] || null;
      const bottomCards = preparedCards.slice(1);
      const bottomBands = [];
      for (let i = 0; i < bottomCards.length; i += 2) {
        const slice = bottomCards.slice(i, i + 2);
        const bandH = Math.max(...slice.map((c) => c.totalH));
        bottomBands.push({ cards: slice, bandH });
      }

      const empRows = buildCompetitionEmpRowsForCanvas(duLieu, caiDat, isRT);
      const metricOf = (r) => (dungDK ? Number(r.phanTramDuBao || 0) : Number(r.phanTramHT || 0));
      const canDichCount = rows.filter((r) => { const p = metricOf(r); return p >= 85 && p < 99.995; }).slice(0, 3).length;
      const nguyCoCount = rows.filter((r) => metricOf(r) < 50).slice(0, 3).length;
      const topLeftBodyH = measureDmxDashboardTopCanvas({ empCount: empRows.length, canDichCount, nguyCoCount }) - (HDR_H + 14) + 12;
      const topRightBodyH = topRightCard ? topRightCard.totalH : 0;
      const topBandH = Math.max(topLeftBodyH, topRightBodyH);
      const firstBandBottomY = HDR_H + 14 + topBandH + CARD_GAP;
      const bottomTablesH =
        bottomBands.reduce((s, b) => s + b.bandH, 0) + Math.max(0, bottomBands.length - 1) * CARD_GAP;
      const H = firstBandBottomY + (bottomBands.length > 0 ? bottomTablesH + 18 : 6);

      const scale = 2;
      const canvas = document.createElement('canvas');
      canvas.width = Math.round(W * scale);
      canvas.height = Math.round(H * scale);
      const ctx = canvas.getContext('2d');
      ctx.scale(scale, scale);

      // Nền xanh xám mát để 4 ô của lưới 2x2 nổi bật rõ rệt
      ctx.fillStyle = '#DFE7F2';
      ctx.fillRect(0, 0, W, H);

      const logoImg = await loadDmxLogoImage();
      const isEvent =
        Array.isArray(caiDat?.danhSachEvent) &&
        caiDat.danhSachEvent.some(
          (ev) => ngay && ev?.ngayBatDau && ev?.ngayKetThuc && ngay >= String(ev.ngayBatDau).slice(0, 10) && ngay <= String(ev.ngayKetThuc).slice(0, 10)
        );

      // 1. Header Banner full width + Góc trên bên trái đóng khung thẻ trắng đồng bộ chiều cao topBandH
      drawDmxDashboardTopCanvas(ctx, {
        W,
        PAD,
        bodyW: cardW,
        frameH: topBandH,
        storeName: storeName || storeUpper,
        ngayVN,
        capNhatLuc,
        ov,
        rows,
        empRows,
        isRT,
        dungDK,
        isEvent,
        logoImg,
      });

      // Helper vẽ 1 card bảng môn thi đua (giữ nguyên màu sắc & cấu trúc 6/7 cột, tăng độ rõ hàng & lưới ô)
      const headTitles = isRT
        ? ['STT', 'Môn thi đua', 'Thực hiện / Target', 'Thừa thiếu', 'Hoàn thành', 'DK cuối ngày', 'Thừa thiếu lũy kế']
        : ['STT', 'Môn thi đua', 'Thực hiện / Target', 'Thừa thiếu', 'Hoàn thành', 'DK cuối tháng'];

      const drawCompetitionCard = (card, cardX, cardY, equalBoxH = null) => {
        const cardH = Math.max(card.totalH, equalBoxH || 0);
        const colX = [];
        let cxPos = cardX;
        for (const cw of colW) {
          colX.push(cxPos);
          cxPos += cw;
        }

        // Bóng đổ nhẹ giúp từng ô trong lưới 2x2 tách biệt rõ ràng
        ctx.save();
        ctx.shadowColor = 'rgba(15, 23, 42, 0.11)';
        ctx.shadowBlur = 14;
        ctx.shadowOffsetY = 4;
        roundRect(ctx, cardX, cardY, cardW, cardH, 14);
        ctx.fillStyle = '#FFFFFF';
        ctx.fill();
        ctx.restore();

        ctx.save();
        roundRect(ctx, cardX, cardY, cardW, cardH, 14);
        ctx.fillStyle = '#FFFFFF';
        ctx.fill();
        ctx.clip();

        let ry = cardY;

        // Tiêu đề nhóm màu (nếu có chia nhóm)
        if (card.hasGrp) {
          const datCnt = card.rows.filter((x) => (dungDK ? x.daDatDuBao : x.daDat)).length;
          const leftTxt = `${card.title} (${card.rows.length} môn)`;
          const rightTxt = `${dungDK ? 'ĐK đạt' : 'Đạt'}: ${datCnt}/${card.rows.length} môn`;
          ctx.fillStyle = card.palette.header;
          ctx.fillRect(cardX, ry, cardW, groupH);
          ctx.fillStyle = card.palette.headerText || '#FFFFFF';
          ctx.font = '800 17px system-ui, -apple-system, "Segoe UI", sans-serif';
          const rightW = ctx.measureText(rightTxt).width + 20;
          const maxLeftW = Math.max(120, cardW - rightW - 24);
          let drawLeft = leftTxt;
          while (drawLeft.length > 6 && ctx.measureText(drawLeft).width > maxLeftW) {
            drawLeft = `${drawLeft.slice(0, -2)}…`;
          }
          ctx.textAlign = 'left';
          ctx.fillText(drawLeft, cardX + 14, ry + Math.round(groupH * 0.67));
          ctx.textAlign = 'right';
          ctx.fillText(rightTxt, cardX + cardW - 14, ry + Math.round(groupH * 0.67));
          ctx.textAlign = 'left';
          ry += groupH;
        }

        // Header cột trung tính #DCE6F2 rõ nét + vạch ngăn đậm hơn
        ctx.fillStyle = '#DCE6F2';
        ctx.fillRect(cardX, ry, cardW, tblHeadH);
        ctx.fillStyle = '#0F172A';
        headTitles.forEach((txt, idx) => {
          const align = idx === 1 ? 'left' : 'center';
          const tx = idx === 1 ? colX[1] + 10 : colX[idx] + colW[idx] / 2;
          if (align === 'left') {
            ctx.textAlign = 'left';
            ctx.font = `800 ${headFontSize}px system-ui, -apple-system, "Segoe UI", sans-serif`;
            ctx.fillText(txt, tx, ry + Math.round(tblHeadH * 0.64));
          } else {
            fitTextCentered(ctx, txt, tx, ry + Math.round(tblHeadH * 0.64), colW[idx] - 8, headFontSize, '800', 11.5);
          }
          if (idx < headTitles.length - 1) {
            ctx.strokeStyle = 'rgba(100,116,139,0.55)';
            ctx.lineWidth = 1.1;
            ctx.beginPath();
            ctx.moveTo(colX[idx] + colW[idx], ry + 4);
            ctx.lineTo(colX[idx] + colW[idx], ry + tblHeadH - 4);
            ctx.stroke();
          }
        });
        ctx.fillStyle = '#64748B';
        ctx.fillRect(cardX, ry + tblHeadH - 1.8, cardW, 1.8);
        ctx.textAlign = 'left';
        ry += tblHeadH;

        // Các dòng môn thi đua (xen kẽ trắng / xanh nhạt #F1F5F9, dòng đạt có vạch xanh trái)
        if (!card.measuredRows.length) {
          ctx.fillStyle = '#64748B';
          ctx.font = '600 15px system-ui, -apple-system, sans-serif';
          ctx.textAlign = 'center';
          ctx.fillText('Chưa có môn thi đua nào trong danh sách.', cardX + cardW / 2, ry + 35);
          ctx.textAlign = 'left';
        } else {
          card.measuredRows.forEach((entry, rIdx) => {
            const { stt, item: r, lines, h } = entry;
            const isAchieved = r.daDatDuBao || r.daDat;
            ctx.fillStyle = isAchieved ? '#E4F8EC' : (rIdx % 2 === 0 ? '#FFFFFF' : '#F1F5F9');
            ctx.fillRect(cardX, ry, cardW, h);

            if (isAchieved) {
              ctx.fillStyle = '#16A34A';
              ctx.fillRect(cardX, ry, 4, h);
            }

            const midY = ry + h / 2 + 6;

            // Cột 0: STT
            ctx.fillStyle = '#334155';
            ctx.font = `700 ${numFontSize}px system-ui, -apple-system, sans-serif`;
            ctx.textAlign = 'center';
            ctx.fillText(String(stt), colX[0] + colW[0] / 2 + (isAchieved ? 1 : 0), midY);
            ctx.textAlign = 'left';

            // Cột 1: Tên môn thi đua
            const startY = ry + (h - (lines.length - 1) * lineStep) / 2 + 6;
            ctx.fillStyle = r.isStarred ? '#DC2626' : '#0F172A';
            ctx.font = `800 ${nameFontSize}px system-ui, -apple-system, "Segoe UI", sans-serif`;
            lines.forEach((ln, li) => {
              const txt = r.isStarred && li === 0 ? `★ ${ln}` : ln;
              ctx.fillText(txt, colX[1] + 10, startY + li * lineStep);
            });

            // Cột 2: Thực hiện / Target
            ctx.fillStyle = r.thucHien < 0 ? '#DC2626' : '#0F172A';
            fitTextCentered(
              ctx,
              `${fmtNum(r.thucHien)} / ${fmtNum(r.target)}`,
              colX[2] + colW[2] / 2,
              midY,
              colW[2] - 10,
              numFontSize,
              '800',
              12
            );

            // Cột 3: Thừa thiếu
            const diff = r.thucHien - r.target;
            const diffOk = diff >= -0.005;
            ctx.fillStyle = diffOk ? '#15803D' : '#DC2626';
            fitTextCentered(
              ctx,
              diffOk ? `+${fmtNum(Math.max(0, diff))}` : `-${fmtNum(Math.abs(diff))}`,
              colX[3] + colW[3] / 2,
              midY,
              colW[3] - 10,
              numFontSize,
              '800',
              12
            );

            // Cột 4: Hoàn thành (%)
            const htClr = r.phanTramHT >= 100 ? '#15803D' : r.phanTramHT >= 85 ? '#B45309' : '#DC2626';
            ctx.fillStyle = htClr;
            fitTextCentered(ctx, fmtPct(r.phanTramHT), colX[4] + colW[4] / 2, midY, colW[4] - 8, pctFontSize, '800', 12.5);

            // Cột 5: DK cuối ngày / DK cuối tháng (có pill nền nhẹ dễ quét mắt)
            const dkOk = r.daDatDuBao;
            const dkVal = r.phanTramDuBao;
            const dkClr = dkVal >= 100 ? '#15803D' : dkVal >= 85 ? '#B45309' : '#DC2626';
            const dkPillBg = dkVal >= 100 ? '#DCFCE7' : dkVal >= 85 ? '#FEF3C7' : null;
            if (dkPillBg) {
              const pw = colW[5] - 14;
              const ph = 30;
              roundRect(ctx, colX[5] + 7, ry + (h - ph) / 2, pw, ph, 15);
              ctx.fillStyle = dkPillBg;
              ctx.fill();
            }
            ctx.fillStyle = dkClr;
            fitTextCentered(
              ctx,
              `${Math.round(dkVal)}%${dkOk ? ' ✓' : ''}`,
              colX[5] + colW[5] / 2,
              midY,
              colW[5] - 12,
              pctFontSize,
              '800',
              12.5
            );

            // Cột 6 (chỉ có ở Realtime): Thừa thiếu lũy kế (không nền pill — số dương xanh lá, số âm đỏ)
            if (isRT) {
              const colMid = colX[6] + colW[6] / 2;
              const unitTxt = '';
              if (r.lkThuaThieuSauRT !== null && r.lkThuaThieuSauRT !== undefined) {
                const vLK = r.lkThuaThieuSauRT;
                const lkOk = vLK >= -0.005;
                ctx.fillStyle = lkOk ? '#15803D' : '#DC2626';
                fitTextCentered(
                  ctx,
                  lkOk ? `+${fmtNum(Math.max(0, vLK))}${unitTxt}` : `-${fmtNum(Math.abs(vLK))}${unitTxt}`,
                  colMid,
                  midY,
                  colW[6] - 10,
                  numFontSize,
                  '800',
                  12
                );
              } else {
                ctx.fillStyle = '#64748B';
                ctx.font = `700 ${numFontSize}px system-ui, -apple-system, sans-serif`;
                ctx.textAlign = 'center';
                ctx.fillText('—', colMid, midY);
              }
            }

            ctx.textAlign = 'left';
            // Đường kẻ cột & hàng sắc nét
            ctx.strokeStyle = 'rgba(148, 163, 184, 0.55)';
            ctx.lineWidth = 1;
            for (let k = 0; k < colW.length - 1; k++) {
              const vx = colX[k] + colW[k];
              ctx.beginPath();
              ctx.moveTo(vx, ry);
              ctx.lineTo(vx, ry + h);
              ctx.stroke();
            }
            ctx.strokeStyle = '#CBD5E1';
            ctx.lineWidth = 1.2;
            ctx.beginPath();
            ctx.moveTo(cardX, ry + h - 0.6);
            ctx.lineTo(cardX + cardW, ry + h - 0.6);
            ctx.stroke();

            ry += h;
          });
        }

        ctx.restore();

        // Viền khung card 2x2 sắc nét
        roundRect(ctx, cardX, cardY, cardW, cardH, 14);
        ctx.strokeStyle = '#94A3B8';
        ctx.lineWidth = 1.8;
        ctx.stroke();
      };

      // 2. Góc trên bên phải: Nhóm môn 1 (bằng đúng chiều cao topBandH với ô Trái)
      if (topRightCard) {
        drawCompetitionCard(topRightCard, PAD + cardW + CARD_GAP, HDR_H + 14, topBandH);
      }

      // 3. Hàng dưới đáy: 2 nhóm môn nằm ngang cạnh nhau (bằng đúng chiều cao band.bandH)
      let bandY = firstBandBottomY;
      for (const band of bottomBands) {
        band.cards.forEach((card, ci) => {
          const cardX = PAD + ci * (cardW + CARD_GAP);
          drawCompetitionCard(card, cardX, bandY, band.bandH);
        });
        bandY += band.bandH + CARD_GAP;
      }

      return new Promise((resolve) => canvas.toBlob(resolve, 'image/png', 0.96));
    }

    /* ---------- 3. XUẤT ẢNH XẾP HẠNG NHÂN VIÊN & SỨC KHỎE ĐỘI NGŨ (GIỐNG APP iOS) ---------- */
    const W = 1120;
    const PAD = 20;
    const CW = W - PAD * 2;
    let rows = [];
    let title = '';
    let subtitle = '';
    let kpiCards = [];

    if (isStaff) {
      const rk = computeEmployeeRanking(duLieu, caiDat, { realtime: isRT });
      rows = rk.rows;
      title = isRT
        ? `⚡ BẢNG DOANH THU NHÂN VIÊN — REALTIME (${rows.length} NV)`
        : `🏆 BẢNG XẾP HẠNG NHÂN VIÊN — LŨY KẾ (${rows.length} NV • ${rk.soMonThang} MÔN)`;
      subtitle = rk.targetMoiNV > 0 ? `Target doanh thu/NV: ${fmtNum(rk.targetMoiNV)} tr` : '';
      const tongGio = rows.reduce((s, r) => s + num(r.gioCongTaiST), 0);
      const tongHT = rows.reduce((s, r) => s + num(r.gioCongHoTro), 0);
      kpiCards = [
        {
          label: '🎯 TARGET DT / NV',
          mainVal: rk.targetMoiNV > 0 ? `${fmtNum(rk.targetMoiNV)} tr` : '--',
          subVal: `${rows.length} nhân viên`,
          accentColor: '#17A34A',
          headerTint: '#E8F7EE',
          gradFrom: '#17A34A',
          gradTo: '#056E47',
        },
        {
          label: isRT ? '💰 TỔNG DT QĐ (RT)' : '💰 TỔNG DT QĐ (LK)',
          mainVal: `${fmtNum(rk.tongDTQD)} tr`,
          subVal: `Tổng đơn: ${fmtNum(rk.tongSL, 0)}`,
          accentColor: '#4F46E5',
          headerTint: '#EEF2FF',
          gradFrom: '#4F46E5',
          gradTo: '#3730A3',
        },
        {
          label: '📊 % HT THI ĐUA TB',
          mainVal: fmtPct(rk.tbHT),
          subVal: `${rk.soMonThang} môn thi đua`,
          accentColor: '#0284C7',
          headerTint: '#E6F4FE',
          mainColor: '#0F172A',
        },
        {
          label: isRT ? '📦 TỔNG SỐ LƯỢNG' : '⏱ GIỜ CÔNG TẠI ST',
          mainVal: isRT ? fmtNum(rk.tongSL, 0) : `${fmtNum(tongGio, 1)}h`,
          subVal: isRT ? 'Đơn hàng trong ngày' : `Hỗ trợ: ${fmtNum(tongHT, 1)}h`,
          accentColor: '#F59E0B',
          headerTint: '#FEF6E4',
          mainColor: '#0F172A',
        },
      ];
    } else {
      const hl = computeTeamHealthReport({}, ngay, duLieu, caiDat);
      rows = hl.rows;
      title = `💚 HỒ SƠ SỨC KHỎE ĐỘI NGŨ (${rows.length} NV)`;
      subtitle = `Khỏe: ${hl.khoeCount} NV  •  Trung bình: ${hl.tbCount} NV  •  Cần bứt tốc: ${hl.yeuCount} NV`;
      kpiCards = [
        {
          label: '💚 SỨC KHỎE TB',
          mainVal: fmtPct(hl.tbDiemDoiNgu),
          subVal: `${rows.length} nhân viên`,
          accentColor: '#17A34A',
          headerTint: '#E8F7EE',
          gradFrom: '#17A34A',
          gradTo: '#056E47',
        },
        {
          label: '🟢 NHÓM KHỎE',
          mainVal: `${hl.khoeCount} NV`,
          subVal: 'Từ 70% trở lên',
          accentColor: '#16A34A',
          headerTint: '#E8F7EE',
          mainColor: '#15803D',
        },
        {
          label: '🟡 TRUNG BÌNH',
          mainVal: `${hl.tbCount} NV`,
          subVal: 'Từ 45% đến dưới 70%',
          accentColor: '#F59E0B',
          headerTint: '#FEF6E4',
          mainColor: '#B45309',
        },
        {
          label: '🔴 CẦN BỨT TỐC',
          mainVal: `${hl.yeuCount} NV`,
          subVal: 'Dưới 45%',
          accentColor: '#DC2626',
          headerTint: '#FEE2E2',
          mainColor: '#DC2626',
        },
      ];
    }

    const bannerH = 112;
    const kpiH = 108;
    const tblHeadH = 44;
    const rowH = 54;
    const bodyRows = Math.max(1, rows.length);
    const bodyH = bodyRows * rowH;
    const H = bannerH + 14 + kpiH + 14 + tblHeadH + bodyH + 40;

    const canvas = document.createElement('canvas');
    canvas.width = W * 2;
    canvas.height = H * 2;
    const ctx = canvas.getContext('2d');
    ctx.scale(2, 2);

    ctx.fillStyle = '#DFE7F2';
    ctx.fillRect(0, 0, W, H);

    drawAppBannerCanvas(ctx, {
      W,
      kicker: `${storeUpper}  •  Ngày ${ngayVN}${capNhatLuc ? `  •  Cập nhật: ${capNhatLuc}` : ''}`,
      title,
      subtitle,
    });

    // 4 thẻ KPI lớn phía trên bảng nhân viên
    let y = bannerH + 14;
    const kGap = 10;
    const kW = (CW - kGap * 3) / 4;
    kpiCards.forEach((c, idx) => {
      drawAppMetricCardCanvas(ctx, {
        x: PAD + idx * (kW + kGap),
        y,
        w: kW,
        h: kpiH,
        ...c,
      });
    });

    // Bảng nhân viên chia khung cột/hàng sắc nét
    y += kpiH + 14;
    const staffColSeps = [PAD + 76, PAD + 354, PAD + 576, PAD + 692, PAD + 936];
    ctx.save();
    ctx.shadowColor = 'rgba(15, 23, 42, 0.11)';
    ctx.shadowBlur = 14;
    ctx.shadowOffsetY = 4;
    roundRect(ctx, PAD, y, CW, tblHeadH + bodyH, 12);
    ctx.fillStyle = '#FFFFFF';
    ctx.fill();
    ctx.restore();

    ctx.save();
    roundRect(ctx, PAD, y, CW, tblHeadH + bodyH, 12);
    ctx.fillStyle = '#FFFFFF';
    ctx.fill();
    ctx.clip();

    ctx.fillStyle = '#FFD914';
    ctx.fillRect(PAD, y, CW, tblHeadH);
    ctx.strokeStyle = 'rgba(15, 23, 42, 0.22)';
    ctx.lineWidth = 1.1;
    staffColSeps.forEach((vx) => {
      ctx.beginPath();
      ctx.moveTo(vx, y + 4);
      ctx.lineTo(vx, y + tblHeadH - 4);
      ctx.stroke();
    });
    ctx.fillStyle = '#0F172A';
    ctx.fillRect(PAD, y + tblHeadH - 1.5, CW, 1.5);

    ctx.fillStyle = '#0F172A';
    ctx.font = '800 13px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText('HẠNG', PAD + 16, y + 27);
    ctx.fillText('NHÂN VIÊN', PAD + 86, y + 27);
    ctx.fillText('DOANH THU QĐ', PAD + 365, y + 27);
    ctx.fillText('% HT DT', PAD + 590, y + 27);
    ctx.fillText(isHealth ? 'ĐIỂM SỨC KHỎE' : '% HT THI ĐUA TB', PAD + 705, y + 27);
    ctx.fillText('SỐ MÔN ĐẠT', PAD + 950, y + 27);

    let ry = y + tblHeadH;
    const topBgs = ['#FEF9C3', '#ECFDF5', '#FFEDD5'];
    const botBgs = ['#FEE2E2', '#FEECEC', '#FEF2F2'];

    if (rows.length === 0) {
      ctx.fillStyle = '#64748B';
      ctx.font = '600 15px system-ui, -apple-system, sans-serif';
      ctx.fillText('Chưa có dữ liệu nhân viên cho ngày đã chọn.', PAD + 24, ry + 32);
    } else {
      rows.forEach((r, idx) => {
        ctx.fillStyle = r.isTop
          ? topBgs[Math.min(idx, 2)]
          : r.isBottom
          ? botBgs[Math.min(r.fromBottom, 2)]
          : idx % 2 === 1
          ? '#F1F5F9'
          : '#FFFFFF';
        ctx.fillRect(PAD, ry, CW, rowH);

        ctx.fillStyle = r.isTop ? '#16A34A' : r.isBottom ? '#DC2626' : '#93C5FD';
        ctx.fillRect(PAD, ry, 5, rowH);

        // Vạch chia cột & dòng sắc nét
        ctx.strokeStyle = 'rgba(148, 163, 184, 0.55)';
        ctx.lineWidth = 1;
        staffColSeps.forEach((vx) => {
          ctx.beginPath();
          ctx.moveTo(vx, ry);
          ctx.lineTo(vx, ry + rowH);
          ctx.stroke();
        });
        ctx.strokeStyle = '#CBD5E1';
        ctx.lineWidth = 1.2;
        ctx.beginPath();
        ctx.moveTo(PAD, ry + rowH - 0.6);
        ctx.lineTo(PAD + CW, ry + rowH - 0.6);
        ctx.stroke();

        ctx.fillStyle = '#0F172A';
        ctx.font = '800 15px system-ui, -apple-system, sans-serif';
        ctx.fillText(r.medalText || `#${r.hang}`, PAD + 16, ry + 33);

        ctx.fillStyle = '#0F172A';
        ctx.font = '800 14.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(r.hoTen || r.maNV, PAD + 86, ry + 24);
        ctx.fillStyle = '#64748B';
        ctx.font = '600 11.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(`id: ${r.maNV}${!isHealth && r.soLuong ? `  •  SL: ${fmtNum(r.soLuong, 0)}` : ''}`, PAD + 86, ry + 43);

        let dtX = PAD + 365;
        if (r.badgeDT) {
          const pw = drawStickerPill(ctx, dtX, ry + 32, r.badgeDT.text, r.badgeDT.isTop ? '#15803D' : '#DC2626', '#FFFFFF', 11);
          dtX += pw + 8;
        }
        ctx.fillStyle = '#15803D';
        ctx.font = '800 15px system-ui, -apple-system, sans-serif';
        ctx.fillText(`${fmtNum(r.dtQD)} tr`, dtX, ry + 32);

        const ptDT = r.phanTramHTDT !== null ? fmtPct(r.phanTramHTDT) : '--';
        ctx.fillStyle = (r.phanTramHTDT || 0) >= 100 ? '#15803D' : (r.phanTramHTDT || 0) >= 80 ? '#B45309' : '#DC2626';
        ctx.font = '800 14.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(ptDT, PAD + 590, ry + 32);

        let tbX = PAD + 705;
        if (!isHealth && r.badgeTB) {
          const pw2 = drawStickerPill(ctx, tbX, ry + 32, r.badgeTB.text, r.badgeTB.isTop ? '#15803D' : '#DC2626', '#FFFFFF', 11);
          tbX += pw2 + 8;
        }
        const metric2 = isHealth ? r.diemSucKhoe : r.phanTramHTTB;
        ctx.fillStyle = metric2 >= 95 ? '#15803D' : metric2 >= 75 ? '#B45309' : '#DC2626';
        ctx.font = '800 14.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(fmtPct(metric2), tbX, ry + 32);

        ctx.fillStyle = '#334155';
        ctx.font = '700 14px system-ui, -apple-system, sans-serif';
        ctx.fillText(`${r.soMonDat}/${r.tongMonGiao} môn`, PAD + 950, ry + 32);

        ry += rowH;
      });
    }
    ctx.restore();

    roundRect(ctx, PAD, y, CW, tblHeadH + bodyH, 12);
    ctx.strokeStyle = '#94A3B8';
    ctx.lineWidth = 1.8;
    ctx.stroke();

    ctx.fillStyle = '#0F3073';
    ctx.font = '800 13.5px system-ui, -apple-system, sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText(storeUpper, W / 2, H - 14);
    ctx.textAlign = 'left';

    return new Promise((resolve) => canvas.toBlob(resolve, 'image/png', 0.96));
  }

  function resolveExportStoreName(storeName, duLieu) {
    const rawStoreName = String(storeName || '').trim();
    const normStore = rawStoreName
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/đ/gi, 'd')
      .toLowerCase()
      .replace(/\s+/g, ' ');
    const isGeneric = !normStore || normStore === 'sieu thi mac dinh' || normStore === 'default' || normStore === 'dmx hub';
    return ((!isGeneric ? rawStoreName : '') || String(duLieu?.thongTinDonVi || '').trim() || rawStoreName || 'ĐIỆN MÁY XANH').toUpperCase();
  }

  /**
   * Xuất ảnh Sức khỏe & Thi đua CHI TIẾT CỦA TỪNG NHÂN VIÊN (chuẩn App iOS & Bot VPS, có tên siêu thị ở footer)
   */
  async function renderEmployeeHealthCanvasBlob({
    maNV,
    storeName,
    ngay,
    capNhatLuc,
    duLieu,
    caiDat,
    realtime = false,
    personalStore = null,
  }) {
    let nv = null;
    let totalStaff = 1;
    let targetMoiNV = 0;

    let allRows = [];
    if (personalStore) {
      const lk = personalStore.luy_ke || {};
      const rt = personalStore.realtime || {};
      const sk = personalStore.suc_khoe || {};
      const modeObj = realtime ? rt : lk;
      totalStaff = Number(personalStore.total_staff || 1);
      targetMoiNV = num(lk.target_nv);
      const subjects = Array.isArray(sk.subjects) ? sk.subjects : [];
      nv = {
        maNV: String(personalStore.ma_nv || maNV || ''),
        hoTen: String(personalStore.ho_ten || personalStore.ma_nv || maNV || 'Nhân viên'),
        hang: Number(modeObj.rank || 1),
        dtQD: num(modeObj.doanh_thu_qd),
        soLuong: num(modeObj.so_luong),
        phanTramHTDT: realtime ? null : num(lk.phan_tram_ht),
        phanTramHTTB: subjects.length ? subjects.reduce((s, m) => s + Math.min(200, num(m.phanTramHT)), 0) / subjects.length : 0,
        diemSucKhoe: num(sk.diem),
        soMonDat: Number(sk.so_mon_dat || 0),
        tongMonGiao: Number(sk.tong_mon || subjects.length),
        gioCongTaiST: 0,
        gioCongHoTro: 0,
        phanTramTiTrong: 0,
        isTop: lk.tier === 'top',
        isBottom: lk.tier === 'bottom',
        chiTietMon: subjects.map((m) => ({
          tenMon: String(m.tenMon || ''),
          loaiChiTieu: m.loaiChiTieu || 'DT',
          thucHien: num(m.thucHien),
          targetCaNhan: num(m.target),
          phanTramHT: num(m.phanTramHT),
          daDat: Boolean(m.daDat),
        })),
      };
      allRows = [nv];
    } else {
      const rk = computeEmployeeRanking(duLieu, caiDat, { realtime, sortBy: 'dt_desc' });
      totalStaff = rk.totalStaff || 1;
      targetMoiNV = rk.targetMoiNV || 0;
      allRows = Array.isArray(rk.rows) ? rk.rows : [];
      const norm = normalizeMaNV(maNV);
      nv = allRows.find((r) => r.maKey === norm || r.maNV === maNV) || null;
    }
    if (!nv) return null;
    if (!allRows.length) allRows = [nv];

    const nStaff = allRows.length;
    const tbDTQD = allRows.reduce((s, r) => s + num(r.dtQD), 0) / nStaff;
    const rowsWithTarget = allRows.filter((r) => r.phanTramHTDT !== null && r.phanTramHTDT !== undefined);
    const tbPTTarget = rowsWithTarget.length
      ? rowsWithTarget.reduce((s, r) => s + num(r.phanTramHTDT), 0) / rowsWithTarget.length
      : (targetMoiNV > 0 ? (tbDTQD / targetMoiNV) * 100 : 0);
    const tbSoBill = allRows.reduce((s, r) => s + num(r.soLuong), 0) / nStaff;
    const tbTiTrong = allRows.reduce((s, r) => s + num(r.phanTramTiTrong), 0) / nStaff;
    const rowsWithGio = allRows.filter((r) => num(r.gioCongTaiST) > 0);
    const tbGioST = rowsWithGio.length
      ? rowsWithGio.reduce((s, r) => s + num(r.gioCongTaiST), 0) / rowsWithGio.length
      : 0;
    const showGioCong = !realtime && (num(nv.gioCongTaiST) > 0 || tbGioST > 0);

    const storeUpper = resolveExportStoreName(personalStore?.ten_sieu_thi || storeName, duLieu);
    const ngayVN = fmtDateVNExport(personalStore?.ngay || ngay);
    const subjects = Array.isArray(nv.chiTietMon)
      ? [...nv.chiTietMon].sort((a, b) => b.phanTramHT - a.phanTramHT || a.tenMon.localeCompare(b.tenMon, 'vi'))
      : [];

    const W = 880;
    const PAD = 18;
    const CW = W - PAD * 2;
    const bannerH = 112;
    const kGap = 10;
    const kW = (CW - kGap * 2) / 3;
    const kH = 110;
    const cardsBlockH = kH * 2 + kGap;
    const tblHeadH = 46;
    const rowH = 56;
    const bodyH = Math.max(1, subjects.length) * rowH;
    const H = bannerH + 14 + cardsBlockH + 14 + tblHeadH + bodyH + 44;

    const canvas = document.createElement('canvas');
    canvas.width = W * 2;
    canvas.height = H * 2;
    const ctx = canvas.getContext('2d');
    ctx.scale(2, 2);

    ctx.fillStyle = '#F4F6F9';
    ctx.fillRect(0, 0, W, H);

    const mucSK = nv.diemSucKhoe >= 95 ? 'KHỎE' : nv.diemSucKhoe >= 75 ? 'TRUNG BÌNH' : 'CẦN BỨT TỐC';
    const tierTag = nv.isTop ? `TOP ${nv.hang}` : nv.isBottom ? 'CẦN ĐẨY SỐ' : `HẠNG #${nv.hang}/${totalStaff}`;
    drawAppBannerCanvas(ctx, {
      W,
      kicker: `${storeUpper}  •  Ngày ${ngayVN}${capNhatLuc ? `  •  Cập nhật: ${capNhatLuc}` : ''}`,
      title: `HỒ SƠ SỨC KHỎE: ${String(nv.hoTen || nv.maNV).toUpperCase()}`,
      subtitle: `MSNV: ${nv.maNV}   •   ${tierTag}   •   Chế độ: ${realtime ? 'Realtime' : 'Lũy kế'}   •   Xếp loại: ${mucSK}`,
    });

    // 6 thẻ KPI đồng kích thước (lưới 3x2, mỗi ô có màu nền riêng, gộp Doanh thu QĐ & Target chung 1 ô)
    let y = bannerH + 14;
    const ptTargetVal = nv.phanTramHTDT !== null && nv.phanTramHTDT !== undefined ? num(nv.phanTramHTDT) : null;
    const ptTargetStr = ptTargetVal !== null ? fmtPct(ptTargetVal) : '--';
    const dtUp = num(nv.dtQD) >= tbDTQD;
    const billUp = num(nv.soLuong) >= tbSoBill;
    const ttUp = num(nv.phanTramTiTrong) >= tbTiTrong;
    const gioUp = num(nv.gioCongTaiST) >= tbGioST;
    const skColor = nv.diemSucKhoe >= 95 ? '#15803D' : nv.diemSucKhoe >= 75 ? '#B45309' : '#DC2626';
    const skAccent = nv.diemSucKhoe >= 95 ? '#16A34A' : nv.diemSucKhoe >= 75 ? '#D97706' : '#DC2626';
    const skBg = nv.diemSucKhoe >= 95 ? '#ECFDF5' : nv.diemSucKhoe >= 75 ? '#FFFBEB' : '#FEF2F2';
    const skBorder = nv.diemSucKhoe >= 95 ? '#86EFAC' : nv.diemSucKhoe >= 75 ? '#FDE68A' : '#FECACA';

    const drawColoredKpiCard = ({ x, cy, w, h, label, mainVal, subVal, bg, border, accent, valColor, solidGreen = false }) => {
      ctx.save();
      roundRect(ctx, x, cy, w, h, 11);
      if (solidGreen) {
        const g = ctx.createLinearGradient(x, cy, x, cy + h);
        g.addColorStop(0, '#16A34A');
        g.addColorStop(1, '#0F683B');
        ctx.fillStyle = g;
      } else {
        ctx.fillStyle = bg;
      }
      ctx.fill();
      ctx.clip();
      if (!solidGreen) {
        ctx.fillStyle = accent;
        ctx.fillRect(x, cy, 4.5, h);
      }
      ctx.restore();

      ctx.save();
      roundRect(ctx, x, cy, w, h, 11);
      ctx.strokeStyle = border;
      ctx.lineWidth = 1.2;
      ctx.stroke();
      ctx.restore();

      ctx.fillStyle = solidGreen ? 'rgba(255,255,255,0.94)' : '#475569';
      fitTextCentered(ctx, label, x + w / 2 + 2, cy + 24, w - 16, 12, '800', 10);

      ctx.fillStyle = solidGreen ? '#FFFFFF' : valColor;
      fitTextCentered(ctx, mainVal, x + w / 2 + 2, cy + 64, w - 16, 27, '900', 16);

      ctx.fillStyle = solidGreen ? 'rgba(255,255,255,0.94)' : '#475569';
      fitTextCentered(ctx, subVal, x + w / 2 + 2, cy + 92, w - 16, 12, '700', 9.5);
    };

    const sixCards = [
      {
        label: realtime ? '💰 DT QĐ REALTIME' : '💰 DT QĐ & TARGET',
        mainVal: targetMoiNV > 0 ? `${fmtNum(nv.dtQD)} tr · ${ptTargetStr}` : `${fmtNum(nv.dtQD)} tr`,
        subVal: targetMoiNV > 0
          ? `MT ${fmtNum(targetMoiNV)} tr · ${dtUp ? '↑' : '↓'} TB ${fmtNum(tbDTQD)} tr`
          : `${dtUp ? '↑' : '↓'} TB ${fmtNum(tbDTQD)} tr`,
        solidGreen: true,
        border: '#16A34A',
        accent: '#16A34A',
        valColor: '#FFFFFF',
      },
      {
        label: '💚 ĐIỂM SỨC KHỎE',
        mainVal: fmtPct(nv.diemSucKhoe),
        subVal: `Mức: ${mucSK}`,
        bg: skBg,
        border: skBorder,
        accent: skAccent,
        valColor: skColor,
      },
      {
        label: '🏆 MÔN THI ĐUA ĐẠT',
        mainVal: `${nv.soMonDat}/${nv.tongMonGiao}`,
        subVal: `TB % HT môn: ${fmtPct(nv.phanTramHTTB)}`,
        bg: '#EFF6FF',
        border: '#BFDBFE',
        accent: '#2563EB',
        valColor: '#1D4ED8',
      },
      {
        label: '🧾 SỐ LƯỢT BILL',
        mainVal: fmtNum(nv.soLuong, 0),
        subVal: `${billUp ? '↑' : '↓'} TB ${fmtNum(tbSoBill, 0)} bill`,
        bg: '#FFF7ED',
        border: '#FED7AA',
        accent: '#EA580C',
        valColor: '#9A3412',
      },
      {
        label: '📊 % TỈ TRỌNG / QĐ',
        mainVal: fmtPct(nv.phanTramTiTrong),
        subVal: `${ttUp ? '↑' : '↓'} TB ${fmtPct(tbTiTrong)}`,
        bg: '#F5F3FF',
        border: '#DDD6FE',
        accent: '#7C3AED',
        valColor: '#5B21B6',
      },
      !realtime
        ? {
            label: '⏱️ GIỜ CÔNG TẠI ST',
            mainVal: `${fmtNum(nv.gioCongTaiST, 1)} giờ`,
            subVal: num(nv.gioCongHoTro) > 0
              ? `${gioUp ? '↑' : '↓'} TB ${fmtNum(tbGioST, 1)}h · HT +${fmtNum(nv.gioCongHoTro, 1)}h`
              : `${gioUp ? '↑' : '↓'} TB ${fmtNum(tbGioST, 1)}h`,
            bg: '#ECFEFF',
            border: '#A5F3FC',
            accent: '#0891B2',
            valColor: '#0E7490',
          }
        : {
            label: '🏅 XẾP HẠNG SIÊU THỊ',
            mainVal: `#${nv.hang}/${totalStaff}`,
            subVal: tierTag,
            bg: '#ECFEFF',
            border: '#A5F3FC',
            accent: '#0891B2',
            valColor: '#0E7490',
          },
    ];

    sixCards.forEach((c, idx) => {
      const col = idx % 3;
      const row = Math.floor(idx / 3);
      drawColoredKpiCard({
        x: PAD + col * (kW + kGap),
        cy: y + row * (kH + kGap),
        w: kW,
        h: kH,
        ...c,
      });
    });

    y += cardsBlockH + 14;

    // Bảng tiến độ từng môn thi đua cá nhân
    ctx.save();
    roundRect(ctx, PAD, y, CW, tblHeadH + bodyH, 12);
    ctx.fillStyle = '#FFFFFF';
    ctx.fill();
    ctx.clip();

    ctx.fillStyle = '#FFD914';
    ctx.fillRect(PAD, y, CW, tblHeadH);
    ctx.fillStyle = '#0F172A';
    ctx.font = '800 14px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText('STT', PAD + 16, y + 28);
    ctx.fillText('Môn thi đua cá nhân', PAD + 58, y + 28);
    ctx.textAlign = 'right';
    ctx.fillText('Thực hiện / Target NV', PAD + CW - 156, y + 28);
    ctx.fillText('% Hoàn thành', PAD + CW - 18, y + 28);
    ctx.textAlign = 'left';

    let ry = y + tblHeadH;
    if (!subjects.length) {
      ctx.fillStyle = '#64748B';
      ctx.font = '600 14px system-ui, -apple-system, sans-serif';
      ctx.fillText('Chưa có dữ liệu môn thi đua chi tiết cho nhân viên này.', PAD + 22, ry + 34);
    } else {
      const progMaxW = CW - 142;
      subjects.forEach((m, idx) => {
        const pct = num(m.phanTramHT);
        const ok = Boolean(m.daDat) || pct >= 99.995;
        const diff = num(m.thucHien) - num(m.targetCaNhan);

        ctx.fillStyle = idx % 2 === 0 ? '#FFFFFF' : '#FBFDFF';
        ctx.fillRect(PAD, ry, CW, rowH);

        const ratio = Math.max(0, Math.min(1, pct / 100));
        if (ratio > 0.002) {
          const bw = Math.max(14, Math.round(progMaxW * ratio));
          ctx.fillStyle = ok ? '#BBF7D0' : pct >= 70 ? '#FDE68A' : pct >= 40 ? '#BFDBFE' : '#FECACA';
          roundRect(ctx, PAD, ry + 4, bw, rowH - 8, 7);
          ctx.fill();
        }

        ctx.fillStyle = '#475569';
        ctx.font = '700 13.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(String(idx + 1), PAD + 18, ry + 33);

        ctx.fillStyle = '#0F172A';
        ctx.font = '800 14.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(String(m.tenMon || '').slice(0, 44), PAD + 58, ry + 26);
        ctx.fillStyle = '#64748B';
        ctx.font = '600 12px system-ui, -apple-system, sans-serif';
        ctx.fillText(m.loaiChiTieu === 'SL' ? 'Số lượng (SL)' : 'Doanh thu (DT)', PAD + 58, ry + 45);

        ctx.textAlign = 'right';
        ctx.fillStyle = '#0F172A';
        ctx.font = '900 15.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(`${fmtNum(m.thucHien)} / ${fmtNum(m.targetCaNhan)}`, PAD + CW - 156, ry + 26);
        ctx.fillStyle = diff >= -0.005 ? '#15803D' : '#DC2626';
        ctx.font = '700 12px system-ui, -apple-system, sans-serif';
        ctx.fillText(diff >= -0.005 ? 'Đã đạt target ✓' : `Còn thiếu ${fmtNum(Math.abs(diff))}`, PAD + CW - 156, ry + 45);

        const fg = ok ? '#14532D' : pct >= 70 ? '#92400E' : '#991B1B';
        const bg = ok ? '#DCFCE7' : pct >= 70 ? '#FEF3C7' : '#FEE2E2';
        ctx.textAlign = 'left';
        drawStickerPill(ctx, PAD + CW - 126, ry + 33, `${fmtPct(pct)}${ok ? ' ✓' : ''}`, bg, fg, 13.5);

        ctx.strokeStyle = '#E2E8F0';
        ctx.beginPath();
        ctx.moveTo(PAD, ry + rowH);
        ctx.lineTo(PAD + CW, ry + rowH);
        ctx.stroke();
        ry += rowH;
      });
    }
    ctx.restore();

    roundRect(ctx, PAD, y, CW, tblHeadH + bodyH, 12);
    ctx.strokeStyle = '#CBD5E1';
    ctx.stroke();

    ctx.fillStyle = '#0F3073';
    ctx.font = '800 14px system-ui, -apple-system, sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText(storeUpper, W / 2, H - 14);
    ctx.textAlign = 'left';

    return new Promise((resolve) => canvas.toBlob(resolve, 'image/png', 0.96));
  }

  /**
   * Xuất ảnh bảng thi đua TOÀN BỘ NHÂN VIÊN theo 1 môn thi đua cụ thể
   */
  async function renderSubjectStaffCanvasBlob({
    subjectRow,
    storeName,
    ngay,
    capNhatLuc,
    duLieu,
    caiDat,
    realtime = false,
  }) {
    const bd = computeSubjectEmployeeBreakdown(subjectRow, duLieu, caiDat, { realtime });
    if (!bd) return null;

    const storeUpper = resolveExportStoreName(storeName, duLieu);
    const ngayVN = fmtDateVNExport(ngay);
    const rows = bd.rows || [];

    const W = 900;
    const PAD = 18;
    const CW = W - PAD * 2;
    const bannerH = 112;
    const kpiH = 92;
    const tblHeadH = 44;
    const rowH = 52;
    const bodyH = Math.max(1, rows.length) * rowH;
    const H = bannerH + 14 + kpiH + 14 + tblHeadH + bodyH + 44;

    const canvas = document.createElement('canvas');
    canvas.width = W * 2;
    canvas.height = H * 2;
    const ctx = canvas.getContext('2d');
    ctx.scale(2, 2);

    ctx.fillStyle = '#F4F6F9';
    ctx.fillRect(0, 0, W, H);

    drawAppBannerCanvas(ctx, {
      W,
      kicker: `${storeUpper}  •  Ngày ${ngayVN}${capNhatLuc ? `  •  Cập nhật: ${capNhatLuc}` : ''}`,
      title: `CHI TIẾT MÔN: ${bd.tenMon.toUpperCase().slice(0, 44)}`,
      subtitle: `${realtime ? 'Realtime' : 'Lũy kế'}   •   ST: ${fmtNum(bd.thucHienST)} / ${fmtNum(bd.targetST)} (${fmtPct(bd.phanTramST)})   •   ${bd.soNVDat}/${bd.totalStaff} NV đạt`,
    });

    let y = bannerH + 14;
    const kGap = 10;
    const kW = (CW - kGap * 2) / 3;
    const kCards = [
      {
        label: '🎯 THỰC HIỆN / TARGET ST',
        mainVal: `${fmtNum(bd.thucHienST)} / ${fmtNum(bd.targetST)}`,
        subVal: realtime ? `HT ngày: ${fmtPct(bd.phanTramST)}` : `HT: ${fmtPct(bd.phanTramST)} · DK: ${fmtPct(bd.phanTramDuBaoST)}`,
        accentColor: '#16A34A',
        headerTint: '#E8F7EE',
        mainColor: '#0F172A',
      },
      {
        label: '👥 NHÂN VIÊN ĐẠT MÔN',
        mainVal: `${bd.soNVDat}/${bd.totalStaff} NV`,
        subVal: `Chia target cho ${bd.soNguoiChia} nhân viên`,
        accentColor: '#2563EB',
        headerTint: '#EFF6FF',
        mainColor: '#1D4ED8',
      },
      {
        label: '📌 TARGET CHIA / NV',
        mainVal: fmtNum(bd.targetMoiNV),
        subVal: `Loại: ${bd.loaiChiTieu === 'SL' ? 'Số lượng (SL)' : 'Doanh thu (DT)'}`,
        accentColor: '#D97706',
        headerTint: '#FEF6E4',
        mainColor: '#0F172A',
      },
    ];
    kCards.forEach((c, idx) => drawAppMetricCardCanvas(ctx, { x: PAD + idx * (kW + kGap), y, w: kW, h: kpiH, ...c }));

    y += kpiH + 14;
    ctx.save();
    roundRect(ctx, PAD, y, CW, tblHeadH + bodyH, 12);
    ctx.fillStyle = '#FFFFFF';
    ctx.fill();
    ctx.clip();

    ctx.fillStyle = '#FFD914';
    ctx.fillRect(PAD, y, CW, tblHeadH);
    ctx.fillStyle = '#0F172A';
    ctx.font = '800 13px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText('HẠNG', PAD + 14, y + 27);
    ctx.fillText('NHÂN VIÊN', PAD + 74, y + 27);
    ctx.textAlign = 'right';
    ctx.fillText('THỰC HIỆN / TARGET', PAD + CW - 230, y + 27);
    ctx.fillText('% ĐÓNG GÓP', PAD + CW - 135, y + 27);
    ctx.fillText('% HOÀN THÀNH', PAD + CW - 18, y + 27);
    ctx.textAlign = 'left';

    let ry = y + tblHeadH;
    if (!rows.length) {
      ctx.fillStyle = '#64748B';
      ctx.font = '600 14px system-ui, -apple-system, sans-serif';
      ctx.fillText('Chưa có danh sách nhân viên.', PAD + 22, ry + 32);
    } else {
      const progMaxW = CW - 220;
      rows.forEach((r, idx) => {
        const pct = num(r.phanTramHT);
        const ok = Boolean(r.daDat);
        ctx.fillStyle = r.isTop ? '#FFFBEB' : r.isBottom ? '#FEF2F2' : idx % 2 === 0 ? '#FFFFFF' : '#FBFDFF';
        ctx.fillRect(PAD, ry, CW, rowH);

        const ratio = Math.max(0, Math.min(1, pct / 100));
        if (ratio > 0.002) {
          const bw = Math.max(14, Math.round(progMaxW * ratio));
          ctx.fillStyle = ok ? '#BBF7D0' : pct >= 70 ? '#FDE68A' : '#BFDBFE';
          roundRect(ctx, PAD, ry + 4, bw, rowH - 8, 7);
          ctx.fill();
        }

        ctx.fillStyle = '#0F172A';
        ctx.font = '800 14px system-ui, -apple-system, sans-serif';
        ctx.fillText(r.medalText || String(r.hang), PAD + 16, ry + 31);

        ctx.fillStyle = '#0F172A';
        ctx.font = '800 14px system-ui, -apple-system, sans-serif';
        ctx.fillText(String(r.hoTen || r.maNV).slice(0, 34), PAD + 74, ry + 24);
        ctx.fillStyle = '#64748B';
        ctx.font = '600 11.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(`id: ${r.maNV}`, PAD + 74, ry + 42);

        ctx.textAlign = 'right';
        ctx.fillStyle = '#0F172A';
        ctx.font = '800 14px system-ui, -apple-system, sans-serif';
        ctx.fillText(`${fmtNum(r.thucHien)} / ${fmtNum(r.targetCaNhan)}`, PAD + CW - 230, ry + 24);
        ctx.fillStyle = r.chenhLech >= -0.005 ? '#15803D' : '#DC2626';
        ctx.font = '700 11.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(r.chenhLech >= -0.005 ? 'Đã đạt ✓' : `Thiếu ${fmtNum(r.conThieu)}`, PAD + CW - 230, ry + 42);

        ctx.fillStyle = '#334155';
        ctx.font = '700 13.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(fmtPct(r.tyTrongDongGop, 1), PAD + CW - 135, ry + 31);

        const fg = ok ? '#14532D' : pct >= 70 ? '#92400E' : '#991B1B';
        const bg = ok ? '#DCFCE7' : pct >= 70 ? '#FEF3C7' : '#FEE2E2';
        ctx.textAlign = 'left';
        drawStickerPill(ctx, PAD + CW - 114, ry + 31, `${fmtPct(pct)}${ok ? ' ✓' : ''}`, bg, fg, 12);

        ctx.strokeStyle = '#E2E8F0';
        ctx.beginPath();
        ctx.moveTo(PAD, ry + rowH);
        ctx.lineTo(PAD + CW, ry + rowH);
        ctx.stroke();
        ry += rowH;
      });
    }
    ctx.restore();

    roundRect(ctx, PAD, y, CW, tblHeadH + bodyH, 12);
    ctx.strokeStyle = '#CBD5E1';
    ctx.stroke();

    ctx.fillStyle = '#0F3073';
    ctx.font = '800 14px system-ui, -apple-system, sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText(storeUpper, W / 2, H - 14);
    ctx.textAlign = 'left';

    return new Promise((resolve) => canvas.toBlob(resolve, 'image/png', 0.96));
  }

  function exportHubWorkbookXlsx({ storeName, ngay, duLieu, caiDat }) {
    if (!window.XLSX) throw new Error('Chưa nạp thư viện xuất Excel (XLSX).');
    const wb = window.XLSX.utils.book_new();

    const ovLK = computeRevenueOverview(duLieu, caiDat, ngay, { realtime: false });
    const ovRT = computeRevenueOverview(duLieu, caiDat, ngay, { realtime: true });
    const wsOv = window.XLSX.utils.aoa_to_sheet([
      [`BÁO CÁO TỔNG QUAN — ${storeName} — NGÀY ${ngay}`],
      ['Chỉ tiêu', 'Lũy kế tháng', 'Realtime trong ngày'],
      ['Doanh thu Quy đổi (tr)', ovLK.dtQD, ovRT.dtQD],
      ['Target Quy đổi (tr)', ovLK.targetQD, ovRT.targetQD],
      ['Dự kiến Quy đổi (tr)', ovLK.duKienQD, ovRT.duKienQD],
      ['% Hoàn thành / Dự kiến (%)', Number(ovLK.ptDuKienQD.toFixed(1)), Number(ovRT.ptHTQD.toFixed(1))],
      ['Doanh thu Thực (tr)', ovLK.dtThuc, ovRT.dtThuc],
      ['% Trả góp (%)', ovLK.phanTramTraGop, ovRT.phanTramTraGop],
      ['Lượt khách', ovLK.luotKhach, ovRT.luotKhach],
      ['Số Bill', ovLK.soBill, ovRT.soBill],
    ]);
    window.XLSX.utils.book_append_sheet(wb, wsOv, 'TongQuan');

    const tdLK = computeCompetitionBoard(duLieu, caiDat, ngay, { realtime: false });
    const wsTD = window.XLSX.utils.aoa_to_sheet([
      ['STT', 'Ngành hàng', 'Loại', 'Thực hiện', 'Target', 'Còn thiếu/Vượt', '% HT', '% Dự kiến'],
      ...tdLK.rows.map((r, i) => [
        i + 1,
        r.tenNganhHang,
        r.loaiChiTieu,
        r.thucHien,
        r.target,
        Number((r.thucHien - r.target).toFixed(2)),
        Number(r.phanTramHT.toFixed(1)),
        Number(r.phanTramDuBao.toFixed(1)),
      ]),
    ]);
    window.XLSX.utils.book_append_sheet(wb, wsTD, 'ThiDuaLuyKe');

    const rkLK = computeEmployeeRanking(duLieu, caiDat, { realtime: false });
    const wsNV = window.XLSX.utils.aoa_to_sheet([
      ['Hạng', 'Mã NV', 'Họ tên', '% Tỉ trọng', 'DT Quy đổi', '% HT DT', '% HT Thi đua TB', 'Số lượng', 'Số môn đạt', 'Giờ công ST', 'Giờ hỗ trợ', 'DT Vay'],
      ...rkLK.rows.map((r) => [
        r.hang,
        r.maNV,
        r.hoTen,
        Number(r.phanTramTiTrong.toFixed(1)),
        r.dtQD,
        r.phanTramHTDT !== null ? Number(r.phanTramHTDT.toFixed(1)) : '',
        Number(r.phanTramHTTB.toFixed(1)),
        r.soLuong,
        `${r.soMonDat}/${r.tongMonGiao}`,
        r.gioCongTaiST,
        r.gioCongHoTro,
        r.dtVay,
      ]),
    ]);
    window.XLSX.utils.book_append_sheet(wb, wsNV, 'XepHangNV');

    const safeStore = String(storeName || 'DMX').replace(/[^a-zA-Z0-9_-]/g, '_');
    window.XLSX.writeFile(wb, `BaoCao_${safeStore}_${ngay}.xlsx`);
  }


  /* ==================== QUẢN LÝ NHÂN VIÊN, LINE ID & QUYỀN LỆNH BOT (PORT 100% TỪ APP iOS) ==================== */

  const STAFF_BOT_COMMANDS = [
    { maLenh: 'sk', tenHienThi: 'sk — Hồ sơ sức khỏe cá nhân', moTa: 'Lệnh: sk, suckhoe • Chỉ xem ảnh sức khỏe của chính mình' },
    { maLenh: 'dt', tenHienThi: 'dt — Doanh thu Lũy kế & Realtime', moTa: 'Lệnh: dt, doanhthu, luyke, msnv • Chỉ xem số của chính mình' },
    { maLenh: 'rt', tenHienThi: 'rt — Doanh thu Realtime hôm nay', moTa: 'Lệnh: rt, realtime • Chỉ xem số Realtime của chính mình' },
    { maLenh: 'myid', tenHienThi: 'myid — Xem mã LINE ID cá nhân', moTa: 'Lệnh: myid, id • Xem mã LINE ID & trạng thái gắn NV' },
    { maLenh: 'tongquan', tenHienThi: 'tongquan — Tổng quan siêu thị', moTa: 'Lệnh: tongquan • Báo cáo tổng quan Lũy kế dự kiến toàn ST' },
    { maLenh: 'thidua', tenHienThi: 'thidua — Bảng Thi đua siêu thị', moTa: 'Lệnh: thidua • Báo cáo Thi đua Lũy kế toàn ST' },
    { maLenh: 'bieudo', tenHienThi: 'bieudo — Biểu đồ Realtime tháng', moTa: 'Lệnh: bieudo • Biểu đồ Realtime theo ngày trong tháng' },
    { maLenh: 'nhanvien', tenHienThi: 'nhanvien — Xếp hạng NV Lũy kế', moTa: 'Lệnh: nhanvien, xephang • Bảng xếp hạng toàn bộ nhân viên' },
    { maLenh: 'nvrealtime', tenHienThi: 'nvrealtime — Xếp hạng NV Realtime', moTa: 'Lệnh: nvrealtime • Bảng xếp hạng Realtime toàn bộ nhân viên' },
  ];

  const DEFAULT_STAFF_BOT_COMMANDS = ['sk', 'dt', 'rt', 'myid'];

  const SAMPLE_STAFF_ROSTER = [
    { maNV: '116719', hoTen: 'Đinh Thị Quỳnh Nga', taiKhoanLine: '' },
    { maNV: '34922', hoTen: 'Đỗ Thị Chanh', taiKhoanLine: '' },
    { maNV: '186532', hoTen: 'Đỗ Thị Mỹ Linh', taiKhoanLine: '' },
    { maNV: '285681', hoTen: 'Hồ Ngọc Châu Ánh', taiKhoanLine: '' },
    { maNV: '207241', hoTen: 'Huỳnh Tấn Thành', taiKhoanLine: '' },
    { maNV: '280417', hoTen: 'Huỳnh Thành Đạt', taiKhoanLine: '' },
    { maNV: '23997', hoTen: 'Lê Thị Kim Phượng', taiKhoanLine: '' },
    { maNV: '285688', hoTen: 'Lê Tuấn', taiKhoanLine: '' },
    { maNV: '194649', hoTen: 'Nguyễn Hoàn Điện', taiKhoanLine: '' },
    { maNV: '39665', hoTen: 'Nguyễn Hữu Kha', taiKhoanLine: '' },
    { maNV: '23986', hoTen: 'Nguyễn Ngọc Đẩu', taiKhoanLine: '' },
    { maNV: '201962', hoTen: 'Nguyễn Thị Kim Loan', taiKhoanLine: '' },
    { maNV: '65255', hoTen: 'Nguyễn Thị Thu Thảo', taiKhoanLine: '' },
    { maNV: '24939', hoTen: 'Phan Hoàng Sơn', taiKhoanLine: '' },
    { maNV: '65257', hoTen: 'Phan Thương Vĩnh', taiKhoanLine: '' },
    { maNV: '261423', hoTen: 'Trần Nam Tùng', taiKhoanLine: '' },
    { maNV: '293044', hoTen: 'Võ Ngọc Vĩ', taiKhoanLine: '' },
  ];

  function normalizeLineAccount(raw) {
    const trimmed = String(raw || '').trim();
    if (!trimmed) return '';
    return trimmed
      .split(/[,;|\n]+/)
      .map((p) => p.trim().replace(/^@+|@+$/g, '').trim())
      .filter(Boolean)
      .join(', ');
  }

  function isLineUserIdToken(strVal) {
    return /^[uU][0-9a-fA-F]{16,64}$/.test(String(strVal || '').trim());
  }

  function resolveEnabledStaffBotCommands(caiDat) {
    const validSet = new Set(STAFF_BOT_COMMANDS.map((c) => c.maLenh));
    if (Array.isArray(caiDat?.lenhBotNhanVienDuocDung)) {
      const picked = new Set(
        caiDat.lenhBotNhanVienDuocDung.map((x) => String(x || '').trim().toLowerCase()).filter((x) => validSet.has(x))
      );
      return STAFF_BOT_COMMANDS.map((c) => c.maLenh).filter((m) => picked.has(m));
    }
    return [...DEFAULT_STAFF_BOT_COMMANDS];
  }

  function normalizeAndSortStaffRoster(list) {
    const byKey = new Map();
    for (const item of Array.isArray(list) ? list : []) {
      if (!item || typeof item !== 'object') continue;
      const maNV = normalizeMaNV(item.maNV);
      const hoTen = String(item.hoTen || '').trim();
      const taiKhoanLine = normalizeLineAccount(item.taiKhoanLine);
      const key = maNV || hoTen.toUpperCase();
      if (!key) continue;
      const prev = byKey.get(key);
      if (prev) {
        byKey.set(key, {
          maNV: maNV || prev.maNV,
          hoTen: hoTen.length > prev.hoTen.length ? hoTen : prev.hoTen || hoTen,
          taiKhoanLine: taiKhoanLine || prev.taiKhoanLine,
        });
      } else {
        byKey.set(key, {
          maNV: maNV || String(item.maNV || '').trim(),
          hoTen: hoTen || maNV,
          taiKhoanLine,
        });
      }
    }
    return [...byKey.values()].sort((a, b) => {
      const cmp = String(a.hoTen || '').localeCompare(String(b.hoTen || ''), 'vi', { sensitivity: 'base' });
      if (cmp !== 0) return cmp;
      return String(a.maNV || '').localeCompare(String(b.maNV || ''), undefined, { numeric: true });
    });
  }

  function findDuplicateLineAccount(roster, candidateLine, excludeMaNV = '') {
    const cleaned = normalizeLineAccount(candidateLine);
    if (!cleaned) return null;
    const excl = normalizeMaNV(excludeMaNV);
    const candTokens = cleaned
      .split(',')
      .map((t) => t.trim().toLowerCase())
      .filter(Boolean);
    if (!candTokens.length) return null;

    for (const item of Array.isArray(roster) ? roster : []) {
      const ma = normalizeMaNV(item?.maNV);
      if (excl && ma === excl) continue;
      const itemLine = normalizeLineAccount(item?.taiKhoanLine);
      if (!itemLine) continue;
      const existingTokens = itemLine
        .split(',')
        .map((t) => t.trim().toLowerCase())
        .filter(Boolean);
      const hit = candTokens.find((tk) => existingTokens.includes(tk));
      if (hit) {
        return { conflictToken: hit, staff: item };
      }
    }
    return null;
  }

  /**
   * Port 100% logic `xuLyChuoiDanNhanh` từ `ManHinhQuanLyNhanVien.swift`:
   * Hỗ trợ dán nguyên tin nhắn `/layid` của Bot (`MSNV | LINE_ID`, `LINE_ID | MSNV`),
   * dán 3 cột `MSNV | Họ tên | LINE_ID`, hoặc 2 cột `MSNV - Họ tên` / `Họ tên - MSNV`.
   */
  function parseQuickPasteStaffAndLineIds(rawText, currentRoster, { autoCreateUnmatchedIds = false } = {}) {
    const lines = String(rawText || '')
      .split(/\r?\n/)
      .map((l) => l.trim())
      .filter(Boolean);

    let danhSach = normalizeAndSortStaffRoster(currentRoster);
    if (!lines.length) {
      return { roster: danhSach, changed: false, soDaDienId: 0, soThemHoacCapNhat: 0, maKhongKhop: [] };
    }

    const capNhatIdTheoMa = [];
    const nvMoi = [];

    const regMaVaId = /^(\d{3,10})\s*(?:[-–:\t|/,]\s*|\s+)([uU][0-9a-fA-F]{16,64})$/;
    const regIdVaMa = /^([uU][0-9a-fA-F]{16,64})\s*(?:[-–:\t|/,]\s*|\s+)(\d{3,10})$/;
    const regBaCotPipe = /^(\d{3,10})\s*\|\s*(.+?)\s*\|\s*(.+)$/;
    const regBaCot = /^(\d{3,10})\s*[-–:\t|,]\s*(.+?)\s*[-–:\t|,]\s*(.+)$/;
    const regDau = /^(\d{3,10})\s*[-–:\t|/,]\s*(.+)$/;
    const regCuoi = /^(.+?)\s*[-–:\t|/,]\s*(\d{3,10})$/;

    for (const rawLine of lines) {
      // Cho phép dòng có đánh số thứ tự đầu dòng từ tin nhắn Bot (VD: "1. 24939 | u123..." hoặc "• 24939 | u123...")
      const dong = rawLine.replace(/^(?:\d{1,2}[.)]\s+(?=\d{3,10}\b|[uU][0-9a-fA-F]{16,64}\b)|[•*+]\s+)/, '').trim();
      let m = null;

      if ((m = regMaVaId.exec(dong))) {
        capNhatIdTheoMa.push({ ma: normalizeMaNV(m[1]), lineId: normalizeLineAccount(m[2]) });
      } else if ((m = regIdVaMa.exec(dong))) {
        capNhatIdTheoMa.push({ ma: normalizeMaNV(m[2]), lineId: normalizeLineAccount(m[1]) });
      } else if ((m = regBaCotPipe.exec(dong))) {
        nvMoi.push({ maNV: normalizeMaNV(m[1]), hoTen: m[2].trim(), taiKhoanLine: normalizeLineAccount(m[3]) });
      } else if ((m = regBaCot.exec(dong))) {
        nvMoi.push({ maNV: normalizeMaNV(m[1]), hoTen: m[2].trim(), taiKhoanLine: normalizeLineAccount(m[3]) });
      } else if ((m = regDau.exec(dong))) {
        const ma = normalizeMaNV(m[1]);
        const phanHai = m[2].trim();
        if (isLineUserIdToken(phanHai)) {
          capNhatIdTheoMa.push({ ma, lineId: normalizeLineAccount(phanHai) });
        } else {
          nvMoi.push({ maNV: ma, hoTen: phanHai, taiKhoanLine: '' });
        }
      } else if ((m = regCuoi.exec(dong))) {
        const phanMot = m[1].trim();
        const ma = normalizeMaNV(m[2]);
        if (isLineUserIdToken(phanMot)) {
          capNhatIdTheoMa.push({ ma, lineId: normalizeLineAccount(phanMot) });
        } else {
          nvMoi.push({ maNV: ma, hoTen: phanMot, taiKhoanLine: '' });
        }
      }
    }

    if (!capNhatIdTheoMa.length && !nvMoi.length) {
      return { roster: danhSach, changed: false, soDaDienId: 0, soThemHoacCapNhat: 0, maKhongKhop: [] };
    }

    let soDaDienId = 0;
    let soThemHoacCapNhat = 0;
    const maKhongKhop = [];

    for (const item of capNhatIdTheoMa) {
      const idx = danhSach.findIndex((x) => normalizeMaNV(x.maNV) === item.ma);
      if (idx >= 0) {
        danhSach[idx] = { ...danhSach[idx], taiKhoanLine: item.lineId };
        soDaDienId += 1;
      } else if (autoCreateUnmatchedIds) {
        danhSach.push({ maNV: item.ma, hoTen: `NV ${item.ma}`, taiKhoanLine: item.lineId });
        soDaDienId += 1;
        soThemHoacCapNhat += 1;
      } else if (!maKhongKhop.includes(item.ma)) {
        maKhongKhop.push(item.ma);
      }
    }

    for (const nv of nvMoi) {
      if (!nv.maNV) continue;
      const idx = danhSach.findIndex((x) => normalizeMaNV(x.maNV) === nv.maNV);
      if (idx >= 0) {
        danhSach[idx] = {
          maNV: nv.maNV,
          hoTen: nv.hoTen || danhSach[idx].hoTen,
          taiKhoanLine: nv.taiKhoanLine || danhSach[idx].taiKhoanLine,
        };
      } else {
        danhSach.push(nv);
      }
      soThemHoacCapNhat += 1;
    }

    danhSach = normalizeAndSortStaffRoster(danhSach);
    return {
      roster: danhSach,
      changed: soDaDienId > 0 || soThemHoacCapNhat > 0,
      soDaDienId,
      soThemHoacCapNhat,
      maKhongKhop,
    };
  }

  const _root = typeof globalThis !== 'undefined' ? globalThis : window;
  _root.DMXHubCore = {
    num,
    fmtNum,
    fmtPct,
    normalizeMaNV,
    normalizeKey,
    normalizeSubjectKey,
    getTopBottomQuota,
    getMedalOrRank,
    getColumnBadge,
    computeRevenueOverview,
    computeCompetitionBoard,
    computeTrackedCampaignReport,
    computeMonthlyRealtimeChart,
    computeEmployeeRanking,
    computeSubjectEmployeeBreakdown,
    computeTeamHealthReport,
    computeEventRanking,
    buildShiftReportText,
    mergeOcrJsonIntoSections,
    parsePastedTsv,
    parseProvinceExcelRows,
    renderReportCanvasBlob,
    renderEmployeeHealthCanvasBlob,
    renderSubjectStaffCanvasBlob,
    exportHubWorkbookXlsx,
    STAFF_BOT_COMMANDS,
    DEFAULT_STAFF_BOT_COMMANDS,
    SAMPLE_STAFF_ROSTER,
    normalizeLineAccount,
    isLineUserIdToken,
    resolveEnabledStaffBotCommands,
    normalizeAndSortStaffRoster,
    findDuplicateLineAccount,
    parseQuickPasteStaffAndLineIds,
  };
})();
