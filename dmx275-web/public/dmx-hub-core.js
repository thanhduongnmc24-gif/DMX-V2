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
    const ptDuKienQD = targetQD > 0.0001 ? (duKienQD / targetQD) * 100 : ptHTQD;

    const dtThuc = num(rev.doanhThuThuc);
    const targetThuc = num(rev.targetThuc) * (ptAdj / 100);
    const duKienThuc = num(rev.duKienThuc) > 0 ? num(rev.duKienThuc) : (realtime ? dtThuc : dtThuc * factor);
    const ptHTThuc = targetThuc > 0.0001 ? (dtThuc / targetThuc) * 100 : num(rev.phanTramHTThuc);

    const tyLeQD = dtThuc > 0.0001 ? (dtQD / dtThuc) * 100 : 0;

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
      phanTramTraGop: num(rev.phanTramTraGop),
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

    const nvMap = new Map();
    for (const q of dsQuanLy) {
      const k = normalizeMaNV(q?.maNV);
      if (!k) continue;
      nvMap.set(k, {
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
      });
    }

    for (const item of dtRaw) {
      const k = normalizeMaNV(item?.maNV);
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
      };
      if (!cur.hoTen || cur.hoTen === k) cur.hoTen = String(item?.hoTen || k).trim();
      cur.dtQD += num(item?.doanhThuQD);
      cur.soLuong += num(item?.soLuong);
      cur.dtVay += num(item?.dtQDKhoanVay ?? item?.dtKhoanVay);
      cur.phanTramTiTrongGoc = num(item?.phanTramTiTrong) || cur.phanTramTiTrongGoc;
      cur.gioCongTaiST = Math.max(cur.gioCongTaiST, num(item?.gioCong ?? item?.gioCongTaiST));
      cur.gioCongHoTro = Math.max(cur.gioCongHoTro, num(item?.gioCongHoTro));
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

  async function renderReportCanvasBlob({ type, storeName, ngay, capNhatLuc, duLieu, caiDat }) {
    const isRT = type === 'xep_hang_nv_realtime' || type === 'thi_dua_realtime';
    const isStaff = type.startsWith('xep_hang_nv');
    const isHealth = type === 'suc_khoe_doi_ngu';

    const W = 1120;
    const PAD = 24;
    const CW = W - PAD * 2;
    let rows = [];
    let compBuckets = null;
    let title = '';
    let subtitle = '';
    let summaryText = '';

    const GROUP_HEX = {
      xanh_duong: '#1D4ED8',
      vang_cam: '#B45309',
      xanh_la: '#0F5132',
      tim: '#6D28D9',
      do_san_ho: '#BE123C',
      xanh_ngoc: '#0F766E',
      xam: '#475569',
    };

    if (isStaff) {
      const rk = computeEmployeeRanking(duLieu, caiDat, { realtime: isRT });
      rows = rk.rows;
      title = isRT
        ? `BẢNG DOANH THU NHÂN VIÊN — REALTIME (${rows.length} NV)`
        : `BẢNG XẾP HẠNG NHÂN VIÊN — LŨY KẾ (${rows.length} NV • ${rk.soMonThang} MÔN)`;
      const note = rk.quota.topCount > 0 && rk.quota.bottomCount > 0
        ? `Đánh dấu nổi bật TOP ${rk.quota.topCount} dẫn đầu & BOTTOM ${rk.quota.bottomCount} cuối bảng`
        : 'Bảng tổng hợp xếp hạng nhân viên';
      subtitle = rk.targetMoiNV > 0 ? `Target DT/NV: ${fmtNum(rk.targetMoiNV)} tr  •  ${note}` : note;
      summaryText = `Tổng DT QĐ: ${fmtNum(rk.tongDTQD)} tr   •   Tổng SL: ${fmtNum(rk.tongSL, 0)}   •   % HT Thi đua TB: ${fmtPct(rk.tbHT)}`;
    } else if (isHealth) {
      const hl = computeTeamHealthReport({}, ngay, duLieu, caiDat);
      rows = hl.rows;
      title = `HỒ SƠ SỨC KHỎE ĐỘI NGŨ (${rows.length} NV)`;
      subtitle = `Khỏe: ${hl.khoeCount} NV  •  Trung bình: ${hl.tbCount} NV  •  Cần bứt tốc: ${hl.yeuCount} NV`;
      summaryText = `Điểm sức khỏe TB toàn siêu thị: ${fmtPct(hl.tbDiemDoiNgu)}`;
    } else {
      const td = computeCompetitionBoard(duLieu, caiDat, ngay, { realtime: isRT });
      rows = td.rows;
      title = `BẢNG THI ĐUA NGÀNH HÀNG — ${isRT ? 'REALTIME' : 'LŨY KẾ'} (${td.soMonDat}/${td.tongMonCoTarget} ĐẠT)`;
      subtitle = `Tỷ lệ hoàn thành trung bình: ${fmtPct(td.tbPhanTram)}`;
      const ov = computeRevenueOverview(duLieu, caiDat, ngay, { realtime: isRT });
      summaryText = `DT Quy đổi: ${fmtNum(ov.dtQD)} / ${fmtNum(ov.targetQD)} tr (${fmtPct(isRT ? ov.ptHTQD : ov.ptDuKienQD)})   •   Trả góp: ${fmtPct(ov.phanTramTraGop)}   •   Khách/Bill: ${fmtNum(ov.luotKhach, 0)} / ${fmtNum(ov.soBill, 0)}`;

      if (caiDat?.batHienThiTheoNhomThiDua !== false && Array.isArray(td.groupsDef) && td.groupsDef.length > 0) {
        const byGid = new Map();
        for (const r of rows) {
          const gid = r.groupId || '__other__';
          if (!byGid.has(gid)) byGid.set(gid, []);
          byGid.get(gid).push(r);
        }
        compBuckets = [];
        for (const g of td.groupsDef) {
          const list = byGid.get(g.id);
          if (list && list.length) {
            compBuckets.push({ title: String(g.ten || g.id).toUpperCase(), color: GROUP_HEX[g.maMau] || '#0F5132', rows: list });
            byGid.delete(g.id);
          }
        }
        const rest = byGid.get('__other__');
        if (rest && rest.length) {
          compBuckets.push({ title: 'CÁC MÔN KHÁC', color: '#475569', rows: rest });
        }
      }
    }

    const headerH = 112;
    const summaryH = 44;
    const tblHeadH = 44;
    const rowH = isStaff || isHealth ? 52 : 46;
    const groupH = 32;
    const groupCount = compBuckets ? compBuckets.length : 0;
    const bodyRows = Math.max(1, rows.length);
    const bodyH = bodyRows * rowH + groupCount * groupH;
    const H = PAD + headerH + 12 + summaryH + 12 + tblHeadH + bodyH + 46;

    const canvas = document.createElement('canvas');
    canvas.width = W * 2;
    canvas.height = H * 2;
    const ctx = canvas.getContext('2d');
    ctx.scale(2, 2);

    ctx.fillStyle = '#F8FAFC';
    ctx.fillRect(0, 0, W, H);

    // Header ĐMX xanh + viền vàng
    roundRect(ctx, PAD, PAD, CW, headerH, 14);
    ctx.fillStyle = '#1659E8';
    ctx.fill();
    ctx.fillStyle = '#FACC15';
    ctx.fillRect(PAD, PAD + headerH - 5, CW, 5);

    ctx.fillStyle = '#BFDBFE';
    ctx.font = '700 13px system-ui, -apple-system, sans-serif';
    ctx.fillText(`${String(storeName || 'ĐMX HUB').toUpperCase()}  •  NGÀY ${ngay}${capNhatLuc ? `  •  Cập nhật: ${capNhatLuc}` : ''}`, PAD + 20, PAD + 30);

    ctx.fillStyle = '#FFFFFF';
    ctx.font = '800 22px system-ui, -apple-system, sans-serif';
    ctx.fillText(title, PAD + 20, PAD + 64);

    ctx.fillStyle = '#FDE047';
    ctx.font = '600 14px system-ui, -apple-system, sans-serif';
    ctx.fillText(subtitle, PAD + 20, PAD + 92);

    // Khung tóm tắt
    let y = PAD + headerH + 12;
    roundRect(ctx, PAD, y, CW, summaryH, 10);
    ctx.fillStyle = '#EFF6FF';
    ctx.fill();
    ctx.strokeStyle = '#BFDBFE';
    ctx.lineWidth = 1.2;
    ctx.stroke();
    ctx.fillStyle = '#1D4ED8';
    ctx.font = '800 14px system-ui, -apple-system, sans-serif';
    ctx.fillText(summaryText, PAD + 16, y + 27);

    // Header bảng kiểu App iOS (vàng chủ đạo + chữ đen đậm)
    y += summaryH + 12;
    roundRect(ctx, PAD, y, CW, tblHeadH + bodyH, 10);
    ctx.fillStyle = '#FFFFFF';
    ctx.fill();
    ctx.strokeStyle = '#CBD5E1';
    ctx.stroke();

    ctx.fillStyle = '#FFD914';
    ctx.fillRect(PAD, y, CW, tblHeadH);

    ctx.fillStyle = '#0F172A';
    ctx.font = '800 12.5px system-ui, -apple-system, sans-serif';
    if (isStaff || isHealth) {
      ctx.fillText('HẠNG', PAD + 16, y + 27);
      ctx.fillText('NHÂN VIÊN', PAD + 86, y + 27);
      ctx.fillText('DOANH THU QĐ', PAD + 370, y + 27);
      ctx.fillText('% HT DT', PAD + 595, y + 27);
      ctx.fillText(isHealth ? 'ĐIỂM SỨC KHỎE' : '% HT THI ĐUA TB', PAD + 710, y + 27);
      ctx.fillText('SỐ MÔN ĐẠT', PAD + 950, y + 27);
    } else {
      ctx.fillText('STT', PAD + 16, y + 27);
      ctx.fillText('CHƯƠNG TRÌNH THI ĐUA', PAD + 62, y + 27);
      ctx.fillText('THỰC HIỆN', PAD + 490, y + 27);
      ctx.fillText('TARGET', PAD + 640, y + 27);
      ctx.fillText('THIẾU / VƯỢT', PAD + 780, y + 27);
      ctx.fillText(isRT ? 'THỪA/THIẾU LK' : '% DỰ KIẾN', PAD + 935, y + 27);
    }

    let ry = y + tblHeadH;
    const topBgs = ['#FEF9C3', '#ECFDF5', '#FFEDD5'];
    const botBgs = ['#FEE2E2', '#FEECEC', '#FEF2F2'];

    const drawCompetitionRow = (r, stt) => {
      const pct = isRT ? r.phanTramHT : r.phanTramDuBao;
      const ok = isRT ? r.daDat : r.daDatDuBao;
      ctx.fillStyle = stt % 2 === 0 ? '#F8FAFC' : '#FFFFFF';
      ctx.fillRect(PAD + 1, ry, CW - 2, rowH - 1);

      // Thanh tiến độ phủ nền tới hết cột Chương trình Thi đua giống App
      const progMaxW = 460;
      const fillW = Math.min(1, Math.max(0, r.phanTramHT / 100)) * progMaxW;
      if (fillW > 2) {
        ctx.fillStyle = ok ? 'rgba(34, 197, 94, 0.24)' : pct >= 80 ? 'rgba(59, 130, 246, 0.18)' : 'rgba(148, 163, 184, 0.20)';
        ctx.fillRect(PAD + 1, ry + 2, fillW, rowH - 4);
      }

      ctx.strokeStyle = '#E2E8F0';
      ctx.beginPath();
      ctx.moveTo(PAD, ry + rowH);
      ctx.lineTo(PAD + CW, ry + rowH);
      ctx.stroke();

      ctx.fillStyle = '#475569';
      ctx.font = '700 13px system-ui, -apple-system, sans-serif';
      ctx.fillText(String(stt), PAD + 18, ry + 28);

      ctx.fillStyle = r.isStarred ? '#B91C1C' : '#0F172A';
      ctx.font = '700 13.5px system-ui, -apple-system, sans-serif';
      const nameTxt = `${r.isStarred ? '★ ' : ''}${r.tenNganhHang}`.slice(0, 44);
      ctx.fillText(nameTxt, PAD + 62, ry + 28);

      ctx.fillStyle = '#0F172A';
      ctx.fillText(fmtNum(r.thucHien), PAD + 490, ry + 28);
      ctx.fillText(fmtNum(r.target), PAD + 640, ry + 28);

      const diff = r.thucHien - r.target;
      ctx.fillStyle = diff >= 0 ? '#15803D' : '#DC2626';
      ctx.fillText(diff >= 0 ? `+${fmtNum(diff)}` : fmtNum(diff), PAD + 780, ry + 28);

      if (isRT) {
        if (r.lkThuaThieuSauRT !== null && r.lkThuaThieuSauRT !== undefined) {
          const v = r.lkThuaThieuSauRT;
          const isOk = v >= -0.005;
          const lbl = isOk ? `+${fmtNum(Math.max(0, v))} ✓` : `-${fmtNum(Math.abs(v))}`;
          drawStickerPill(ctx, PAD + 935, ry + 27, lbl, isOk ? '#DCFCE7' : '#FEE2E2', isOk ? '#15803D' : '#DC2626', 12);
        } else {
          ctx.fillStyle = '#94A3B8';
          ctx.fillText('—', PAD + 955, ry + 28);
        }
      } else {
        const lbl = `${fmtPct(pct)}${pct >= 100 ? ' ✓' : ''}`;
        const pillBg = pct >= 100 ? '#DCFCE7' : pct >= 85 ? '#FEF3C7' : '#FEE2E2';
        const pillFg = pct >= 100 ? '#15803D' : pct >= 85 ? '#B45309' : '#DC2626';
        drawStickerPill(ctx, PAD + 935, ry + 27, lbl, pillBg, pillFg, 12);
      }
      ry += rowH;
    };

    if (rows.length === 0) {
      ctx.fillStyle = '#64748B';
      ctx.font = '600 15px system-ui, -apple-system, sans-serif';
      ctx.fillText('Chưa có dữ liệu cho ngày đã chọn.', PAD + 24, ry + 29);
    } else if (isStaff || isHealth) {
      rows.forEach((r, idx) => {
        ctx.fillStyle = r.isTop
          ? topBgs[Math.min(idx, 2)]
          : r.isBottom
          ? botBgs[Math.min(r.fromBottom, 2)]
          : idx % 2 === 1
          ? '#F8FAFC'
          : '#FFFFFF';
        ctx.fillRect(PAD + 1, ry, CW - 2, rowH - 1);

        // Vạch nhấn trái
        ctx.fillStyle = r.isTop ? '#16A34A' : r.isBottom ? '#DC2626' : '#93C5FD';
        ctx.fillRect(PAD + 1, ry, 5, rowH - 1);

        ctx.strokeStyle = '#E2E8F0';
        ctx.beginPath();
        ctx.moveTo(PAD, ry + rowH);
        ctx.lineTo(PAD + CW, ry + rowH);
        ctx.stroke();

        // Hạng + Huy chương
        ctx.fillStyle = '#0F172A';
        ctx.font = '800 15px system-ui, -apple-system, sans-serif';
        ctx.fillText(r.medalText || `#${r.hang}`, PAD + 16, ry + 32);

        // Tên nhân viên + MSNV
        ctx.fillStyle = '#0F172A';
        ctx.font = '800 14px system-ui, -apple-system, sans-serif';
        ctx.fillText(r.hoTen || r.maNV, PAD + 86, ry + 23);
        ctx.fillStyle = '#64748B';
        ctx.font = '600 11.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(`id: ${r.maNV}`, PAD + 86, ry + 41);

        // Doanh thu QĐ + Sticker TOP/BOT
        let dtX = PAD + 370;
        if (r.badgeDT) {
          const pw = drawStickerPill(
            ctx,
            dtX,
            ry + 30,
            r.badgeDT.text,
            r.badgeDT.isTop ? '#15803D' : '#DC2626',
            '#FFFFFF',
            11
          );
          dtX += pw + 8;
        }
        ctx.fillStyle = '#15803D';
        ctx.font = '800 14.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(`${fmtNum(r.dtQD)} tr`, dtX, ry + 31);

        // % HT DT
        const ptDT = r.phanTramHTDT !== null ? fmtPct(r.phanTramHTDT) : '--';
        ctx.fillStyle = (r.phanTramHTDT || 0) >= 100 ? '#15803D' : (r.phanTramHTDT || 0) >= 80 ? '#B45309' : '#DC2626';
        ctx.font = '800 14px system-ui, -apple-system, sans-serif';
        ctx.fillText(ptDT, PAD + 595, ry + 31);

        // % HT Thi đua TB + Sticker TOP/BOT
        let tbX = PAD + 710;
        if (!isHealth && r.badgeTB) {
          const pw2 = drawStickerPill(
            ctx,
            tbX,
            ry + 30,
            r.badgeTB.text,
            r.badgeTB.isTop ? '#15803D' : '#DC2626',
            '#FFFFFF',
            11
          );
          tbX += pw2 + 8;
        }
        const metric2 = isHealth ? r.diemSucKhoe : r.phanTramHTTB;
        ctx.fillStyle = metric2 >= 95 ? '#15803D' : metric2 >= 75 ? '#B45309' : '#DC2626';
        ctx.font = '800 14px system-ui, -apple-system, sans-serif';
        ctx.fillText(fmtPct(metric2), tbX, ry + 31);

        // Số môn đạt
        ctx.fillStyle = '#334155';
        ctx.font = '700 13.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(`${r.soMonDat}/${r.tongMonGiao} môn`, PAD + 950, ry + 31);

        ry += rowH;
      });
    } else if (compBuckets) {
      let stt = 0;
      for (const b of compBuckets) {
        const datCnt = b.rows.filter((x) => (isRT ? x.daDat : x.daDatDuBao)).length;
        ctx.fillStyle = b.color;
        ctx.fillRect(PAD + 1, ry, CW - 2, groupH);
        ctx.fillStyle = '#FFFFFF';
        ctx.font = '800 12.5px system-ui, -apple-system, sans-serif';
        ctx.fillText(`${b.title} (${b.rows.length} môn)`, PAD + 14, ry + 21);
        const rightTxt = `${isRT ? 'Đạt' : 'DK đạt'}: ${datCnt}/${b.rows.length} môn`;
        ctx.fillText(rightTxt, PAD + CW - ctx.measureText(rightTxt).width - 14, ry + 21);
        ry += groupH;
        for (const r of b.rows) {
          stt += 1;
          drawCompetitionRow(r, stt);
        }
      }
    } else {
      rows.forEach((r, idx) => drawCompetitionRow(r, idx + 1));
    }

    ctx.fillStyle = '#64748B';
    ctx.font = '600 12px system-ui, -apple-system, sans-serif';
    ctx.fillText(`ĐMX Hub Web 275  •  Xuất lúc ${new Date().toLocaleString('vi-VN')}`, PAD, H - 14);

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
    computeTeamHealthReport,
    computeEventRanking,
    buildShiftReportText,
    mergeOcrJsonIntoSections,
    parsePastedTsv,
    parseProvinceExcelRows,
    renderReportCanvasBlob,
    exportHubWorkbookXlsx,
  };
})();
