(function () {
  'use strict';

  const LS_PROVINCE = 'dmx275.vtb.province';
  const LS_GSHEET_LK = 'dmx275.vtb.gsheet.lk';
  const LS_GSHEET_RT = 'dmx275.vtb.gsheet.rt';
  const IDB_NAME = 'dmx275_vtb_cache_v1';
  const IDB_STORE = 'files';
  const ALL_PROVINCES = 'Tất cả tỉnh';

  function getVtbScopeKey() {
    const u = window.state?.user;
    const tid = String(u?.tenant_id || u?.username || 'default')
      .trim()
      .toLowerCase()
      .replace(/[^a-z0-9._-]/g, '');
    return tid || 'default';
  }

  function openVtbDb() {
    return new Promise((resolve, reject) => {
      if (typeof indexedDB === 'undefined') {
        reject(new Error('No IndexedDB'));
        return;
      }
      try {
        const req = indexedDB.open(IDB_NAME, 1);
        req.onupgradeneeded = () => {
          const db = req.result;
          if (!db.objectStoreNames.contains(IDB_STORE)) {
            db.createObjectStore(IDB_STORE);
          }
        };
        req.onsuccess = () => resolve(req.result);
        req.onerror = () => reject(req.error || new Error('IDB open failed'));
      } catch (err) {
        reject(err);
      }
    });
  }

  async function idbGetVtb(key) {
    try {
      const db = await openVtbDb();
      return await new Promise((resolve) => {
        const tx = db.transaction(IDB_STORE, 'readonly');
        const req = tx.objectStore(IDB_STORE).get(key);
        req.onsuccess = () => resolve(req.result || null);
        req.onerror = () => resolve(null);
      });
    } catch {
      return null;
    }
  }

  async function idbPutVtb(key, value) {
    try {
      const db = await openVtbDb();
      await new Promise((resolve) => {
        const tx = db.transaction(IDB_STORE, 'readwrite');
        tx.objectStore(IDB_STORE).put(value, key);
        tx.oncomplete = () => resolve(true);
        tx.onerror = () => resolve(false);
      });
    } catch {
      // Bỏ qua nếu trình duyệt chặn IndexedDB (ẩn danh / thiếu bộ nhớ)
    }
  }

  async function idbDeleteVtb(key) {
    try {
      const db = await openVtbDb();
      await new Promise((resolve) => {
        const tx = db.transaction(IDB_STORE, 'readwrite');
        tx.objectStore(IDB_STORE).delete(key);
        tx.oncomplete = () => resolve(true);
        tx.onerror = () => resolve(false);
      });
    } catch {}
  }

  function fmtSavedTime(ts) {
    const n = Number(ts || 0);
    if (!Number.isFinite(n) || n <= 0) return '';
    try {
      const d = new Date(n);
      const dd = String(d.getDate()).padStart(2, '0');
      const mm = String(d.getMonth() + 1).padStart(2, '0');
      const hh = String(d.getHours()).padStart(2, '0');
      const mi = String(d.getMinutes()).padStart(2, '0');
      return `${hh}:${mi} ${dd}/${mm}`;
    } catch {
      return '';
    }
  }

  const DEFAULT_LABELS_LK = {
    targetThuc: 'Target 111% T12',
    dtThuc: 'DT thực LK',
    dkHTThuc: 'Dự kiến HT',
    targetQD: 'Target 111% T12 QĐ',
    dtQD: 'DTQĐ LK',
    dkHTQD: 'DK HT',
  };

  const DEFAULT_LABELS_RT = {
    targetThuc: 'Target Ngày (DT Thực)',
    dtThuc: 'RT DT Thực',
    dkHTThuc: 'Dự kiến % DT Thực',
    targetQD: 'Target Ngày QĐ',
    dtQD: 'RT DT QĐ',
    dkHTQD: 'Dự kiến % DT QĐ',
  };

  function normSearch(s) {
    return String(s || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[đĐ]/g, 'd')
      .toLowerCase()
      .replace(/[\r\n]+/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();
  }

  function khopTinh(tenTrongFile, tuKhoa) {
    if (!tuKhoa || tuKhoa === ALL_PROVINCES) return true;
    const a = normSearch(tenTrongFile);
    const b = normSearch(tuKhoa);
    if (!a || !b) return false;
    return a === b || a.includes(b) || b.includes(a);
  }

  function esc(s) {
    return String(s ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function docSo(val) {
    if (val === null || val === undefined || val === '') return null;
    if (typeof val === 'number') return Number.isFinite(val) ? val : null;
    let raw = String(val).trim();
    if (!raw || raw.startsWith('#')) return null;
    const isPct = raw.endsWith('%');
    if (isPct) raw = raw.slice(0, -1).trim();
    if (isPct && !raw.includes('.') && raw.includes(',')) {
      raw = raw.replace(',', '.');
    } else if (!raw.includes('.') && /^-?\d+,\d{1,2}$/.test(raw)) {
      raw = raw.replace(',', '.');
    } else {
      raw = raw.replace(/,/g, '');
    }
    const n = Number(raw);
    if (!Number.isFinite(n)) return null;
    return isPct ? n / 100 : n;
  }

  function oTai(row, col) {
    if (!Array.isArray(row) || col < 0 || col >= row.length) return '';
    const v = row[col];
    if (v === null || v === undefined) return '';
    return String(v).trim();
  }

  function rawTai(row, col) {
    if (!Array.isArray(row) || col < 0 || col >= row.length) return '';
    return row[col];
  }

  function dinhDangNgayTuExcel(raw) {
    if (raw === null || raw === undefined) return '';
    const s = String(raw).trim();
    if (!s) return '';
    if (s.includes('/') || s.includes('-')) return s;
    const serial = Number(s);
    if (Number.isFinite(serial) && serial > 30000 && serial < 70000) {
      const d = new Date(Date.UTC(1899, 11, 30) + Math.floor(serial) * 86400000);
      const dd = String(d.getUTCDate()).padStart(2, '0');
      const mm = String(d.getUTCMonth() + 1).padStart(2, '0');
      const yyyy = d.getUTCFullYear();
      return `${dd}/${mm}/${yyyy}`;
    }
    return s;
  }

  function suyDoanKenhTuTenST(tenST) {
    const up = String(tenST || '').trim().toUpperCase();
    if (up.startsWith('TGD')) return 'TGD';
    if (up.startsWith('ĐML') || up.startsWith('DML')) return 'ĐML';
    if (up.startsWith('ĐMM') || up.startsWith('DMM')) return 'ĐMM';
    if (up.startsWith('ĐMS') || up.startsWith('DMS')) return 'ĐMS';
    if (up.startsWith('ĐMX') || up.startsWith('DMX')) return 'ĐMX';
    if (up.startsWith('AAR')) return 'AAR';
    if (up.startsWith('TOPZONE') || up.startsWith('TZ_')) return 'Topzone';
    return '';
  }

  function rutGonTenMon(raw) {
    const s = String(raw || '').trim();
    const idx = s.indexOf(' - ');
    if (idx > 0 && s.slice(0, 4).toLowerCase().startsWith('t')) {
      const after = s.slice(idx + 3).trim();
      if (after) return after;
    }
    return s;
  }

  function fmtInt(v) {
    const n = Number(v || 0);
    if (!Number.isFinite(n)) return '0';
    return new Intl.NumberFormat('vi-VN', { maximumFractionDigits: 0 }).format(Math.round(n));
  }

  function fmtNum(v, digits = 2) {
    const n = Number(v || 0);
    if (!Number.isFinite(n)) return '0';
    return new Intl.NumberFormat('vi-VN', {
      minimumFractionDigits: 0,
      maximumFractionDigits: digits,
    }).format(n);
  }

  function fmtPct1(v) {
    const pct = Number(v || 0) * 100;
    if (!Number.isFinite(pct) || Math.abs(pct) < 0.05) return '0%';
    return `${pct.toFixed(1).replace('.', ',')}%`;
  }

  function sheetToRows(workbook, sheetName) {
    if (!sheetName || !workbook?.Sheets?.[sheetName]) return [];
    const XLSX = window.XLSX;
    if (!XLSX) return [];
    return XLSX.utils.sheet_to_json(workbook.Sheets[sheetName], { header: 1, raw: true, defval: '' });
  }

  function phanTichSheetVTB(cacDong, cheDo) {
    const nhanMacDinh = cheDo === 'luyKe' ? DEFAULT_LABELS_LK : DEFAULT_LABELS_RT;
    if (!cacDong || !cacDong.length) {
      return { tinh: [], kenh: [], nhanCot: nhanMacDinh, thoiGian: '', coCotQD: true, tienDoGio: null };
    }

    let thoiGian = '';
    const dsTinh = [];
    const dsKenh = [];
    let nhanCot = { ...nhanMacDinh };
    let coCotQD = true;
    let tienDoGio = null;

    let dongHeader1 = -1;
    let colTinh1 = -1;
    let colShop1 = -1;

    for (let idx = 0; idx < cacDong.length; idx++) {
      const dong = cacDong[idx] || [];
      let cTinh = -1;
      let cShop = -1;
      for (let c = 0; c < dong.length; c++) {
        const norm = normSearch(dong[c]);
        if (norm.includes('tinh/tp') || norm === 'tinh') cTinh = c;
        if (norm.includes('sl shop')) cShop = c;
      }
      if (cTinh >= 0 && cShop >= 0) {
        dongHeader1 = idx;
        colTinh1 = cTinh;
        colShop1 = cShop;

        for (let rTruoc = 0; rTruoc < idx; rTruoc++) {
          const dongTren = cacDong[rTruoc] || [];
          for (let c = 0; c < dongTren.length; c++) {
            const s = oTai(dongTren, c);
            if (!s) continue;
            const norm = normSearch(s);
            if (norm.includes('tien do gio')) {
              const td = docSo(rawTai(dongTren, c + 1));
              if (td !== null && td > 0) tienDoGio = td;
            }
            if (!thoiGian) {
              const ngayDep = dinhDangNgayTuExcel(rawTai(dongTren, c));
              if (ngayDep.includes('/')) thoiGian = ngayDep;
            }
          }
        }

        const rawTGQD = oTai(dong, cShop + 4);
        const rawDTQD = oTai(dong, cShop + 5);
        const rawDKQD = oTai(dong, cShop + 6);
        coCotQD = Boolean(rawTGQD || rawDTQD || rawDKQD);

        const sachNhan = (col, fallback) => {
          const raw = oTai(dong, col).replace(/[\r\n]+/g, ' ').trim();
          return raw || fallback;
        };
        nhanCot = {
          targetThuc: sachNhan(cShop + 1, nhanMacDinh.targetThuc),
          dtThuc: sachNhan(cShop + 2, nhanMacDinh.dtThuc),
          dkHTThuc: sachNhan(cShop + 3, nhanMacDinh.dkHTThuc),
          targetQD: sachNhan(cShop + 4, nhanMacDinh.targetQD),
          dtQD: sachNhan(cShop + 5, nhanMacDinh.dtQD),
          dkHTQD: sachNhan(cShop + 6, nhanMacDinh.dkHTQD),
        };
        break;
      }
    }

    let dongKetThucBang1 = dongHeader1;
    if (dongHeader1 >= 0) {
      for (let r = dongHeader1 + 1; r < cacDong.length; r++) {
        const dong = cacDong[r] || [];
        const tenTinh = oTai(dong, colTinh1);
        const normTinh = normSearch(tenTinh);
        if (!normTinh) continue;
        if (normTinh === 'total' || normTinh.includes('vung trung bo') || normTinh === 'tong') {
          dongKetThucBang1 = r;
          break;
        }
        if (normTinh.includes('tinh/tp') || normTinh === 'kenh') {
          dongKetThucBang1 = r - 1;
          break;
        }
        const slShop = docSo(rawTai(dong, colShop1));
        const targetThuc = docSo(rawTai(dong, colShop1 + 1));
        if (slShop === null || targetThuc === null) continue;
        dsTinh.push({
          tinh: tenTinh,
          slShop: Math.round(slShop),
          targetThuc,
          dtThuc: docSo(rawTai(dong, colShop1 + 2)) ?? 0,
          dkHTThuc: docSo(rawTai(dong, colShop1 + 3)) ?? 0,
          targetQD: docSo(rawTai(dong, colShop1 + 4)) ?? 0,
          dtQD: docSo(rawTai(dong, colShop1 + 5)) ?? 0,
          dkHTQD: docSo(rawTai(dong, colShop1 + 6)) ?? 0,
        });
        dongKetThucBang1 = r;
      }
    }

    let dongHeader2 = -1;
    let colKenh2 = -1;
    let colTinh2 = -1;
    const start2 = Math.max(0, dongKetThucBang1 + 1);
    for (let r = start2; r < cacDong.length; r++) {
      const dong = cacDong[r] || [];
      for (let c = 0; c < dong.length; c++) {
        if (normSearch(dong[c]) === 'kenh') {
          dongHeader2 = r;
          colKenh2 = c;
          colTinh2 = Math.max(0, c - 1);
          break;
        }
      }
      if (dongHeader2 >= 0) break;
    }

    if (dongHeader2 >= 0 && colKenh2 > 0) {
      for (let r = dongHeader2 + 1; r < cacDong.length; r++) {
        const dong = cacDong[r] || [];
        const tenTinh = oTai(dong, colTinh2);
        const tenKenh = oTai(dong, colKenh2);
        const normTinh = normSearch(tenTinh);
        const normKenh = normSearch(tenKenh);
        if (!normTinh && !normKenh) continue;
        if (normTinh === 'total' || normTinh.includes('vung trung bo') || normTinh === 'tong') break;
        if (!normKenh) continue;
        const targetThuc = docSo(rawTai(dong, colKenh2 + 1));
        if (targetThuc === null) continue;
        dsKenh.push({
          tinh: tenTinh,
          kenh: tenKenh,
          targetThuc,
          dtThuc: docSo(rawTai(dong, colKenh2 + 2)) ?? 0,
          dkHTThuc: docSo(rawTai(dong, colKenh2 + 3)) ?? 0,
          targetQD: docSo(rawTai(dong, colKenh2 + 4)) ?? 0,
          dtQD: docSo(rawTai(dong, colKenh2 + 5)) ?? 0,
          dkHTQD: docSo(rawTai(dong, colKenh2 + 6)) ?? 0,
        });
      }
    }

    return { tinh: dsTinh, kenh: dsKenh, nhanCot, thoiGian, coCotQD, tienDoGio };
  }

  function tongHopVTBKenhTuSheetSieuThi(cacDong, tienDoGio, vtbTinh) {
    if (!cacDong || cacDong.length <= 2) return [];
    let dongHeader = -1;
    let colTinh = -1;
    let colKenh = -1;
    let colTarget = -1;
    let colDT = -1;
    const limit = Math.min(10, cacDong.length);
    for (let idx = 0; idx < limit; idx++) {
      const dong = cacDong[idx] || [];
      let cTinh = -1;
      let cKenh = -1;
      let cTG = -1;
      let cDT = -1;
      for (let c = 0; c < dong.length; c++) {
        const norm = normSearch(dong[c]);
        if (norm === 'tinh') cTinh = c;
        else if (norm === 'kenh') cKenh = c;
        else if (norm.includes('target') && !norm.includes('qd')) {
          if (cTG < 0) cTG = c;
        } else if (norm.includes('rt dt') || norm.includes('dt thuc')) {
          if (cDT < 0) cDT = c;
        }
      }
      if (cTinh >= 0 && cKenh >= 0 && cTG >= 0 && cDT >= 0) {
        dongHeader = idx;
        colTinh = cTinh;
        colKenh = cKenh;
        colTarget = cTG;
        colDT = cDT;
        break;
      }
    }
    if (dongHeader < 0) return [];

    let heSoTienDo = tienDoGio;
    if (heSoTienDo === null) {
      for (const t of vtbTinh || []) {
        if (t.targetThuc > 0 && t.dtThuc > 0 && t.dkHTThuc > 0) {
          heSoTienDo = t.dtThuc / t.targetThuc / t.dkHTThuc;
          break;
        }
      }
    }

    const gomNhomKenh = (raw) => {
      const up = String(raw || '').trim().toUpperCase();
      if (up === 'ĐML' || up === 'DML' || up === 'ĐMM' || up === 'DMM') return 'ĐMX';
      if (up === 'DMS') return 'ĐMS';
      return up;
    };

    const order = [];
    const map = new Map();
    for (let r = dongHeader + 1; r < cacDong.length; r++) {
      const dong = cacDong[r] || [];
      const tinh = oTai(dong, colTinh);
      const kenhRaw = oTai(dong, colKenh);
      if (!tinh || !kenhRaw) continue;
      const kenh = gomNhomKenh(kenhRaw);
      const tg = docSo(rawTai(dong, colTarget)) ?? 0;
      const dt = docSo(rawTai(dong, colDT)) ?? 0;
      const key = `${normSearch(tinh)}|${kenh}`;
      if (!map.has(key)) {
        order.push(key);
        map.set(key, { tinh, kenh, target: 0, dt: 0 });
      }
      const cur = map.get(key);
      cur.target += tg;
      cur.dt += dt;
    }

    return order
      .map((k) => map.get(k))
      .filter((x) => x && (x.target > 0 || x.dt !== 0))
      .map((item) => {
        let dk = 0;
        if (item.target > 0 && heSoTienDo && heSoTienDo > 0) {
          dk = item.dt / item.target / heSoTienDo;
        } else if (item.target > 0) {
          dk = item.dt / item.target;
        }
        return {
          tinh: item.tinh,
          kenh: item.kenh,
          targetThuc: item.target,
          dtThuc: item.dt,
          dkHTThuc: dk,
          targetQD: 0,
          dtQD: 0,
          dkHTQD: 0,
        };
      });
  }

  function phanTichSheetSieuThi(cacDong) {
    if (!cacDong || !cacDong.length) return { danhSach: [], thoiGian: '', coCotDK111: false };
    let thoiGian = '';
    let dongHeader = -1;
    let colTinh = -1;
    let colBoss = -1;
    let colKenhXH = -1;
    let colKenh = -1;
    let colMaCN = -1;
    let colTenST = -1;
    let colDK1 = -1;
    let colDK2 = -1;
    let colSLST = -1;
    let colXH = -1;
    let colXepHang = -1;

    const limit = Math.min(10, cacDong.length);
    for (let idx = 0; idx < limit; idx++) {
      const dong = cacDong[idx] || [];
      let cTinh = -1;
      let cTenST = -1;
      for (let c = 0; c < dong.length; c++) {
        const norm = normSearch(dong[c]);
        if (norm === 'tinh') cTinh = c;
        if (norm.includes('ten st') || norm === 'sieu thi') cTenST = c;
      }
      if (cTinh >= 0 && cTenST >= 0) {
        dongHeader = idx;
        colTinh = cTinh;
        colTenST = cTenST;
        for (let c = 0; c < dong.length; c++) {
          const norm = normSearch(dong[c]);
          if (norm.includes('boss')) colBoss = c;
          else if (norm.includes('kenh xep hang')) colKenhXH = c;
          else if (norm === 'kenh') colKenh = c;
          else if (norm.includes('ma chi nhanh') || norm.includes('ma kho') || norm.includes('ma st')) colMaCN = c;
          else if (norm.includes('111%')) colDK2 = c;
          else if (norm.includes('dk ht') || norm.includes('dk % ht')) {
            if (colDK1 < 0) colDK1 = c;
          } else if (norm.includes('sl st')) colSLST = c;
          else if (norm === 'xh') colXH = c;
          else if (norm.includes('dk xh') || norm === 'xep hang') colXepHang = c;
        }
        if (idx > 0) {
          for (const val of cacDong[idx - 1] || []) {
            const s = dinhDangNgayTuExcel(val);
            if (s.includes('/')) {
              thoiGian = s;
              break;
            }
          }
        }
        break;
      }
    }

    if (dongHeader < 0 || colTinh < 0 || colTenST < 0) {
      return { danhSach: [], thoiGian, coCotDK111: false };
    }
    if (colKenhXH < 0) colKenhXH = colKenh;

    const ketQua = [];
    for (let r = dongHeader + 1; r < cacDong.length; r++) {
      const dong = cacDong[r] || [];
      const tinh = oTai(dong, colTinh);
      const tenST = oTai(dong, colTenST);
      if (!tinh || !tenST) continue;

      const kenhXH = colKenhXH >= 0 ? oTai(dong, colKenhXH) : '';
      const kenh = colKenh >= 0 ? oTai(dong, colKenh) : kenhXH;
      const boss = colBoss >= 0 ? oTai(dong, colBoss) : '';
      const maCN = colMaCN >= 0 ? oTai(dong, colMaCN) : '';
      const dk1 = colDK1 >= 0 ? (docSo(rawTai(dong, colDK1)) ?? 0) : 0;
      const dk2 = colDK2 >= 0 ? docSo(rawTai(dong, colDK2)) : null;
      const slST = colSLST >= 0 ? Math.round(docSo(rawTai(dong, colSLST)) ?? 0) : 0;
      const xhSo = colXH >= 0 ? Math.round(docSo(rawTai(dong, colXH)) ?? 0) : 0;
      const xhText = colXepHang >= 0 ? oTai(dong, colXepHang) : '';
      const normXH = normSearch(xhText);
      const loaiXepHang = normXH.includes('top') ? 'top' : normXH.includes('bot') ? 'bottom' : 'giua';

      ketQua.push({
        tinh,
        boss,
        kenhXepHang: kenhXH || kenh || suyDoanKenhTuTenST(tenST),
        kenh: kenh || kenhXH || suyDoanKenhTuTenST(tenST),
        maChiNhanh: maCN,
        tenST,
        dkHTChinh: dk1,
        dkHTPhu: dk2,
        slSTTrongKenh: slST,
        xepHangSo: xhSo,
        xepHangText: xhText,
        loaiXepHang,
      });
    }

    return { danhSach: ketQua, thoiGian, coCotDK111: colDK2 >= 0 };
  }

  function phanTichSheetThiDua(cacDong) {
    if (!cacDong || !cacDong.length) return { cacNhom: [], thoiGian: '' };
    let thoiGian = '';
    let dongHeader = -1;
    let colTinh = -1;
    let colNHDat = -1;
    const cotMon = [];

    const limit = Math.min(10, cacDong.length);
    for (let idx = 0; idx < limit; idx++) {
      const dong = cacDong[idx] || [];
      let cTinh = -1;
      let cNHDat = -1;
      for (let c = 0; c < dong.length; c++) {
        const norm = normSearch(dong[c]);
        if (norm === 'tinh') cTinh = c;
        if (norm.includes('nh') && norm.includes('dat')) cNHDat = c;
      }
      if (cTinh >= 0 && cNHDat >= 0) {
        dongHeader = idx;
        colTinh = cTinh;
        colNHDat = cNHDat;
        for (let c = cNHDat + 1; c < dong.length; c++) {
          const ten = oTai(dong, c);
          if (ten && ten !== '0' && !ten.startsWith('#')) {
            cotMon.push({ cot: c, ten });
          }
        }
        for (let rTruoc = 0; rTruoc < idx && !thoiGian; rTruoc++) {
          for (const val of cacDong[rTruoc] || []) {
            const s = dinhDangNgayTuExcel(val);
            if (s.includes('/')) {
              thoiGian = s;
              break;
            }
          }
        }
        break;
      }
    }

    if (dongHeader < 0 || colTinh < 0 || colNHDat < 0) return { cacNhom: [], thoiGian };

    const cacNhom = [];
    let tenNhomHienTai = 'NHÓM CHUNG';
    let cacTinhNhomHienTai = [];
    const luuNhom = () => {
      if (cacTinhNhomHienTai.length) {
        cacNhom.push({ tenNhom: tenNhomHienTai, cacTinh: cacTinhNhomHienTai });
        cacTinhNhomHienTai = [];
      }
    };

    for (let r = dongHeader + 1; r < cacDong.length; r++) {
      const dong = cacDong[r] || [];
      const ten = oTai(dong, colTinh);
      const norm = normSearch(ten);
      if (!norm) continue;
      if (norm.includes('vung trung bo') || norm === 'total' || norm === 'tong') break;
      if (norm.startsWith('nhom ') || norm === 'nhom1' || norm === 'nhom2' || norm === 'nhom3') {
        luuNhom();
        tenNhomHienTai = ten.toUpperCase();
        continue;
      }

      const nhDatRaw = oTai(dong, colNHDat);
      let soDat = 0;
      let tongMon = 0;
      if (nhDatRaw.includes('/')) {
        const parts = nhDatRaw.split('/');
        if (parts.length === 2) {
          soDat = parseInt(parts[0].trim(), 10) || 0;
          tongMon = parseInt(parts[1].trim(), 10) || 0;
        }
      }

      const cacMon = [];
      for (const cm of cotMon) {
        const raw = rawTai(dong, cm.cot);
        if (raw === '' || raw === null || raw === undefined) continue;
        const val = docSo(raw);
        if (val !== null) cacMon.push({ tenMon: cm.ten, phanTram: val });
      }

      if (cacMon.length || nhDatRaw) {
        if (!tongMon) tongMon = cacMon.length;
        const avg = cacMon.length ? cacMon.reduce((a, b) => a + b.phanTram, 0) / cacMon.length : 0;
        cacTinhNhomHienTai.push({
          tinh: ten,
          tenNhom: tenNhomHienTai,
          nhDatText: nhDatRaw || `${soDat}/${tongMon}`,
          soMonDat: soDat,
          tongSoMon: tongMon,
          trungBinhPhanTram: avg,
          cacMon,
        });
      }
    }
    luuNhom();
    return { cacNhom, thoiGian };
  }

  function phanTichSheetBossThiDua(cacDong) {
    if (!cacDong || !cacDong.length) return [];
    let dongHeader = -1;
    let colTinh = -1;
    let colBoss = -1;
    let colKenh = -1;
    let colMaST = -1;
    let colTenST = -1;
    let colSoNHDat = -1;
    let colTongNH = -1;
    let colTyLeDat = -1;
    let colSLST = -1;
    let colXHST = -1;
    let colXepHangTD = -1;
    const cotMon = [];

    const limit = Math.min(10, cacDong.length);
    for (let idx = 0; idx < limit; idx++) {
      const dong = cacDong[idx] || [];
      let cST = -1;
      let cSoDat = -1;
      for (let c = 0; c < dong.length; c++) {
        const norm = normSearch(dong[c]);
        if (norm === 'sieu thi' || norm.includes('ten st')) cST = c;
        if (norm.includes('so nh dat')) cSoDat = c;
      }
      if (cST >= 0 && cSoDat >= 0) {
        dongHeader = idx;
        colTenST = cST;
        colSoNHDat = cSoDat;
        for (let c = 0; c < dong.length; c++) {
          const norm = normSearch(dong[c]);
          if (norm === 'tinh') colTinh = c;
          else if (norm === 'boss') colBoss = c;
          else if (norm === 'kenh') colKenh = c;
          else if (norm === 'ma st' || norm.includes('ma chi nhanh') || norm.includes('ma kho')) colMaST = c;
          else if (norm === 'tong nh') colTongNH = c;
          else if (norm.includes('ty le dat')) colTyLeDat = c;
          else if (norm === 'sl st') colSLST = c;
          else if (norm === 'xh st') colXHST = c;
          else if (norm.includes('xep hang thi dua')) colXepHangTD = c;
        }
        const startMon = Math.max(colTyLeDat, colXepHangTD, colTongNH, colSoNHDat) + 1;
        for (let c = startMon; c < dong.length; c++) {
          const rawTen = oTai(dong, c);
          if (rawTen && rawTen !== '0' && !rawTen.startsWith('#')) {
            cotMon.push({ cot: c, ten: rutGonTenMon(rawTen) });
          }
        }
        break;
      }
    }

    if (dongHeader < 0 || colTenST < 0 || colSoNHDat < 0) return [];
    const ketQua = [];
    const seen = new Set();
    for (let r = dongHeader + 1; r < cacDong.length; r++) {
      const dong = cacDong[r] || [];
      const tenST = oTai(dong, colTenST);
      if (!tenST) continue;
      const khoa = normSearch(tenST);
      if (seen.has(khoa)) continue;

      const soDatVal = docSo(rawTai(dong, colSoNHDat));
      const tongNHVal = colTongNH >= 0 ? docSo(rawTai(dong, colTongNH)) : null;
      if (soDatVal === null && tongNHVal === null) continue;

      const cacMon = [];
      for (const cm of cotMon) {
        const raw = rawTai(dong, cm.cot);
        if (raw === '' || raw === null || raw === undefined) continue;
        const val = docSo(raw);
        if (val !== null) cacMon.push({ tenMon: cm.ten, phanTram: val });
      }
      const soDat = Math.round(soDatVal ?? 0);
      const tongNH = Math.round(tongNHVal ?? cacMon.length);
      const tyLe =
        colTyLeDat >= 0
          ? (docSo(rawTai(dong, colTyLeDat)) ?? (tongNH > 0 ? soDat / tongNH : 0))
          : tongNH > 0
          ? soDat / tongNH
          : 0;

      seen.add(khoa);
      ketQua.push({
        tinh: colTinh >= 0 ? oTai(dong, colTinh) : '',
        boss: colBoss >= 0 ? oTai(dong, colBoss) : '',
        kenh: (colKenh >= 0 ? oTai(dong, colKenh) : '') || suyDoanKenhTuTenST(tenST),
        maST: colMaST >= 0 ? oTai(dong, colMaST) : '',
        tenST,
        soNHDat: soDat,
        tongNH,
        tyLeDat: tyLe,
        slST: colSLST >= 0 ? Math.round(docSo(rawTai(dong, colSLST)) ?? 0) : 0,
        xhST: colXHST >= 0 ? Math.round(docSo(rawTai(dong, colXHST)) ?? 0) : 0,
        xepHangThiDua: colXepHangTD >= 0 ? oTai(dong, colXepHangTD) : '',
        cacMon,
      });
    }
    return ketQua;
  }

  function phanTichSheetDataThiDuaRT(cacDong, mapSTTheoMa, mapSTTheoTen) {
    if (!cacDong || cacDong.length <= 1) return [];
    let dongHeader = -1;
    let colTinh = -1;
    let colKenh = -1;
    let colMaKho = -1;
    let colTenST = -1;
    let colRT = -1;
    let colDK = -1;

    const limit = Math.min(5, cacDong.length);
    for (let idx = 0; idx < limit; idx++) {
      const dong = cacDong[idx] || [];
      let cMa = -1;
      let cTen = -1;
      for (let c = 0; c < dong.length; c++) {
        const norm = normSearch(dong[c]);
        if (norm === 'tinh' || norm === 'tinh/tp') colTinh = c;
        else if (norm === 'kenh') colKenh = c;
        else if (norm === 'ma kho' || norm === 'ma st' || norm.includes('ma chi nhanh')) cMa = c;
        else if (norm.includes('ten sieu thi') || norm === 'sieu thi' || norm.includes('ten st')) cTen = c;
        else if (norm.includes('dk % ht') || norm.includes('dk ht') || norm.includes('dk cuoi ngay') || norm.includes('% dk')) {
          if (colDK < 0) colDK = c;
        } else if (
          norm.includes('hoan thanh realtime') ||
          norm.includes('% ht rt') ||
          norm === 'ht rt' ||
          norm.includes('ht realtime') ||
          norm === '% ht'
        ) {
          if (colRT < 0) colRT = c;
        }
      }
      if (cMa >= 0 && cTen >= 0) {
        dongHeader = idx;
        colMaKho = cMa;
        colTenST = cTen;
        break;
      }
    }

    if (dongHeader < 0 || colMaKho < 0 || colTenST < 0 || (colRT < 0 && colDK < 0)) return [];
    const order = [];
    const map = new Map();
    for (let r = dongHeader + 1; r < cacDong.length; r++) {
      const dong = cacDong[r] || [];
      const maKho = oTai(dong, colMaKho);
      const tenST = oTai(dong, colTenST);
      if (!maKho && !tenST) continue;
      const khoa = maKho || normSearch(tenST);
      if (!map.has(khoa)) {
        const tinh = colTinh >= 0 ? oTai(dong, colTinh) : '';
        let kenh = colKenh >= 0 ? oTai(dong, colKenh) : '';
        if (!kenh) {
          const info = mapSTTheoMa.get(maKho) || mapSTTheoTen.get(normSearch(tenST));
          kenh = info?.kenh || suyDoanKenhTuTenST(tenST);
        }
        order.push(khoa);
        map.set(khoa, { tinh, kenh, maKho, tenST, soMonRT: 0, soMonDK: 0 });
      }
      const cur = map.get(khoa);
      if (colRT >= 0) {
        const vRT = docSo(rawTai(dong, colRT));
        if (vRT !== null && vRT >= 1.0) cur.soMonRT += 1;
      }
      if (colDK >= 0) {
        const vDK = docSo(rawTai(dong, colDK));
        if (vDK !== null && vDK >= 1.0) cur.soMonDK += 1;
      }
    }
    return order.map((k) => map.get(k));
  }

  function phanTichSheetDataThiDuaChiTiet(cacDong, mapSTTheoMa, mapSTTheoTen) {
    if (!cacDong || cacDong.length <= 1) return [];
    let dongHeader = -1;
    let colTinh = -1;
    let colKenh = -1;
    let colBoss = -1;
    let colMaKho = -1;
    let colTenST = -1;
    let colMon = -1;
    let colTarget = -1;
    let colThucHien = -1;
    let colRT = -1;
    let colDK = -1;
    let colXH = -1;

    const limit = Math.min(6, cacDong.length);
    for (let idx = 0; idx < limit; idx++) {
      const dong = cacDong[idx] || [];
      let cMa = -1;
      let cTen = -1;
      let cMon = -1;
      let cTinh = -1;
      let cKenh = -1;
      let cBoss = -1;
      let cTarget = -1;
      let cThucHien = -1;
      let cRT = -1;
      let cDK = -1;
      let cXH = -1;

      for (let c = 0; c < dong.length; c++) {
        const norm = normSearch(dong[c]);
        if (!norm) continue;
        if (norm === 'tinh' || norm === 'tinh/tp') cTinh = c;
        else if (norm === 'khu vuc') {
          if (cTinh < 0) cTinh = c;
        } else if (norm === 'kenh') cKenh = c;
        else if (norm === 'boss' || norm === 'qlst' || norm === 'am' || norm.includes('quan ly')) cBoss = c;
        else if (norm === 'ma kho' || norm === 'ma st' || norm === 'ma sieu thi' || norm.includes('ma chi nhanh')) cMa = c;
        else if (norm.includes('ten sieu thi') || norm === 'sieu thi' || norm.includes('ten st') || norm === 'ten kho') cTen = c;
        else if (
          norm.includes('chuong trinh') ||
          norm.includes('nganh hang') ||
          norm.includes('mon thi dua') ||
          norm === 'mon' ||
          norm.includes('ten mon') ||
          norm.includes('nhom hang') ||
          norm.includes('hang muc') ||
          norm === 'thi dua' ||
          norm.includes('tieu chi')
        ) {
          if (cMon < 0) cMon = c;
        } else if (
          norm.includes('% ht du kien') ||
          norm.includes('ht du kien') ||
          norm.includes('dk % ht') ||
          norm.includes('dk ht') ||
          norm.includes('dk cuoi ngay') ||
          norm.includes('% dk') ||
          norm.includes('du kien % ht') ||
          norm.includes('du kien hoan thanh') ||
          norm.includes('du kien luy ke') ||
          (norm.includes('du kien') && !norm.includes('target'))
        ) {
          if (cDK < 0) cDK = c;
        } else if (
          norm.includes('hoan thanh realtime') ||
          norm.includes('% ht rt') ||
          norm === 'ht rt' ||
          norm.includes('ht realtime') ||
          norm === '% ht' ||
          norm === 'ht' ||
          norm.includes('% hoan thanh') ||
          norm.includes('ty le ht') ||
          norm.includes('hoan thanh')
        ) {
          if (cRT < 0) cRT = c;
        } else if (norm.includes('target') || norm.includes('chi tieu') || norm.includes('ke hoach') || norm.includes('muc tieu')) {
          if (cTarget < 0) cTarget = c;
        } else if (
          norm.includes('thuc hien') ||
          norm.includes('luy ke') ||
          norm === 'dt' ||
          norm === 'sl' ||
          norm.includes('ket qua') ||
          norm.includes('doanh thu')
        ) {
          if (cThucHien < 0) cThucHien = c;
        } else if (norm.includes('xep hang') || norm === 'xh' || norm.includes('top') || norm.includes('phan loai')) {
          if (cXH < 0) cXH = c;
        }
      }

      if (cTen >= 0 && (cMon >= 0 || cRT >= 0 || cDK >= 0)) {
        dongHeader = idx;
        colTinh = cTinh;
        colKenh = cKenh;
        colBoss = cBoss;
        colMaKho = cMa;
        colTenST = cTen;
        colMon = cMon;
        colTarget = cTarget;
        colThucHien = cThucHien;
        colRT = cRT;
        colDK = cDK;
        colXH = cXH;
        break;
      }
    }

    if (dongHeader < 0 || colTenST < 0) return [];
    if (colMon < 0) {
      const used = new Set([colTinh, colKenh, colBoss, colMaKho, colTenST, colTarget, colThucHien, colRT, colDK, colXH]);
      const sample = cacDong[dongHeader + 1] || [];
      for (let c = 0; c < (cacDong[dongHeader] || []).length; c++) {
        if (used.has(c)) continue;
        const val = oTai(sample, c);
        if (val && docSo(val) === null) {
          colMon = c;
          break;
        }
      }
    }
    if (colMon < 0) return [];
    if (colDK < 0 && colRT < 0) {
      const used = new Set([colTinh, colKenh, colBoss, colMaKho, colTenST, colMon, colTarget, colXH]);
      if (!used.has(9)) colDK = 9;
    }

    const ketQua = [];
    for (let r = dongHeader + 1; r < cacDong.length; r++) {
      const dong = cacDong[r] || [];
      const tenST = oTai(dong, colTenST);
      const tenMon = oTai(dong, colMon);
      if (!tenST || !tenMon) continue;

      const maKho = colMaKho >= 0 ? oTai(dong, colMaKho) : '';
      const tinh = colTinh >= 0 ? oTai(dong, colTinh) : '';
      let kenh = colKenh >= 0 ? oTai(dong, colKenh) : '';
      let boss = colBoss >= 0 ? oTai(dong, colBoss) : '';
      if (!kenh || !boss) {
        const info = mapSTTheoMa.get(maKho) || mapSTTheoTen.get(normSearch(tenST));
        if (!kenh) kenh = info?.kenh || '';
        if (!boss) boss = info?.boss || '';
      }
      if (!kenh) kenh = suyDoanKenhTuTenST(tenST);
      const target = colTarget >= 0 ? docSo(rawTai(dong, colTarget)) : null;
      const thucHien = colThucHien >= 0 ? docSo(rawTai(dong, colThucHien)) : null;
      const rawRT = colRT >= 0 ? docSo(rawTai(dong, colRT)) : null;
      const rawDK = colDK >= 0 ? docSo(rawTai(dong, colDK)) : null;
      let ht = 0;
      if (rawDK !== null) ht = rawDK;
      else if (rawRT !== null) ht = rawRT;
      else if (target !== null && target > 0 && thucHien !== null) ht = thucHien / target;

      if (colTarget >= 0 && (target ?? 0) <= 0.00001 && ht <= 0.00001) continue;

      ketQua.push({
        tinh,
        kenh,
        boss,
        maKho,
        tenST,
        tenMon,
        target,
        thucHien,
        phanTramHT: ht,
        phanTramDK: rawDK,
        xepHangGoc: colXH >= 0 ? oTai(dong, colXH) : '',
      });
    }
    return ketQua;
  }

  function parseWorkbookVTB(workbook, tenFile, cheDo) {
    let sheetVTB = null;
    let sheetST = null;
    let sheetTD = null;
    let sheetBoss = null;
    let sheetDataTD = null;

    for (const name of workbook.SheetNames || []) {
      const clean = normSearch(name).replace(/\s+/g, '');
      if (clean === 'vtb') sheetVTB = name;
      else if (clean === 'sieuthi' || clean === 'rt_dthu' || clean === 'rtst') sheetST = name;
      else if (clean === 'thidua') sheetTD = name;
      else if (clean === 'boss' || clean === 'rt_thidua') sheetBoss = name;
      else if (clean === 'data_thidua' || clean === 'datathidua' || clean === 'datathiduart') sheetDataTD = name;
    }

    const rowsVTB = sheetToRows(workbook, sheetVTB);
    const rowsST = sheetToRows(workbook, sheetST);
    const rowsTD = sheetToRows(workbook, sheetTD);
    const rowsBoss = sheetToRows(workbook, sheetBoss);
    const rowsDataTD = sheetToRows(workbook, sheetDataTD);

    const kqVTB = phanTichSheetVTB(rowsVTB, cheDo);
    const kqST = phanTichSheetSieuThi(rowsST);
    const kqTD = phanTichSheetThiDua(rowsTD);

    let thoiGian = kqST.thoiGian || kqVTB.thoiGian || kqTD.thoiGian || '';
    let vtbKenh = kqVTB.kenh;
    if (!vtbKenh.length && rowsST.length) {
      vtbKenh = tongHopVTBKenhTuSheetSieuThi(rowsST, kqVTB.tienDoGio, kqVTB.tinh);
    }

    const mapSTTheoMa = new Map();
    const mapSTTheoTen = new Map();
    for (const st of kqST.danhSach) {
      const info = { kenh: st.kenh || st.kenhXepHang, boss: st.boss };
      if (st.maChiNhanh) mapSTTheoMa.set(st.maChiNhanh, info);
      const kt = normSearch(st.tenST);
      if (kt) mapSTTheoTen.set(kt, info);
    }

    const kqBoss = phanTichSheetBossThiDua(rowsBoss);
    const kqDataRT = cheDo === 'realtime' ? phanTichSheetDataThiDuaRT(rowsDataTD, mapSTTheoMa, mapSTTheoTen) : [];
    const kqDataMon = phanTichSheetDataThiDuaChiTiet(rowsDataTD, mapSTTheoMa, mapSTTheoTen);

    const danhSachTinh = [];
    const seenT = new Set();
    for (const d of kqVTB.tinh) {
      const k = normSearch(d.tinh);
      if (k && !seenT.has(k)) {
        seenT.add(k);
        danhSachTinh.push(d.tinh);
      }
    }
    if (!danhSachTinh.length) {
      for (const n of kqTD.cacNhom) {
        for (const d of n.cacTinh) {
          const k = normSearch(d.tinh);
          if (k && !seenT.has(k)) {
            seenT.add(k);
            danhSachTinh.push(d.tinh);
          }
        }
      }
    }

    return {
      cheDo,
      tenFile,
      thoiGianBaoCao: thoiGian,
      nhanCotVTB: kqVTB.nhanCot,
      vtbTinh: kqVTB.tinh,
      vtbKenh,
      sieuThi: kqST.danhSach,
      nhomThiDua: kqTD.cacNhom,
      thiDuaSieuThi: kqBoss,
      xhSieuThiRT: kqDataRT,
      dataThiDuaMon: kqDataMon,
      coCotDK111: kqST.coCotDK111,
      coCotQD: kqVTB.coCotQD,
      danhSachTinh,
    };
  }

  // ==================== STATE ====================
  const vtbState = {
    cheDo: 'luyKe', // 'luyKe' | 'realtime'
    tabCon: 'vtb', // 'vtb' | 'xh7tinh' | 'thidua'
    tinhDangChon: localStorage.getItem(LS_PROVINCE) || 'Quảng Ngãi',
    boLocST: 'all', // 'all' | 'top35' | 'bot35'
    kenhST: 'ALL',
    xh7TinhTheoQD: false,
    cheDoThiDua: 'tinh', // 'tinh' | 'xhThiDua' | 'xhDoanhThu' | 'locMon'
    monDangChon: '',
    boLocTopBotMon: 'all', // 'all' | 'top' | 'bot'
    kenhLocMon: 'ALL',
    searchQuery: '',
    showSourcePanel: false,
    gsheetLK: localStorage.getItem(LS_GSHEET_LK) || '',
    gsheetRT: localStorage.getItem(LS_GSHEET_RT) || '',
    duLieuLK: null,
    duLieuRT: null,
    loadingMsg: '',
    hydratedScope: '',
    hydrating: false,
    syncingCloud: false,
  };

  let hydratePromise = null;

  async function persistVtbData(cheDo, parsed) {
    const scope = getVtbScopeKey();
    const key = `${scope}:${cheDo}`;
    await idbPutVtb(key, parsed);

    // Đồng bộ ngầm lên Cloudflare R2 để mở trên máy khác / điện thoại vẫn tự có sẵn file
    try {
      vtbState.syncingCloud = true;
      await fetch('/api/hub/vtb-cache', {
        method: 'POST',
        credentials: 'same-origin',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ cheDo, data: parsed }),
      });
    } catch {
      // Đã có bản lưu IndexedDB cục bộ nên không báo lỗi làm phiền người dùng
    } finally {
      vtbState.syncingCloud = false;
    }
  }

  async function clearSavedVtbData(cheDo, onRender) {
    const scope = getVtbScopeKey();
    if (cheDo === 'luyKe') vtbState.duLieuLK = null;
    else if (cheDo === 'realtime') vtbState.duLieuRT = null;
    await idbDeleteVtb(`${scope}:${cheDo}`);
    try {
      await fetch(`/api/hub/vtb-cache?cheDo=${encodeURIComponent(cheDo)}`, {
        method: 'DELETE',
        credentials: 'same-origin',
      });
    } catch {}
    window.DMX275Core?.showToast?.(`Đã xóa file ${cheDo === 'luyKe' ? 'Lũy kế' : 'Realtime'} đã lưu.`);
    onRender?.();
  }

  function ensureHydratedVtb(onRender) {
    const scope = getVtbScopeKey();
    if (vtbState.hydratedScope === scope) return;
    if (hydratePromise) return;
    if (vtbState.hydratedScope && vtbState.hydratedScope !== scope) {
      vtbState.duLieuLK = null;
      vtbState.duLieuRT = null;
    }

    vtbState.hydrating = true;
    hydratePromise = (async () => {
      let changed = false;
      try {
        // 1. Nạp tức thì từ IndexedDB cục bộ trên trình duyệt
        const [localLK, localRT] = await Promise.all([
          idbGetVtb(`${scope}:luyKe`),
          idbGetVtb(`${scope}:realtime`),
        ]);
        if (localLK && !vtbState.duLieuLK) {
          vtbState.duLieuLK = localLK;
          changed = true;
        }
        if (localRT && !vtbState.duLieuRT) {
          vtbState.duLieuRT = localRT;
          changed = true;
        }
        if (changed) {
          if (vtbState.cheDo === 'luyKe' && !vtbState.duLieuLK && vtbState.duLieuRT) {
            vtbState.cheDo = 'realtime';
          } else if (vtbState.cheDo === 'realtime' && !vtbState.duLieuRT && vtbState.duLieuLK) {
            vtbState.cheDo = 'luyKe';
          }
          onRender?.();
        }

        // 2. Đối chiếu bản lưu trên Cloudflare R2 (đồng bộ đa thiết bị PC <-> Điện thoại)
        const resp = await fetch('/api/hub/vtb-cache', { credentials: 'same-origin' }).catch(() => null);
        if (resp && resp.ok) {
          const cloud = await resp.json().catch(() => null);
          let cloudUpdated = false;
          if (cloud?.luyKe && typeof cloud.luyKe === 'object') {
            const curTs = Number(vtbState.duLieuLK?.savedAt || 0);
            const cloudTs = Number(cloud.luyKe.savedAt || 0);
            if (!vtbState.duLieuLK || cloudTs > curTs) {
              vtbState.duLieuLK = cloud.luyKe;
              await idbPutVtb(`${scope}:luyKe`, cloud.luyKe);
              cloudUpdated = true;
            }
          }
          if (cloud?.realtime && typeof cloud.realtime === 'object') {
            const curTs = Number(vtbState.duLieuRT?.savedAt || 0);
            const cloudTs = Number(cloud.realtime.savedAt || 0);
            if (!vtbState.duLieuRT || cloudTs > curTs) {
              vtbState.duLieuRT = cloud.realtime;
              await idbPutVtb(`${scope}:realtime`, cloud.realtime);
              cloudUpdated = true;
            }
          }
          if (cloudUpdated) {
            if (vtbState.cheDo === 'luyKe' && !vtbState.duLieuLK && vtbState.duLieuRT) {
              vtbState.cheDo = 'realtime';
            } else if (vtbState.cheDo === 'realtime' && !vtbState.duLieuRT && vtbState.duLieuLK) {
              vtbState.cheDo = 'luyKe';
            }
            onRender?.();
          }
        }
      } finally {
        vtbState.hydratedScope = scope;
        vtbState.hydrating = false;
        hydratePromise = null;
        if (!changed) onRender?.();
      }
    })();
  }

  function getActiveData() {
    return vtbState.cheDo === 'luyKe' ? vtbState.duLieuLK : vtbState.duLieuRT;
  }

  function matchKenhFilter(kenhVal, filterVal) {
    if (!filterVal || filterVal === 'ALL') return true;
    const up = String(kenhVal || '').trim().toUpperCase();
    if (filterVal === 'DIEN_MAY') {
      return ['ĐMX', 'DMX', 'ĐMS', 'DMS', 'ĐML', 'DML', 'ĐMM', 'DMM'].some((k) => up.includes(k));
    }
    return normSearch(kenhVal) === normSearch(filterVal);
  }

  function getFilteredStores(data) {
    if (!data) return [];
    const q = normSearch(vtbState.searchQuery);
    return (data.sieuThi || []).filter((st) => {
      if (!khopTinh(st.tinh, vtbState.tinhDangChon)) return false;
      if (!matchKenhFilter(st.kenhXepHang || st.kenh, vtbState.kenhST)) return false;
      if (vtbState.boLocST === 'top35' && st.loaiXepHang !== 'top') return false;
      if (vtbState.boLocST === 'bot35' && st.loaiXepHang !== 'bottom') return false;
      if (q) {
        const hay = normSearch(`${st.tenST} ${st.boss} ${st.maChiNhanh} ${st.kenh} ${st.tinh}`);
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }

  function pctColorClass(pctDecimal) {
    const p = Number(pctDecimal || 0) * 100;
    if (p >= 100) return 'vtb-ok';
    if (p >= 80) return 'vtb-warn';
    return 'vtb-bad';
  }

  function renderProgressBar(pctDecimal) {
    const p = Math.max(0, Math.min(100, Number(pctDecimal || 0) * 100));
    const cls = pctColorClass(pctDecimal);
    return `<div class="vtb-prog"><div class="vtb-prog-fill ${cls}" style="width:${p.toFixed(1)}%"></div></div>`;
  }

  // ==================== TAB 1: VTB ====================
  function renderTabVTB(data) {
    const tinhRows = (data.vtbTinh || []).filter((d) => khopTinh(d.tinh, vtbState.tinhDangChon));
    const kenhRows = (data.vtbKenh || []).filter((d) => khopTinh(d.tinh, vtbState.tinhDangChon));
    const lbl = data.nhanCotVTB || DEFAULT_LABELS_LK;

    let sumShop = 0;
    let sumTGThuc = 0;
    let sumDTThuc = 0;
    let sumTGQD = 0;
    let sumDTQD = 0;
    let dkThuc = 0;
    let dkQD = 0;
    for (const r of tinhRows) {
      sumShop += r.slShop;
      sumTGThuc += r.targetThuc;
      sumDTThuc += r.dtThuc;
      sumTGQD += r.targetQD;
      sumDTQD += r.dtQD;
    }
    if (tinhRows.length === 1) {
      dkThuc = tinhRows[0].dkHTThuc;
      dkQD = tinhRows[0].dkHTQD;
    } else if (tinhRows.length > 1) {
      dkThuc = tinhRows.reduce((a, b) => a + b.dkHTThuc * b.targetThuc, 0) / (sumTGThuc || 1);
      dkQD = tinhRows.reduce((a, b) => a + b.dkHTQD * b.targetQD, 0) / (sumTGQD || 1);
    }

    const kenhSet = new Set();
    for (const st of data.sieuThi || []) {
      if (khopTinh(st.tinh, vtbState.tinhDangChon) && (st.kenhXepHang || st.kenh)) {
        kenhSet.add(st.kenhXepHang || st.kenh);
      }
    }
    const kenhOptions = Array.from(kenhSet).sort();
    const filteredStores = getFilteredStores(data);

    // Group stores by kenhXepHang
    const byKenh = new Map();
    for (const st of filteredStores) {
      const k = st.kenhXepHang || st.kenh || 'Khác';
      if (!byKenh.has(k)) byKenh.set(k, []);
      byKenh.get(k).push(st);
    }

    const pctTone = (pct) => (pct >= 1 ? 'is-ok' : pct >= 0.8 ? 'is-warn' : 'is-bad');

    return `
      <div class="vtb-kpi-grid">
        <div class="vtb-kpi-card vtb-kpi-thuc">
          <div class="vtb-kpi-lbl">${esc(lbl.targetThuc)}</div>
          <div class="vtb-kpi-val">${fmtInt(sumTGThuc)}</div>
          <div class="vtb-kpi-sub">${sumShop} siêu thị</div>
        </div>
        <div class="vtb-kpi-card vtb-kpi-thuc">
          <div class="vtb-kpi-lbl">${esc(lbl.dtThuc)}</div>
          <div class="vtb-kpi-val">${fmtInt(sumDTThuc)}</div>
          <div class="vtb-kpi-sub">${esc(vtbState.tinhDangChon)}</div>
        </div>
        <div class="vtb-kpi-card vtb-kpi-pct ${pctTone(dkThuc)}">
          <div class="vtb-kpi-lbl">${esc(lbl.dkHTThuc)}</div>
          <div class="vtb-kpi-val ${pctColorClass(dkThuc)}">${fmtPct1(dkThuc)}</div>
          ${renderProgressBar(dkThuc)}
        </div>
        ${
          data.coCotQD
            ? `
          <div class="vtb-kpi-card vtb-kpi-qd">
            <div class="vtb-kpi-lbl">${esc(lbl.targetQD)}</div>
            <div class="vtb-kpi-val">${fmtInt(sumTGQD)}</div>
            <div class="vtb-kpi-sub">Quy đổi</div>
          </div>
          <div class="vtb-kpi-card vtb-kpi-qd">
            <div class="vtb-kpi-lbl">${esc(lbl.dtQD)}</div>
            <div class="vtb-kpi-val">${fmtInt(sumDTQD)}</div>
            <div class="vtb-kpi-sub">${esc(vtbState.tinhDangChon)}</div>
          </div>
          <div class="vtb-kpi-card vtb-kpi-pct ${pctTone(dkQD)}">
            <div class="vtb-kpi-lbl">${esc(lbl.dkHTQD)}</div>
            <div class="vtb-kpi-val ${pctColorClass(dkQD)}">${fmtPct1(dkQD)}</div>
            ${renderProgressBar(dkQD)}
          </div>`
            : ''
        }
      </div>

      ${
        kenhRows.length
          ? `
        <div class="vtb-block">
          <div class="vtb-block-head">
            <div class="vtb-block-title">🏪 Chi tiết VTB theo Kênh (${esc(vtbState.tinhDangChon)})</div>
          </div>
          <div class="table-wrap">
            <table class="data-table">
              <thead>
                <tr>
                  ${vtbState.tinhDangChon === ALL_PROVINCES ? '<th>Tỉnh</th>' : ''}
                  <th>Kênh</th>
                  <th class="num">${esc(lbl.targetThuc)}</th>
                  <th class="num">${esc(lbl.dtThuc)}</th>
                  <th class="num">${esc(lbl.dkHTThuc)}</th>
                  ${
                    data.coCotQD
                      ? `<th class="num">${esc(lbl.targetQD)}</th><th class="num">${esc(lbl.dtQD)}</th><th class="num">${esc(lbl.dkHTQD)}</th>`
                      : ''
                  }
                </tr>
              </thead>
              <tbody>
                ${kenhRows
                  .map(
                    (k) => `
                  <tr>
                    ${vtbState.tinhDangChon === ALL_PROVINCES ? `<td>${esc(k.tinh)}</td>` : ''}
                    <td><strong>${esc(k.kenh)}</strong></td>
                    <td class="num">${fmtInt(k.targetThuc)}</td>
                    <td class="num">${fmtInt(k.dtThuc)}</td>
                    <td class="num"><span class="vtb-pill ${pctColorClass(k.dkHTThuc)}">${fmtPct1(k.dkHTThuc)}</span></td>
                    ${
                      data.coCotQD
                        ? `<td class="num">${fmtInt(k.targetQD)}</td><td class="num">${fmtInt(k.dtQD)}</td><td class="num"><span class="vtb-pill ${pctColorClass(k.dkHTQD)}">${fmtPct1(k.dkHTQD)}</span></td>`
                        : ''
                    }
                  </tr>`
                  )
                  .join('')}
              </tbody>
            </table>
          </div>
        </div>`
          : ''
      }

      <div class="vtb-block">
        <div class="vtb-block-head">
          <div class="vtb-block-title">🏬 Danh sách Siêu thị (${filteredStores.length})</div>
          <div class="vtb-filters">
            <div class="vtb-seg">
              <button type="button" class="vtb-seg-btn${vtbState.boLocST === 'all' ? ' active' : ''}" data-vtb-loc-st="all">Tất cả</button>
              <button type="button" class="vtb-seg-btn${vtbState.boLocST === 'top35' ? ' active' : ''}" data-vtb-loc-st="top35">Top 35%</button>
              <button type="button" class="vtb-seg-btn${vtbState.boLocST === 'bot35' ? ' active' : ''}" data-vtb-loc-st="bot35">Bot 35%</button>
            </div>
            <select class="vtb-select" id="vtb-kenh-st">
              <option value="ALL"${vtbState.kenhST === 'ALL' ? ' selected' : ''}>Tất cả kênh</option>
              <option value="DIEN_MAY"${vtbState.kenhST === 'DIEN_MAY' ? ' selected' : ''}>Khối Điện Máy (ĐMX/ĐMS)</option>
              ${kenhOptions.map((k) => `<option value="${esc(k)}"${vtbState.kenhST === k ? ' selected' : ''}>${esc(k)}</option>`).join('')}
            </select>
          </div>
        </div>

        ${
          filteredStores.length
            ? Array.from(byKenh.entries())
                .map(([kenhName, list]) => {
                  const sorted = [...list].sort((a, b) => b.dkHTChinh - a.dkHTChinh);
                  return `
                    <div class="vtb-kenh-group">
                      <div class="vtb-kenh-hdr">${esc(kenhName)} <span>(${sorted.length} ST)</span></div>
                      <div class="table-wrap">
                        <table class="data-table">
                          <thead>
                            <tr>
                              <th style="width:52px">XH</th>
                              <th>Tên Siêu thị</th>
                              <th>Boss</th>
                              <th class="num">${data.coCotDK111 ? 'DK T12' : 'DK % HT'}</th>
                              ${data.coCotDK111 ? '<th class="num">DK 111%</th>' : ''}
                              <th>Xếp hạng</th>
                            </tr>
                          </thead>
                          <tbody>
                            ${sorted
                              .map((st, idx) => {
                                const badgeCls =
                                  st.loaiXepHang === 'top' ? 'vtb-ok' : st.loaiXepHang === 'bottom' ? 'vtb-bad' : 'vtb-mid';
                                const badgeTxt =
                                  st.xepHangText ||
                                  (st.loaiXepHang === 'top' ? 'Top 35%' : st.loaiXepHang === 'bottom' ? 'Bot 35%' : 'Trung bình');
                                return `
                                  <tr class="${st.loaiXepHang === 'top' ? 'vtb-row-top' : st.loaiXepHang === 'bottom' ? 'vtb-row-bot' : ''}">
                                    <td><strong>#${st.xepHangSo || idx + 1}</strong></td>
                                    <td><strong>${esc(st.tenST)}</strong>${st.maChiNhanh ? ` <span class="muted">(${esc(st.maChiNhanh)})</span>` : ''}</td>
                                    <td>${esc(st.boss || '—')}</td>
                                    <td class="num"><strong class="${pctColorClass(st.dkHTChinh)}">${fmtPct1(st.dkHTChinh)}</strong></td>
                                    ${data.coCotDK111 ? `<td class="num">${st.dkHTPhu !== null ? fmtPct1(st.dkHTPhu) : '—'}</td>` : ''}
                                    <td><span class="vtb-pill ${badgeCls}">${esc(badgeTxt)}</span></td>
                                  </tr>`;
                              })
                              .join('')}
                          </tbody>
                        </table>
                      </div>
                    </div>`;
                })
                .join('')
            : '<div class="empty-state">Không có siêu thị phù hợp bộ lọc hiện tại.</div>'
        }
      </div>
    `;
  }

  // ==================== TAB 2: XH 7 TỈNH ====================
  function renderTabXH7Tinh(data) {
    const useQD = data.coCotQD && vtbState.xh7TinhTheoQD;
    const rows = [...(data.vtbTinh || [])].sort((a, b) => (useQD ? b.dkHTQD - a.dkHTQD : b.dkHTThuc - a.dkHTThuc));
    const lbl = data.nhanCotVTB || DEFAULT_LABELS_LK;

    return `
      <div class="vtb-block">
        <div class="vtb-block-head">
          <div class="vtb-block-title">🏆 Bảng Xếp Hạng 7 Tỉnh (${useQD ? 'Doanh thu Quy đổi' : 'Doanh thu Thực'})</div>
          ${
            data.coCotQD
              ? `
            <div class="vtb-seg">
              <button type="button" class="vtb-seg-btn${!useQD ? ' active' : ''}" data-vtb-xh7="thuc">DT Thực</button>
              <button type="button" class="vtb-seg-btn${useQD ? ' active' : ''}" data-vtb-xh7="qd">DT Quy đổi</button>
            </div>`
              : ''
          }
        </div>
        ${
          rows.length
            ? `
          <div class="table-wrap">
            <table class="data-table">
              <thead>
                <tr>
                  <th style="width:54px">Hạng</th>
                  <th>Tỉnh / TP</th>
                  <th class="num">SL Shop</th>
                  <th class="num">${esc(useQD ? lbl.targetQD : lbl.targetThuc)}</th>
                  <th class="num">${esc(useQD ? lbl.dtQD : lbl.dtThuc)}</th>
                  <th class="num" style="min-width:140px">${esc(useQD ? lbl.dkHTQD : lbl.dkHTThuc)}</th>
                </tr>
              </thead>
              <tbody>
                ${rows
                  .map((r, idx) => {
                    const pct = useQD ? r.dkHTQD : r.dkHTThuc;
                    const isSelected = vtbState.tinhDangChon !== ALL_PROVINCES && khopTinh(r.tinh, vtbState.tinhDangChon);
                    const medal = idx === 0 ? '🥇' : idx === 1 ? '🥈' : idx === 2 ? '🥉' : `#${idx + 1}`;
                    return `
                      <tr class="${isSelected ? 'vtb-row-selected' : ''}">
                        <td><strong>${medal}</strong></td>
                        <td><strong>${esc(r.tinh)}</strong>${isSelected ? ' <span class="vtb-pill vtb-ok">Đang chọn</span>' : ''}</td>
                        <td class="num">${r.slShop}</td>
                        <td class="num">${fmtInt(useQD ? r.targetQD : r.targetThuc)}</td>
                        <td class="num">${fmtInt(useQD ? r.dtQD : r.dtThuc)}</td>
                        <td class="num">
                          <div class="vtb-pct-cell">
                            <span class="vtb-pill ${pctColorClass(pct)}">${fmtPct1(pct)}</span>
                            ${renderProgressBar(pct)}
                          </div>
                        </td>
                      </tr>`;
                  })
                  .join('')}
              </tbody>
            </table>
          </div>`
            : '<div class="empty-state">File Excel không có sheet VTB bảng tỉnh.</div>'
        }
      </div>
    `;
  }

  // ==================== TAB 3: THI ĐUA (4 CHẾ ĐỘ) ====================
  function renderTabThiDua(data) {
    const mode = vtbState.cheDoThiDua;
    const subNav = `
      <div class="vtb-seg" style="margin-bottom:14px;flex-wrap:wrap">
        <button type="button" class="vtb-seg-btn${mode === 'tinh' ? ' active' : ''}" data-vtb-td-mode="tinh">🎯 Thi đua Tỉnh</button>
        <button type="button" class="vtb-seg-btn${mode === 'xhThiDua' ? ' active' : ''}" data-vtb-td-mode="xhThiDua">🏅 XH Thi đua</button>
        <button type="button" class="vtb-seg-btn${mode === 'xhDoanhThu' ? ' active' : ''}" data-vtb-td-mode="xhDoanhThu">💰 XH Doanh thu</button>
        <button type="button" class="vtb-seg-btn${mode === 'locMon' ? ' active' : ''}" data-vtb-td-mode="locMon">🔍 Lọc theo môn</button>
      </div>
    `;

    // 3.1 Thi đua Tỉnh
    if (mode === 'tinh') {
      const nhoms = data.nhomThiDua || [];
      let chosenTinh = null;
      let chosenGroup = null;
      for (const n of nhoms) {
        const found = n.cacTinh.find((t) => khopTinh(t.tinh, vtbState.tinhDangChon));
        if (found) {
          chosenTinh = found;
          chosenGroup = n;
          break;
        }
      }
      if (!chosenTinh && nhoms.length && nhoms[0].cacTinh.length) {
        chosenTinh = nhoms[0].cacTinh[0];
        chosenGroup = nhoms[0];
      }
      if (!chosenTinh) {
        return `${subNav}<div class="empty-state">File Excel chưa có sheet <strong>Thidua</strong>.</div>`;
      }

      const sortedMons = [...chosenTinh.cacMon].sort((a, b) => b.phanTram - a.phanTram);
      const monKeo = sortedMons.filter((m) => m.phanTram >= 0.8 && m.phanTram < 1.0);
      const monDuoi50 = sortedMons.filter((m) => m.phanTram < 0.5);
      const groupRanked = [...(chosenGroup?.cacTinh || [])].sort(
        (a, b) => b.soMonDat - a.soMonDat || b.trungBinhPhanTram - a.trungBinhPhanTram
      );

      return `
        ${subNav}
        <div class="vtb-summary-banner">
          <div>
            <strong>${esc(chosenTinh.tinh)}</strong> — ${esc(chosenTinh.tenNhom)}
            <div class="muted">Đạt <strong>${esc(chosenTinh.nhDatText)}</strong> môn • Trung bình: <strong>${fmtPct1(chosenTinh.trungBinhPhanTram)}</strong></div>
          </div>
          <div class="vtb-group-chips">
            ${groupRanked
              .map(
                (t, i) =>
                  `<span class="vtb-pill ${khopTinh(t.tinh, chosenTinh.tinh) ? 'vtb-ok' : 'vtb-mid'}">#${i + 1} ${esc(t.tinh)} (${esc(t.nhDatText)})</span>`
              )
              .join('')}
          </div>
        </div>

        ${
          monKeo.length || monDuoi50.length
            ? `
          <div class="vtb-alerts">
            ${
              monKeo.length
                ? `<div class="vtb-alert vtb-alert-warn">⚡ <strong>Cận đạt 80–99% (${monKeo.length} môn):</strong> ${monKeo.map((m) => `${esc(m.tenMon)} (${fmtPct1(m.phanTram)})`).join(' • ')}</div>`
                : ''
            }
            ${
              monDuoi50.length
                ? `<div class="vtb-alert vtb-alert-bad">🚨 <strong>Dưới 50% (${monDuoi50.length} môn):</strong> ${monDuoi50.map((m) => `${esc(m.tenMon)} (${fmtPct1(m.phanTram)})`).join(' • ')}</div>`
                : ''
            }
          </div>`
            : ''
        }

        <div class="table-wrap">
          <table class="data-table">
            <thead>
              <tr>
                <th style="width:52px">#</th>
                <th>Môn Thi đua</th>
                <th class="num" style="min-width:170px">% Hoàn thành</th>
                <th>Trạng thái</th>
              </tr>
            </thead>
            <tbody>
              ${sortedMons
                .map((m, idx) => {
                  const cls = pctColorClass(m.phanTram);
                  const stTxt = m.phanTram >= 1 ? 'Đạt' : m.phanTram >= 0.8 ? 'Cận đạt' : 'Cần đẩy';
                  return `
                    <tr>
                      <td>${idx + 1}</td>
                      <td><strong>${esc(m.tenMon)}</strong></td>
                      <td class="num">
                        <div class="vtb-pct-cell">
                          <strong class="${cls}">${fmtPct1(m.phanTram)}</strong>
                          ${renderProgressBar(m.phanTram)}
                        </div>
                      </td>
                      <td><span class="vtb-pill ${cls}">${stTxt}</span></td>
                    </tr>`;
                })
                .join('')}
            </tbody>
          </table>
        </div>
      `;
    }

    // 3.2 XH Thi đua (Lũy kế dùng thiDuaSieuThi, Realtime dùng xhSieuThiRT)
    if (mode === 'xhThiDua') {
      const q = normSearch(vtbState.searchQuery);
      if (data.cheDo === 'realtime' && data.xhSieuThiRT.length) {
        const rows = data.xhSieuThiRT
          .filter((r) => khopTinh(r.tinh, vtbState.tinhDangChon))
          .filter((r) => matchKenhFilter(r.kenh, vtbState.kenhST))
          .filter((r) => !q || normSearch(`${r.tenST} ${r.maKho} ${r.kenh}`).includes(q))
          .sort((a, b) => b.soMonDK - a.soMonDK || b.soMonRT - a.soMonRT);

        return `
          ${subNav}
          <div class="vtb-block-title" style="margin-bottom:10px">🏅 Xếp hạng Thi đua Siêu thị Realtime (${rows.length} ST)</div>
          <div class="table-wrap">
            <table class="data-table">
              <thead>
                <tr>
                  <th style="width:52px">XH</th>
                  <th>Siêu thị</th>
                  <th>Kênh</th>
                  <th class="num">Môn đạt RT</th>
                  <th class="num">Môn DK cuối ngày</th>
                </tr>
              </thead>
              <tbody>
                ${rows
                  .map(
                    (r, i) => `
                  <tr>
                    <td><strong>#${i + 1}</strong></td>
                    <td><strong>${esc(r.tenST)}</strong>${r.maKho ? ` <span class="muted">(${esc(r.maKho)})</span>` : ''}</td>
                    <td>${esc(r.kenh || '—')}</td>
                    <td class="num"><strong>${r.soMonRT}</strong></td>
                    <td class="num"><span class="vtb-pill vtb-ok">${r.soMonDK}</span></td>
                  </tr>`
                  )
                  .join('')}
              </tbody>
            </table>
          </div>
        `;
      }

      const rows = (data.thiDuaSieuThi || [])
        .filter((r) => khopTinh(r.tinh, vtbState.tinhDangChon))
        .filter((r) => matchKenhFilter(r.kenh, vtbState.kenhST))
        .filter((r) => !q || normSearch(`${r.tenST} ${r.boss} ${r.maST} ${r.kenh}`).includes(q))
        .sort((a, b) => b.tyLeDat - a.tyLeDat || b.soNHDat - a.soNHDat);

      return `
        ${subNav}
        <div class="vtb-block-title" style="margin-bottom:10px">🏅 Xếp hạng Thi đua Siêu thị (${rows.length} ST)</div>
        ${
          rows.length
            ? `
          <div class="table-wrap">
            <table class="data-table">
              <thead>
                <tr>
                  <th style="width:52px">XH</th>
                  <th>Siêu thị</th>
                  <th>Boss</th>
                  <th>Kênh</th>
                  <th class="num">Số NH đạt</th>
                  <th class="num">Tỷ lệ đạt</th>
                  <th>Xếp hạng</th>
                </tr>
              </thead>
              <tbody>
                ${rows
                  .map((r, i) => {
                    const nXH = normSearch(r.xepHangThiDua);
                    const cls = nXH.includes('top') ? 'vtb-ok' : nXH.includes('bot') ? 'vtb-bad' : 'vtb-mid';
                    return `
                      <tr>
                        <td><strong>#${r.xhST || i + 1}</strong></td>
                        <td><strong>${esc(r.tenST)}</strong></td>
                        <td>${esc(r.boss || '—')}</td>
                        <td>${esc(r.kenh || '—')}</td>
                        <td class="num"><strong>${r.soNHDat}/${r.tongNH}</strong></td>
                        <td class="num"><span class="vtb-pill ${pctColorClass(r.tyLeDat)}">${fmtPct1(r.tyLeDat)}</span></td>
                        <td><span class="vtb-pill ${cls}">${esc(r.xepHangThiDua || '—')}</span></td>
                      </tr>`;
                  })
                  .join('')}
              </tbody>
            </table>
          </div>`
            : '<div class="empty-state">File chưa có sheet <strong>BOSS</strong> / <strong>RT_THIDUA</strong>.</div>'
        }
      `;
    }

    // 3.3 XH Doanh thu
    if (mode === 'xhDoanhThu') {
      const sorted = [...getFilteredStores(data)].sort((a, b) => b.dkHTChinh - a.dkHTChinh);
      return `
        ${subNav}
        <div class="vtb-block-title" style="margin-bottom:10px">💰 Xếp hạng Doanh thu Siêu thị (${sorted.length} ST)</div>
        ${
          sorted.length
            ? `
          <div class="table-wrap">
            <table class="data-table">
              <thead>
                <tr>
                  <th style="width:52px">XH</th>
                  <th>Siêu thị</th>
                  <th>Kênh</th>
                  <th>Boss</th>
                  <th class="num">${data.coCotDK111 ? 'DK T12' : 'DK % HT'}</th>
                  ${data.coCotDK111 ? '<th class="num">DK 111%</th>' : ''}
                  <th>Xếp hạng</th>
                </tr>
              </thead>
              <tbody>
                ${sorted
                  .map((st, i) => {
                    const cls = st.loaiXepHang === 'top' ? 'vtb-ok' : st.loaiXepHang === 'bottom' ? 'vtb-bad' : 'vtb-mid';
                    return `
                      <tr>
                        <td><strong>#${i + 1}</strong></td>
                        <td><strong>${esc(st.tenST)}</strong></td>
                        <td>${esc(st.kenhXepHang || st.kenh || '—')}</td>
                        <td>${esc(st.boss || '—')}</td>
                        <td class="num"><strong class="${pctColorClass(st.dkHTChinh)}">${fmtPct1(st.dkHTChinh)}</strong></td>
                        ${data.coCotDK111 ? `<td class="num">${st.dkHTPhu !== null ? fmtPct1(st.dkHTPhu) : '—'}</td>` : ''}
                        <td><span class="vtb-pill ${cls}">${esc(st.xepHangText || st.loaiXepHang)}</span></td>
                      </tr>`;
                  })
                  .join('')}
              </tbody>
            </table>
          </div>`
            : '<div class="empty-state">Không có dữ liệu siêu thị.</div>'
        }
      `;
    }

    // 3.4 Lọc theo môn
    const allMonData = (data.dataThiDuaMon || []).filter((r) => khopTinh(r.tinh, vtbState.tinhDangChon));
    const monNames = Array.from(new Set(allMonData.map((r) => r.tenMon))).sort((a, b) => a.localeCompare(b, 'vi'));
    if (!vtbState.monDangChon || !monNames.includes(vtbState.monDangChon)) {
      vtbState.monDangChon = monNames[0] || '';
    }
    const kenhSet = new Set(allMonData.map((r) => r.kenh).filter(Boolean));
    const kenhOptions = Array.from(kenhSet).sort();
    const q = normSearch(vtbState.searchQuery);

    let rows = allMonData
      .filter((r) => r.tenMon === vtbState.monDangChon)
      .filter((r) => matchKenhFilter(r.kenh, vtbState.kenhLocMon))
      .filter((r) => !q || normSearch(`${r.tenST} ${r.boss} ${r.maKho}`).includes(q))
      .sort((a, b) => b.phanTramHT - a.phanTramHT);

    if (vtbState.boLocTopBotMon === 'top') {
      const cut = Math.max(1, Math.ceil(rows.length * 0.35));
      rows = rows.slice(0, cut);
    } else if (vtbState.boLocTopBotMon === 'bot') {
      const cut = Math.max(1, Math.ceil(rows.length * 0.35));
      rows = rows.slice(-cut);
    }

    return `
      ${subNav}
      ${
        monNames.length
          ? `
        <div class="vtb-filters" style="margin-bottom:12px">
          <select class="vtb-select" id="vtb-mon-select" style="min-width:220px">
            ${monNames.map((m) => `<option value="${esc(m)}"${vtbState.monDangChon === m ? ' selected' : ''}>${esc(m)}</option>`).join('')}
          </select>
          <select class="vtb-select" id="vtb-mon-kenh">
            <option value="ALL"${vtbState.kenhLocMon === 'ALL' ? ' selected' : ''}>Tất cả kênh</option>
            <option value="DIEN_MAY"${vtbState.kenhLocMon === 'DIEN_MAY' ? ' selected' : ''}>Khối Điện Máy</option>
            ${kenhOptions.map((k) => `<option value="${esc(k)}"${vtbState.kenhLocMon === k ? ' selected' : ''}>${esc(k)}</option>`).join('')}
          </select>
          <div class="vtb-seg">
            <button type="button" class="vtb-seg-btn${vtbState.boLocTopBotMon === 'all' ? ' active' : ''}" data-vtb-mon-tb="all">Tất cả</button>
            <button type="button" class="vtb-seg-btn${vtbState.boLocTopBotMon === 'top' ? ' active' : ''}" data-vtb-mon-tb="top">Top 35%</button>
            <button type="button" class="vtb-seg-btn${vtbState.boLocTopBotMon === 'bot' ? ' active' : ''}" data-vtb-mon-tb="bot">Bot 35%</button>
          </div>
        </div>
        <div class="table-wrap">
          <table class="data-table">
            <thead>
              <tr>
                <th style="width:52px">XH</th>
                <th>Siêu thị</th>
                <th>Kênh</th>
                <th>Boss</th>
                <th class="num">Target</th>
                <th class="num">Thực hiện</th>
                <th class="num" style="min-width:150px">% HT / DK</th>
              </tr>
            </thead>
            <tbody>
              ${rows
                .map(
                  (r, i) => `
                <tr>
                  <td><strong>#${i + 1}</strong></td>
                  <td><strong>${esc(r.tenST)}</strong></td>
                  <td>${esc(r.kenh || '—')}</td>
                  <td>${esc(r.boss || '—')}</td>
                  <td class="num">${r.target !== null ? fmtNum(r.target, 1) : '—'}</td>
                  <td class="num">${r.thucHien !== null ? fmtNum(r.thucHien, 1) : '—'}</td>
                  <td class="num">
                    <div class="vtb-pct-cell">
                      <span class="vtb-pill ${pctColorClass(r.phanTramHT)}">${fmtPct1(r.phanTramHT)}</span>
                      ${renderProgressBar(r.phanTramHT)}
                    </div>
                  </td>
                </tr>`
                )
                .join('')}
            </tbody>
          </table>
        </div>`
          : '<div class="empty-state">File Excel chưa có sheet <strong>DATA_THIDUA</strong> / <strong>Data thidua RT</strong> để lọc theo môn.</div>'
      }
    `;
  }

  // ==================== PNG EXPORT ====================
  function exportCurrentVtbPng() {
    const data = getActiveData();
    if (!data) {
      window.DMX275Core?.showToast?.('Chưa có dữ liệu để xuất ảnh.');
      return;
    }

    const lines = [];
    let title = `THI ĐUA TỈNH (${data.cheDo === 'luyKe' ? 'LŨY KẾ' : 'REALTIME'}) — ${vtbState.tinhDangChon.toUpperCase()}`;
    const subtitle = `${data.thoiGianBaoCao ? `Ngày ${data.thoiGianBaoCao} • ` : ''}${data.tenFile}`;

    if (vtbState.tabCon === 'xh7tinh') {
      const useQD = data.coCotQD && vtbState.xh7TinhTheoQD;
      title = `XẾP HẠNG 7 TỈNH (${useQD ? 'DT QUY ĐỔI' : 'DT THỰC'}) — ${data.cheDo === 'luyKe' ? 'LŨY KẾ' : 'REALTIME'}`;
      const rows = [...(data.vtbTinh || [])].sort((a, b) => (useQD ? b.dkHTQD - a.dkHTQD : b.dkHTThuc - a.dkHTThuc));
      for (let i = 0; i < rows.length; i++) {
        const r = rows[i];
        const pct = useQD ? r.dkHTQD : r.dkHTThuc;
        lines.push({
          left: `#${i + 1}  ${r.tinh} (${r.slShop} ST)`,
          mid: `${fmtInt(useQD ? r.dtQD : r.dtThuc)} / ${fmtInt(useQD ? r.targetQD : r.targetThuc)}`,
          right: fmtPct1(pct),
          pct,
          highlight: khopTinh(r.tinh, vtbState.tinhDangChon) && vtbState.tinhDangChon !== ALL_PROVINCES,
        });
      }
    } else if (vtbState.tabCon === 'thidua' && vtbState.cheDoThiDua === 'tinh') {
      let chosen = null;
      for (const n of data.nhomThiDua || []) {
        const f = n.cacTinh.find((t) => khopTinh(t.tinh, vtbState.tinhDangChon));
        if (f) {
          chosen = f;
          break;
        }
      }
      if (chosen) {
        title = `THI ĐUA TỈNH ${chosen.tinh.toUpperCase()} — ĐẠT ${chosen.nhDatText} MÔN`;
        for (const [i, m] of [...chosen.cacMon].sort((a, b) => b.phanTram - a.phanTram).entries()) {
          lines.push({
            left: `${i + 1}. ${m.tenMon}`,
            mid: m.phanTram >= 1 ? 'ĐẠT' : m.phanTram >= 0.8 ? 'CẬN ĐẠT' : 'CẦN ĐẨY',
            right: fmtPct1(m.phanTram),
            pct: m.phanTram,
          });
        }
      }
    } else {
      const stores = [...getFilteredStores(data)].sort((a, b) => b.dkHTChinh - a.dkHTChinh);
      title = `VTB SIÊU THỊ — ${vtbState.tinhDangChon.toUpperCase()} (${stores.length} ST)`;
      for (let i = 0; i < stores.length; i++) {
        const st = stores[i];
        lines.push({
          left: `#${st.xepHangSo || i + 1}  ${st.tenST} (${st.kenhXepHang || st.kenh})`,
          mid: st.boss || '',
          right: `${fmtPct1(st.dkHTChinh)} ${st.loaiXepHang === 'top' ? 'TOP' : st.loaiXepHang === 'bottom' ? 'BOT' : ''}`,
          pct: st.dkHTChinh,
          highlight: st.loaiXepHang === 'top',
          warn: st.loaiXepHang === 'bottom',
        });
      }
    }

    if (!lines.length) {
      window.DMX275Core?.showToast?.('Không có dòng dữ liệu để xuất ảnh.');
      return;
    }

    const W = 980;
    const rowH = 42;
    const headerH = 104;
    const H = headerH + lines.length * rowH + 36;
    const canvas = document.createElement('canvas');
    canvas.width = W;
    canvas.height = H;
    const ctx = canvas.getContext('2d');

    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, W, H);

    // Header gradient
    const grad = ctx.createLinearGradient(0, 0, W, 0);
    grad.addColorStop(0, '#0b5ed7');
    grad.addColorStop(1, '#1d4ed8');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, W, headerH);

    ctx.fillStyle = '#ffffff';
    ctx.font = 'bold 24px -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif';
    ctx.fillText(title, 28, 46);
    ctx.fillStyle = 'rgba(255,255,255,0.88)';
    ctx.font = '15px -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif';
    ctx.fillText(subtitle, 28, 76);

    lines.forEach((line, idx) => {
      const y = headerH + idx * rowH;
      if (line.highlight) ctx.fillStyle = '#ecfdf5';
      else if (line.warn) ctx.fillStyle = '#fef2f2';
      else ctx.fillStyle = idx % 2 === 0 ? '#ffffff' : '#f8fafc';
      ctx.fillRect(0, y, W, rowH);

      ctx.strokeStyle = '#e2e8f0';
      ctx.beginPath();
      ctx.moveTo(0, y + rowH);
      ctx.lineTo(W, y + rowH);
      ctx.stroke();

      ctx.fillStyle = '#0f172a';
      ctx.font = '600 15px -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif';
      ctx.fillText(line.left.slice(0, 56), 24, y + 26);

      ctx.fillStyle = '#475569';
      ctx.font = '14px -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif';
      ctx.fillText(line.mid.slice(0, 26), 570, y + 26);

      ctx.fillStyle = line.pct >= 1 ? '#15803d' : line.pct >= 0.8 ? '#b45309' : '#dc2626';
      ctx.font = 'bold 16px -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif';
      ctx.textAlign = 'right';
      ctx.fillText(line.right, W - 24, y + 26);
      ctx.textAlign = 'left';
    });

    canvas.toBlob((blob) => {
      if (!blob) return;
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `thi-dua-tinh-${vtbState.tabCon}-${Date.now()}.png`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(url), 4000);
      window.DMX275Core?.showToast?.('Đã xuất ảnh báo cáo Thi đua Tỉnh.');
    }, 'image/png');
  }

  // ==================== MAIN RENDER ====================
  function renderProvinceVtbSection() {
    const data = getActiveData();
    const allProvinces = Array.from(
      new Set([...(vtbState.duLieuLK?.danhSachTinh || []), ...(vtbState.duLieuRT?.danhSachTinh || [])])
    );
    if (allProvinces.length && vtbState.tinhDangChon !== ALL_PROVINCES && !allProvinces.some((p) => khopTinh(p, vtbState.tinhDangChon))) {
      vtbState.tinhDangChon = allProvinces[0];
    }

    const tabContent = !data
      ? vtbState.hydrating
        ? `<div class="empty-state">⏳ Đang tải lại file Excel Thi đua Tỉnh đã lưu trước đó...</div>`
        : `<div class="empty-state">
             <div style="margin-bottom:8px">Chưa nạp dữ liệu <strong>${vtbState.cheDo === 'luyKe' ? 'Lũy kế' : 'Realtime'}</strong>.</div>
             <button type="button" class="btn btn-primary btn-sm" id="btn-vtb-open-source-empty">📂 Mở Nguồn dữ liệu (Excel / Google Sheet)</button>
           </div>`
      : vtbState.tabCon === 'vtb'
      ? renderTabVTB(data)
      : vtbState.tabCon === 'xh7tinh'
      ? renderTabXH7Tinh(data)
      : renderTabThiDua(data);

    return `
      <div class="hub-card vtb-root">
        <div class="vtb-topbar">
          <div class="vtb-topbar-row vtb-topbar-row1">
            <select class="vtb-select vtb-select-province" id="vtb-province-select">
              <option value="${ALL_PROVINCES}"${vtbState.tinhDangChon === ALL_PROVINCES ? ' selected' : ''}>${ALL_PROVINCES}</option>
              ${allProvinces
                .map((p) => `<option value="${esc(p)}"${khopTinh(p, vtbState.tinhDangChon) && vtbState.tinhDangChon !== ALL_PROVINCES ? ' selected' : ''}>${esc(p)}</option>`)
                .join('')}
              ${!allProvinces.length ? `<option value="Quảng Ngãi" selected>Quảng Ngãi</option>` : ''}
            </select>
            <div class="vtb-topbar-actions">
              <button type="button" class="btn btn-ghost btn-sm hub-toggle-btn${vtbState.showSourcePanel ? ' is-active' : ''}" id="btn-vtb-toggle-source" aria-expanded="${vtbState.showSourcePanel ? 'true' : 'false'}">Nguồn dữ liệu ${vtbState.showSourcePanel ? '▴' : '▾'}</button>
              <button type="button" class="btn btn-ghost btn-sm" id="btn-vtb-export-png"${!data ? ' disabled' : ''}>Xuất ảnh</button>
            </div>
          </div>

          <div class="vtb-topbar-row vtb-topbar-row2">
            <div class="vtb-seg">
              <button type="button" class="vtb-seg-btn${vtbState.cheDo === 'luyKe' ? ' active' : ''}" data-vtb-chedo="luyKe">📊 Lũy kế${vtbState.duLieuLK ? ' ✓' : ''}</button>
              <button type="button" class="vtb-seg-btn${vtbState.cheDo === 'realtime' ? ' active' : ''}" data-vtb-chedo="realtime">⚡ Realtime${vtbState.duLieuRT ? ' ✓' : ''}</button>
            </div>
            <input type="search" id="vtb-search-input" class="vtb-search" placeholder="Tìm siêu thị / Boss / mã..." value="${esc(vtbState.searchQuery)}" />
          </div>
        </div>

        <div class="vtb-source-panel${vtbState.showSourcePanel ? '' : ' hidden'}" id="vtb-source-panel">
          <div class="vtb-source-grid">
            <div class="vtb-source-box">
              <div class="vtb-source-title">
                📊 Nguồn Lũy kế
                ${vtbState.duLieuLK ? `<span class="vtb-pill vtb-ok">${esc(vtbState.duLieuLK.tenFile)}</span>` : ''}
                ${vtbState.duLieuLK ? `<button type="button" class="btn btn-danger-outline btn-xs" id="btn-vtb-clear-lk" title="Xóa file Lũy kế đã lưu">Xóa</button>` : ''}
              </div>
              <div class="vtb-source-row">
                <input type="file" id="vtb-file-lk" accept=".xlsx,.xls" class="hidden" />
                <button type="button" class="btn btn-outline btn-sm" id="btn-vtb-pick-lk">📁 Chọn Excel Lũy kế</button>
              </div>
              <div class="vtb-source-row">
                <input type="url" id="vtb-gsheet-lk" class="vtb-input" placeholder="Dán link Google Sheet Lũy kế..." value="${esc(vtbState.gsheetLK)}" />
                <button type="button" class="btn btn-primary btn-sm" id="btn-vtb-load-gs-lk">Tải Sheet</button>
              </div>
            </div>

            <div class="vtb-source-box">
              <div class="vtb-source-title">
                ⚡ Nguồn Realtime
                ${vtbState.duLieuRT ? `<span class="vtb-pill vtb-ok">${esc(vtbState.duLieuRT.tenFile)}</span>` : ''}
                ${vtbState.duLieuRT ? `<button type="button" class="btn btn-danger-outline btn-xs" id="btn-vtb-clear-rt" title="Xóa file Realtime đã lưu">Xóa</button>` : ''}
              </div>
              <div class="vtb-source-row">
                <input type="file" id="vtb-file-rt" accept=".xlsx,.xls" class="hidden" />
                <button type="button" class="btn btn-outline btn-sm" id="btn-vtb-pick-rt">📁 Chọn Excel Realtime</button>
              </div>
              <div class="vtb-source-row">
                <input type="url" id="vtb-gsheet-rt" class="vtb-input" placeholder="Dán link Google Sheet Realtime..." value="${esc(vtbState.gsheetRT)}" />
                <button type="button" class="btn btn-primary btn-sm" id="btn-vtb-load-gs-rt">Tải Sheet</button>
              </div>
            </div>
          </div>
          ${vtbState.loadingMsg ? `<div class="vtb-loading-msg">⏳ ${esc(vtbState.loadingMsg)}</div>` : ''}
        </div>

        ${
          data
            ? `<div class="vtb-meta-bar">
                 <span class="vtb-meta-chip">📄 <strong>${esc(data.tenFile)}</strong></span>
                 ${data.thoiGianBaoCao ? `<span class="vtb-meta-chip">🕒 ${esc(data.thoiGianBaoCao)}</span>` : ''}
                 ${data.savedAt ? `<span class="vtb-meta-chip" title="Đã tự động lưu trên trình duyệt và đồng bộ máy chủ">💾 Đã lưu ${esc(fmtSavedTime(data.savedAt))}</span>` : ''}
                 <span class="vtb-meta-chip">🏛 ${data.vtbTinh.length} tỉnh • 🏬 ${data.sieuThi.length} siêu thị • 🎯 ${data.nhomThiDua.length} nhóm thi đua</span>
               </div>`
            : ''
        }

        <div class="vtb-main-tabs">
          <button type="button" class="vtb-main-tab${vtbState.tabCon === 'vtb' ? ' active' : ''}" data-vtb-tab="vtb">1. VTB</button>
          <button type="button" class="vtb-main-tab${vtbState.tabCon === 'xh7tinh' ? ' active' : ''}" data-vtb-tab="xh7tinh">2. XH 7 Tỉnh</button>
          <button type="button" class="vtb-main-tab${vtbState.tabCon === 'thidua' ? ' active' : ''}" data-vtb-tab="thidua">3. Thi đua</button>
        </div>

        <div class="vtb-body">${tabContent}</div>
      </div>
    `;
  }

  async function loadExcelArrayBuffer(buf, tenFile, cheDo, onRender) {
    const XLSX = window.XLSX;
    if (!XLSX) {
      window.DMX275Core?.showToast?.('Thiếu thư viện đọc Excel (XLSX).');
      return;
    }
    const wb = XLSX.read(new Uint8Array(buf), { type: 'array' });
    const parsed = parseWorkbookVTB(wb, tenFile, cheDo);
    parsed.savedAt = Date.now();
    if (cheDo === 'luyKe') vtbState.duLieuLK = parsed;
    else vtbState.duLieuRT = parsed;
    vtbState.cheDo = cheDo;
    vtbState.showSourcePanel = false;
    vtbState.loadingMsg = '';
    vtbState.hydratedScope = getVtbScopeKey();
    onRender?.();
    await persistVtbData(cheDo, parsed);
    window.DMX275Core?.showToast?.(
      `Đã nạp & tự động lưu ${cheDo === 'luyKe' ? 'Lũy kế' : 'Realtime'}: ${parsed.vtbTinh.length} tỉnh, ${parsed.sieuThi.length} siêu thị.`
    );
    onRender?.();
  }

  async function loadGoogleSheet(cheDo, url, onRender) {
    const clean = String(url || '').trim();
    if (!clean) {
      window.DMX275Core?.showToast?.('Vui lòng dán link Google Sheet trước.');
      return;
    }
    if (cheDo === 'luyKe') {
      vtbState.gsheetLK = clean;
      localStorage.setItem(LS_GSHEET_LK, clean);
    } else {
      vtbState.gsheetRT = clean;
      localStorage.setItem(LS_GSHEET_RT, clean);
    }
    vtbState.loadingMsg = `Đang tải Google Sheet (${cheDo === 'luyKe' ? 'Lũy kế' : 'Realtime'})...`;
    try {
      onRender?.();
      const resp = await fetch('/api/hub/gsheet', {
        method: 'POST',
        credentials: 'same-origin',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ url: clean }),
      });
      if (!resp.ok) {
        const j = await resp.json().catch(() => ({}));
        throw new Error(j.error || `Lỗi tải Google Sheet (HTTP ${resp.status})`);
      }
      const buf = await resp.arrayBuffer();
      await loadExcelArrayBuffer(buf, `Google Sheet (${cheDo === 'luyKe' ? 'Lũy kế' : 'Realtime'})`, cheDo, onRender);
    } catch (err) {
      vtbState.loadingMsg = '';
      (window.DMX275Core?.showToast || window.showToast)?.(err.message || 'Không tải được Google Sheet.');
      onRender?.();
    }
  }

  function bindProvinceVtbEvents(root, onRender) {
    if (!root) return;
    ensureHydratedVtb(onRender);

    root.querySelector('#vtb-province-select')?.addEventListener('change', (e) => {
      vtbState.tinhDangChon = e.target.value;
      localStorage.setItem(LS_PROVINCE, vtbState.tinhDangChon);
      onRender?.();
    });

    root.querySelectorAll('[data-vtb-chedo]').forEach((btn) =>
      btn.addEventListener('click', () => {
        vtbState.cheDo = btn.dataset.vtbChedo;
        onRender?.();
      })
    );

    root.querySelectorAll('[data-vtb-tab]').forEach((btn) =>
      btn.addEventListener('click', () => {
        vtbState.tabCon = btn.dataset.vtbTab;
        onRender?.();
      })
    );

    root.querySelectorAll('[data-vtb-loc-st]').forEach((btn) =>
      btn.addEventListener('click', () => {
        vtbState.boLocST = btn.dataset.vtbLocSt;
        onRender?.();
      })
    );

    root.querySelector('#vtb-kenh-st')?.addEventListener('change', (e) => {
      vtbState.kenhST = e.target.value;
      onRender?.();
    });

    root.querySelectorAll('[data-vtb-xh7]').forEach((btn) =>
      btn.addEventListener('click', () => {
        vtbState.xh7TinhTheoQD = btn.dataset.vtbXh7 === 'qd';
        onRender?.();
      })
    );

    root.querySelectorAll('[data-vtb-td-mode]').forEach((btn) =>
      btn.addEventListener('click', () => {
        vtbState.cheDoThiDua = btn.dataset.vtbTdMode;
        onRender?.();
      })
    );

    root.querySelector('#vtb-mon-select')?.addEventListener('change', (e) => {
      vtbState.monDangChon = e.target.value;
      onRender?.();
    });

    root.querySelector('#vtb-mon-kenh')?.addEventListener('change', (e) => {
      vtbState.kenhLocMon = e.target.value;
      onRender?.();
    });

    root.querySelectorAll('[data-vtb-mon-tb]').forEach((btn) =>
      btn.addEventListener('click', () => {
        vtbState.boLocTopBotMon = btn.dataset.vtbMonTb;
        onRender?.();
      })
    );

    const searchInput = root.querySelector('#vtb-search-input');
    if (searchInput) {
      let t = null;
      searchInput.addEventListener('input', (e) => {
        vtbState.searchQuery = e.target.value;
        clearTimeout(t);
        t = setTimeout(() => {
          onRender?.();
          const nextInput = document.getElementById('vtb-search-input');
          if (nextInput) {
            nextInput.focus();
            const len = nextInput.value.length;
            nextInput.setSelectionRange?.(len, len);
          }
        }, 180);
      });
    }

    root.querySelector('#btn-vtb-toggle-source')?.addEventListener('click', () => {
      vtbState.showSourcePanel = !vtbState.showSourcePanel;
      onRender?.();
    });

    root.querySelector('#btn-vtb-open-source-empty')?.addEventListener('click', () => {
      vtbState.showSourcePanel = true;
      onRender?.();
    });

    root.querySelector('#btn-vtb-export-png')?.addEventListener('click', exportCurrentVtbPng);

    root.querySelector('#btn-vtb-pick-lk')?.addEventListener('click', () => root.querySelector('#vtb-file-lk')?.click());
    root.querySelector('#btn-vtb-pick-rt')?.addEventListener('click', () => root.querySelector('#vtb-file-rt')?.click());

    root.querySelector('#vtb-file-lk')?.addEventListener('change', async (e) => {
      const f = e.target.files?.[0];
      if (!f) return;
      try {
        await loadExcelArrayBuffer(await f.arrayBuffer(), f.name, 'luyKe', onRender);
      } catch (err) {
        window.DMX275Core?.showToast?.(err.message || 'Lỗi đọc file Excel Lũy kế.');
      }
      e.target.value = '';
    });

    root.querySelector('#vtb-file-rt')?.addEventListener('change', async (e) => {
      const f = e.target.files?.[0];
      if (!f) return;
      try {
        await loadExcelArrayBuffer(await f.arrayBuffer(), f.name, 'realtime', onRender);
      } catch (err) {
        window.DMX275Core?.showToast?.(err.message || 'Lỗi đọc file Excel Realtime.');
      }
      e.target.value = '';
    });

    root.querySelector('#btn-vtb-load-gs-lk')?.addEventListener('click', () => {
      const val = root.querySelector('#vtb-gsheet-lk')?.value || '';
      loadGoogleSheet('luyKe', val, onRender);
    });

    root.querySelector('#btn-vtb-load-gs-rt')?.addEventListener('click', () => {
      const val = root.querySelector('#vtb-gsheet-rt')?.value || '';
      loadGoogleSheet('realtime', val, onRender);
    });

    root.querySelector('#btn-vtb-clear-lk')?.addEventListener('click', () => {
      if (confirm('Xóa file Excel Lũy kế đã lưu?')) clearSavedVtbData('luyKe', onRender);
    });

    root.querySelector('#btn-vtb-clear-rt')?.addEventListener('click', () => {
      if (confirm('Xóa file Excel Realtime đã lưu?')) clearSavedVtbData('realtime', onRender);
    });
  }

  function resetProvinceVtbState() {
    vtbState.duLieuLK = null;
    vtbState.duLieuRT = null;
    vtbState.hydratedScope = '';
    vtbState.hydrating = false;
    hydratePromise = null;
  }

  window.DMXProvinceVTB = {
    render: renderProvinceVtbSection,
    bindEvents: bindProvinceVtbEvents,
    parseWorkbookVTB,
    reset: resetProvinceVtbState,
  };
})();
