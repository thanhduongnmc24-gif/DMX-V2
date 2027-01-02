/* ============================================================================
 * DMX HUB UI & DUAL-SHELL CONTROLLER (PC Command Center vs Mobile PWA)
 * ============================================================================ */
(function () {
  'use strict';

  const SHELL_PREF_KEY = 'dmx275_shell_pref';
  const HUB_CACHE_PREFIX = 'dmx275_hub_cache_v1:';

  const hubState = {
    initialized: false,
    loading: false,
    shellPref: 'auto', // 'auto' | 'pc' | 'pwa'
    effectiveShell: 'pc', // 'pc' | 'pwa'
    activeTab: 'overview', // 'overview' | 'ocr' | 'competition' | 'staff' | 'my-card' | 'automation'
    staffSubTab: 'ranking', // 'ranking' | 'health' | 'event' | 'roster'
    rosterSearch: '',
    compSubTab: 'store', // 'store' | 'vtb' | 'inventory'
    compViewStyle: 'table', // 'table' | 'cards' | 'groups'
    compFilter: 'all', // 'all' | 'pass' | 'fail'
    compGroupEnabled: true,
    compOnlyTracked: true,
    selectedDotId: '',
    compShowProgress: (() => {
      try { return localStorage.getItem('dmx275_comp_progress') !== '0'; } catch { return true; }
    })(),
    compSort: 'pct_desc',
    staffSort: 'dt_desc',
    staffCompactMode: true,
    overviewDocTab: 'shift', // 'shift' | 'secretary' | 'morning'
    actionMenuOpen: false,
    lineBotPanelOpen: false,
    realtime: false,
    shiftReportType: 'dau_ca',
    mode: 'management_full', // 'management_full' | 'staff_personal'
    stores: [],
    activeStore: null,
    caiDat: {},
    policies: { allow_staff_board_view: false },
    canViewProvinceVtb: false,
    ngay: '',
    dataVersion: 0,
    duLieu: {},
    monthDays: {},
    availableDates: [],
    personalData: null,
    readonlyBoard: null,
    aiBriefingText: '',
    aiBriefingMeta: { source: '', updatedAt: '', fingerprint: '', loading: false },
    aiNewReportNotice: null,
    aiCardSubTab: 'secretary', // 'secretary' | 'morning'
    morningBriefing: null,
    morningBriefingIsToday: false,
    morningBriefingLoading: false,
    morningBriefingNotice: null,
    vtbResult: null,
    inventoryRows: [],
    inventoryQuery: '',
    lineConfig: { groups: [], schedules: [], cho_dung_bot: false },
    fbPages: [],
    ocrQueue: [],
    vpsScanJob: null,
    pendingOcrSections: null,
    offlineCached: false,
  };

  let vpsScanPollTimer = null;
  let vpsScanBusy = false;
  let aiSecretaryTimer = null;
  let aiSecretaryPollTimer = null;
  let morningPollTimer = null;
  const AI_SECRETARY_CACHE_PREFIX = 'dmx275_ai_secretary_v1:';
  const AI_SECRETARY_SEEN_PREFIX = 'dmx275_ai_secretary_seen_v1:';
  const MORNING_SEEN_KEY = 'dmx275_morning_briefing_seen_v1';

  const el = (id) => document.getElementById(id);

  function esc(s) {
    return String(s ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function toast(msg) {
    if (typeof window.showToast === 'function') {
      window.showToast(msg);
    }
  }

  const HUB_SVGS = {
    edit: '<path d="M12 20h9"/><path d="M16.5 3.5a2.12 2.12 0 0 1 3 3L7 19l-4 1 1-4Z"/>',
    plus: '<line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/>',
    refresh: '<path d="M3 12a9 9 0 0 1 15.5-6.3L21 8"/><path d="M21 3v5h-5"/><path d="M21 12a9 9 0 0 1-15.5 6.3L3 16"/><path d="M8 16H3v5"/>',
    image: '<rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5"/><path d="m21 15-5-5L5 21"/>',
    sheet: '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8Z"/><polyline points="14 2 14 8 20 8"/><line x1="8" y1="13" x2="16" y2="13"/><line x1="8" y1="17" x2="16" y2="17"/>',
    trash: '<polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>',
    chart: '<line x1="18" y1="20" x2="18" y2="10"/><line x1="12" y1="20" x2="12" y2="4"/><line x1="6" y1="20" x2="6" y2="14"/>',
    zap: '<polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/>',
    trophy: '<path d="M6 9H4.5a2.5 2.5 0 0 1 0-5H6"/><path d="M18 9h1.5a2.5 2.5 0 0 0 0-5H18"/><path d="M4 22h16"/><path d="M10 14.66V17c0 .55-.47.98-.97 1.21C7.85 18.75 7 20.24 7 22"/><path d="M14 14.66V17c0 .55.47.98.97 1.21C16.15 18.75 17 20.24 17 22"/><path d="M18 2H6v7a6 6 0 0 0 12 0V2Z"/>',
    target: '<circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="2"/>',
    trend: '<polyline points="22 7 13.5 15.5 8.5 10.5 2 17"/><polyline points="16 7 22 7 22 13"/>',
    medal: '<circle cx="12" cy="8" r="6"/><path d="M15.477 12.89 17 22l-5-3-5 3 1.523-9.11"/>',
    box: '<path d="M21 16V8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16z"/><polyline points="3.27 6.96 12 12.01 20.73 6.96"/><line x1="12" y1="22.08" x2="12" y2="12"/>',
    layers: '<polygon points="12 2 2 7 12 12 22 7 12 2"/><polyline points="2 17 12 22 22 17"/><polyline points="2 12 12 17 22 12"/>',
    sliders: '<line x1="4" y1="21" x2="4" y2="14"/><line x1="4" y1="10" x2="4" y2="3"/><line x1="12" y1="21" x2="12" y2="12"/><line x1="12" y1="8" x2="12" y2="3"/><line x1="20" y1="21" x2="20" y2="16"/><line x1="20" y1="12" x2="20" y2="3"/><line x1="1" y1="14" x2="7" y2="14"/><line x1="9" y1="8" x2="15" y2="8"/><line x1="17" y1="16" x2="23" y2="16"/>',
    users: '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
    heart: '<path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z"/>',
    download: '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/>',
    chevronDown: '<polyline points="6 9 12 15 18 9"/>',
    copy: '<rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/>',
    sparkles: '<path d="m12 3-1.9 5.8a2 2 0 0 1-1.3 1.3L3 12l5.8 1.9a2 2 0 0 1 1.3 1.3L12 21l1.9-5.8a2 2 0 0 1 1.3-1.3L21 12l-5.8-1.9a2 2 0 0 1-1.3-1.3Z"/>',
    sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2"/><path d="M12 20v2"/><path d="m4.93 4.93 1.41 1.41"/><path d="m17.66 17.66 1.41 1.41"/><path d="M2 12h2"/><path d="M20 12h2"/><path d="m6.34 17.66-1.41 1.41"/><path d="m19.07 4.93-1.41 1.41"/>',
    fileText: '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><line x1="16" y1="13" x2="8" y2="13"/><line x1="16" y1="17" x2="8" y2="17"/>',
    filter: '<polygon points="22 3 2 3 10 12.46 10 19 14 21 14 12.46 22 3"/>',
  };

  function ico(name) {
    const p = HUB_SVGS[name] || '';
    return p
      ? `<svg class="hub-ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${p}</svg>`
      : '';
  }

  /* ==================== 1. NHẬN DIỆN & CHUYỂN GIAO DIỆN KÉP PC vs PWA ==================== */

  function isStandalonePwa() {
    try {
      return (
        (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches) ||
        window.navigator.standalone === true
      );
    } catch {
      return false;
    }
  }

  function loadShellPref() {
    try {
      const v = localStorage.getItem(SHELL_PREF_KEY);
      if (v === 'pc' || v === 'pwa' || v === 'auto') return v;
    } catch {}
    return 'auto';
  }

  function computeEffectiveShell(pref) {
    if (window.innerWidth < 820) return 'pwa';
    if (pref === 'pc') return 'pc';
    if (pref === 'pwa') return 'pwa';
    if (isStandalonePwa()) return 'pwa';
    return window.innerWidth >= 1024 ? 'pc' : 'pwa';
  }

  function applyShellMode(nextPref) {
    if (nextPref) {
      hubState.shellPref = nextPref;
      try {
        localStorage.setItem(SHELL_PREF_KEY, nextPref);
      } catch {}
    } else {
      hubState.shellPref = loadShellPref();
    }
    const prevEffective = hubState.effectiveShell;
    hubState.effectiveShell = computeEffectiveShell(hubState.shellPref);

    document.documentElement.setAttribute('data-shell', hubState.effectiveShell);
    document.documentElement.setAttribute('data-shell-pref', hubState.shellPref);
    if (typeof window.syncDrawerAriaState === 'function') window.syncDrawerAriaState();

    const pill = el('topbar-shell-switch');
    if (pill) {
      const label =
        hubState.effectiveShell === 'pc'
          ? `💻 Bản PC${hubState.shellPref === 'auto' ? ' (Tự động)' : ''}`
          : `📱 Bản PWA${hubState.shellPref === 'auto' ? ' (Tự động)' : ''}`;
      pill.textContent = label;
      pill.title = 'Bấm để chuyển chế độ giao diện: Tự động / Bàn làm việc PC / Di động PWA';
    }

    document.querySelectorAll('[data-shell-choice]').forEach((btn) => {
      btn.classList.toggle('selected', btn.dataset.shellChoice === hubState.shellPref);
    });

    renderPwaBottomNav();
    if (prevEffective !== hubState.effectiveShell && !el('view-dmx-hub')?.classList.contains('hidden')) {
      renderHubWorkspace();
    }
  }

  function cycleShellPref() {
    const order = ['auto', 'pc', 'pwa'];
    const next = order[(order.indexOf(hubState.shellPref) + 1) % order.length];
    applyShellMode(next);
    const names = {
      auto: `Chế độ Tự động (đang hiển thị ${hubState.effectiveShell === 'pc' ? 'Bản PC màn hình lớn' : 'Bản PWA di động'})`,
      pc: 'Đã chuyển sang Giao diện Bàn làm việc PC màn hình lớn.',
      pwa: 'Đã chuyển sang Giao diện Di động PWA gọn nhẹ.',
    };
    toast(names[next]);
  }

  function renderPwaBottomNav() {
    const bar = el('pwa-bottom-nav');
    if (!bar) return;
    const user = window.state?.user;
    if (!user || hubState.effectiveShell !== 'pwa') {
      bar.classList.add('hidden');
      return;
    }

    const role = user.role;
    const isGuest = role === 'guest' || role === 'pg_manager';
    const isStaffOnly = role === 'user';
    const curHash = window.location.hash || (isGuest ? '#pg-schedule' : '#hub-competition');

    let items = [];
    if (isGuest) {
      items = [
        { key: '#pg-schedule', icon: '📅', label: 'Lịch PG' },
        { key: '#checkin', icon: '📍', label: 'Check-in GPS' },
        { key: '__settings__', icon: '🎨', label: 'Giao diện' },
      ];
    } else if (isStaffOnly) {
      items = [
        { key: '#hub-my-card', icon: '🏅', label: 'Cá nhân' },
        { key: '#coupons', icon: '🎟️', label: 'Coupon' },
        { key: '#orders', icon: '📦', label: 'Đơn xa' },
        { key: '#staff-schedule', icon: '📅', label: 'Lịch NV' },
        { key: '__drawer__', icon: '☰', label: 'Thêm' },
      ];
    } else {
      items = [
        { key: '#hub-overview', icon: '📊', label: 'Tổng quan' },
        { key: '#hub-competition', icon: '🏆', label: 'Thi đua' },
        { key: '#hub-staff', icon: '👥', label: 'Nhân viên' },
        { key: '#hub-ocr', icon: '📷', label: 'Quét số' },
        { key: '__drawer__', icon: '☰', label: 'Nghiệp vụ' },
      ];
    }

    bar.classList.remove('hidden');
    bar.innerHTML = items
      .map((it) => {
        const active = curHash === it.key || (it.key === '#hub-competition' && curHash === '#dmx-hub');
        return `
          <button type="button" class="pwa-tab-btn${active ? ' active' : ''}" data-pwa-nav="${esc(it.key)}">
            <span class="pwa-tab-icon">${it.icon}</span>
            <span class="pwa-tab-lbl">${esc(it.label)}</span>
          </button>
        `;
      })
      .join('');

    bar.querySelectorAll('[data-pwa-nav]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const target = btn.dataset.pwaNav;
        if (target === '__drawer__') {
          el('btn-open-drawer')?.click();
        } else if (target === '__settings__') {
          el('nav-settings')?.click();
        } else {
          window.location.hash = target;
        }
      });
    });
  }

  /* ==================== 2. TẢI & ĐỒNG BỘ DỮ LIỆU HUB ==================== */

  function saveOfflineSnapshot(key, payload) {
    try {
      localStorage.setItem(`${HUB_CACHE_PREFIX}${key}`, JSON.stringify({ ts: Date.now(), payload }));
    } catch {}
  }

  function readOfflineSnapshot(key) {
    try {
      const raw = localStorage.getItem(`${HUB_CACHE_PREFIX}${key}`);
      return raw ? JSON.parse(raw) : null;
    } catch {
      return null;
    }
  }

  function applyBootstrapPayload(data) {
    hubState.mode = data.mode;
    hubState.policies = data.policies || { allow_staff_board_view: false };
    hubState.canViewProvinceVtb = Boolean(data.can_view_province_vtb);
    if (!hubState.canViewProvinceVtb && hubState.compSubTab === 'vtb') {
      hubState.compSubTab = 'store';
    }

    if (data.mode === 'staff_personal') {
      hubState.personalData = data.personal;
      hubState.readonlyBoard = data.readonly_board || null;
      if (hubState.readonlyBoard) {
        hubState.activeStore = hubState.readonlyBoard.store;
        hubState.caiDat = hubState.readonlyBoard.cai_dat || {};
        hubState.ngay = hubState.readonlyBoard.ngay || '';
        hubState.duLieu = hubState.readonlyBoard.du_lieu || {};
        hubState.availableDates = hubState.readonlyBoard.available_dates || [];
      }
      if (hubState.activeTab !== 'my-card' && !(hubState.policies.allow_staff_board_view && (hubState.activeTab === 'competition' || hubState.activeTab === 'staff'))) {
        hubState.activeTab = 'my-card';
      }
    } else {
      hubState.stores = Array.isArray(data.stores) ? data.stores : [];
      hubState.activeStore = data.active_store || hubState.stores[0] || null;
      hubState.caiDat = data.cai_dat || {};
      if (typeof hubState.caiDat?.batHienThiTheoNhomThiDua === 'boolean') {
        hubState.compGroupEnabled = hubState.caiDat.batHienThiTheoNhomThiDua;
      }
      if (hubState.caiDat?.kieuBoCucXuatAnh === 'doc' || hubState.caiDat?.kieuBoCucXuatAnh === 'luoi_2x2') {
        try {
          localStorage.setItem('dmx275_export_layout', hubState.caiDat.kieuBoCucXuatAnh);
        } catch {}
      }
      window._dmxSyncExportLayoutBtns?.();
      const ds = data.dataset || {};
      hubState.ngay = ds.ngay || new Date().toISOString().slice(0, 10);
      hubState.dataVersion = Number(ds.data_version || 0);
      hubState.duLieu = ds.du_lieu || {};
      hubState.monthDays = ds.month_days || {};
      hubState.availableDates = ds.available_dates || [];
    }
  }

  function clearOfflineSnapshots() {
    try {
      const toDel = [];
      for (let i = 0; i < localStorage.length; i++) {
        const k = localStorage.key(i);
        if (k && k.startsWith(HUB_CACHE_PREFIX)) toDel.push(k);
      }
      toDel.forEach((k) => localStorage.removeItem(k));
    } catch {}
  }

  async function loadHubBootstrap({ storeId = '', ngay = '', silent = false, forceSync = false } = {}) {
    const user = window.state?.user;
    if (!user || user.role === 'guest' || user.role === 'pg_manager') return;

    const cacheKey = `${user.tenant_id || 'dung'}:${user.username}:${storeId || 'default'}`;
    // Stale-While-Revalidate: nếu có cache trên máy và không yêu cầu ép đồng bộ mới, vẽ NGAY 0ms rồi đồng bộ ngầm!
    const snapBefore = !ngay && !forceSync ? readOfflineSnapshot(cacheKey) : null;
    if (snapBefore?.payload && !hubState.activeStore && !hubState.personalData) {
      applyBootstrapPayload(snapBefore.payload);
      hubState.offlineCached = false;
      hubState.loading = false;
      renderHubWorkspace();
    } else if (!silent && !hubState.activeStore && !hubState.personalData) {
      hubState.loading = true;
      renderHubWorkspace();
    }

    try {
      const qs = new URLSearchParams();
      if (storeId) qs.set('store_id', storeId);
      if (ngay) qs.set('ngay', ngay);
      if (forceSync) qs.set('force_sync', '1');
      const url = `/api/hub/bootstrap${qs.toString() ? `?${qs.toString()}` : ''}`;
      const data = await window.apiFetch(url);

      hubState.offlineCached = false;
      applyBootstrapPayload(data);
      if (!ngay) saveOfflineSnapshot(cacheKey, data);
      if (forceSync) toast('🔄 Đã đồng bộ số liệu mới nhất từ hệ thống!');
    } catch (err) {
      const snap = readOfflineSnapshot(cacheKey);
      if (snap?.payload) {
        hubState.offlineCached = true;
        applyBootstrapPayload(snap.payload);
        toast('Đang hiển thị số liệu lưu đệm trên máy (tạm mất kết nối mạng).');
      } else {
        toast(err.message || 'Không thể tải dữ liệu ĐMX Hub.');
      }
    } finally {
      hubState.loading = false;
      renderHubWorkspace();
      if (hubState.mode === 'staff_personal' && hubState.personalData?.ai_pending) {
        fetchPersonalLiveAiCheer({ maNV: hubState.personalData.ma_nv || '', vibe: hubState.personalAiVibe || '' });
      }
      scheduleAutoSecretaryAiIfNeeded();
      loadMorningBriefing({ force: false, silent: true });
      if (hubState.activeTab === 'automation') loadAutomationConfigs();
    }
  }

  function getSecretaryAiCacheKey(storeId, ngay) {
    return `${AI_SECRETARY_CACHE_PREFIX}${storeId || 'default'}:${ngay || ''}`;
  }

  function readSecretaryAiCache(storeId, ngay) {
    try {
      const raw = localStorage.getItem(getSecretaryAiCacheKey(storeId, ngay));
      return raw ? JSON.parse(raw) : null;
    } catch {
      return null;
    }
  }

  function writeSecretaryAiCache(storeId, ngay, payload) {
    try {
      localStorage.setItem(getSecretaryAiCacheKey(storeId, ngay), JSON.stringify(payload));
    } catch {}
  }

  function computeStoreAiFingerprint() {
    const C = window.DMXHubCore;
    if (!hubState.activeStore || hubState.mode !== 'management_full') return '';
    const ovLK = C.computeRevenueOverview(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: false });
    const ovRT = C.computeRevenueOverview(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: true });
    const td = C.computeCompetitionBoard(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: false });
    const rk = C.computeEmployeeRanking(hubState.duLieu, hubState.caiDat, { realtime: false });
    const hasData = ovLK.dtQD > 0 || ovRT.dtQD > 0 || td.rows.length > 0 || rk.rows.length > 0;
    if (!hasData) return '';
    const sumTd = td.rows.reduce((s, r) => s + r.thucHien, 0);
    return [
      hubState.activeStore.id,
      hubState.ngay,
      ovLK.dtQD.toFixed(2),
      ovLK.targetQD.toFixed(2),
      ovRT.dtQD.toFixed(2),
      td.rows.length,
      sumTd.toFixed(2),
      rk.rows.length,
      rk.tongDTQD.toFixed(2),
      hubState.duLieu?.capNhatLuc || '',
    ].join('|');
  }

  function buildSecretarySummaryPayload() {
    const C = window.DMXHubCore;
    const ovLK = C.computeRevenueOverview(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: false });
    const ovRT = C.computeRevenueOverview(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: true });
    const td = C.computeCompetitionBoard(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: false });
    const rk = C.computeEmployeeRanking(hubState.duLieu, hubState.caiDat, { realtime: false });
    const hl = C.computeTeamHealthReport(hubState.monthDays, hubState.ngay, hubState.duLieu, hubState.caiDat);

    const [yStr, mStr, dStr] = String(hubState.ngay || '').split('-');
    const daysInMonth = yStr && mStr ? new Date(Number(yStr), Number(mStr), 0).getDate() : 30;
    const dayNum = Number(dStr) || 1;
    const soNgayConLai = Math.max(1, daysInMonth - dayNum + 1);

    const coTarget = td.rows.filter((x) => x.target > 0.0001);
    const monManh = coTarget
      .filter((x) => x.phanTramDuBao >= 100)
      .sort((a, b) => b.phanTramDuBao - a.phanTramDuBao)
      .slice(0, 6)
      .map((x) => `${x.tenNganhHang}: ${C.fmtNum(x.thucHien)}/${C.fmtNum(x.target)} (DK ${C.fmtPct(x.phanTramDuBao)})`);
    const monSatDich = coTarget
      .filter((x) => x.phanTramDuBao >= 85 && x.phanTramDuBao < 100)
      .sort((a, b) => b.phanTramDuBao - a.phanTramDuBao)
      .slice(0, 6)
      .map((x) => `${x.tenNganhHang}: ${C.fmtNum(x.thucHien)}/${C.fmtNum(x.target)} (DK ${C.fmtPct(x.phanTramDuBao)}, thiếu ${C.fmtNum(x.conThieu)})`);
    const monYeu = coTarget
      .filter((x) => x.phanTramDuBao < 85)
      .sort((a, b) => a.phanTramDuBao - b.phanTramDuBao)
      .slice(0, 8)
      .map((x) => `${x.tenNganhHang}: ${C.fmtNum(x.thucHien)}/${C.fmtNum(x.target)} (DK ${C.fmtPct(x.phanTramDuBao)}, thiếu ${C.fmtNum(x.conThieu)}, cần ${C.fmtNum(x.conThieu / soNgayConLai)}/ngày)`);
    const monSao = coTarget
      .filter((x) => x.isStarred)
      .slice(0, 8)
      .map((x) => `${x.tenNganhHang} (DK ${C.fmtPct(x.phanTramDuBao)})`);

    const topN = Math.max(1, rk.quota.topCount || 3);
    const botN = Math.max(1, rk.quota.bottomCount || 3);
    const nvTop = rk.rows.slice(0, topN).map((x) =>
      `#${x.hang} ${x.hoTen} (${x.maNV}): ${C.fmtNum(x.dtQD)} tr${x.phanTramHTDT !== null ? ` (${C.fmtPct(x.phanTramHTDT)})` : ''}, ${x.soMonDat}/${x.tongMonGiao} môn`
    );
    const nvBottom = rk.rows.length > topN
      ? rk.rows.slice(-Math.min(botN, rk.rows.length - topN)).map((x) =>
          `#${x.hang} ${x.hoTen} (${x.maNV}): ${C.fmtNum(x.dtQD)} tr${x.phanTramHTDT !== null ? ` (${C.fmtPct(x.phanTramHTDT)})` : ''}, ${x.soMonDat}/${x.tongMonGiao} môn`
        )
      : [];

    return {
      soNgayConLai,
      dtQD: ovLK.dtQD,
      targetQD: ovLK.targetQD,
      duKienQD: ovLK.duKienQD,
      ptDuKien: ovLK.ptDuKienQD,
      dtThuc: ovLK.dtThuc,
      phanTramQuyDoi: ovLK.phanTramQuyDoi,
      phanTramTraGop: ovLK.phanTramTraGop,
      soBill: ovLK.soBill,
      luotKhach: ovLK.luotKhach,
      phanTramPVTC: ovLK.phanTramPVTC,
      tangGiamCungKy: ovLK.tangGiamCungKy,
      tb3Thang: ovLK.tb3Thang,
      dtRT: ovRT.dtQD,
      targetRT: ovRT.targetQD,
      ptRT: ovRT.ptHTQD,
      soMonDat: td.soMonDat,
      tongMon: td.tongMonCoTarget,
      monSao,
      monManh,
      monSatDich,
      monYeu,
      tongNV: rk.totalStaff,
      targetMoiNV: rk.targetMoiNV,
      nvTop,
      nvBottom,
      diemSucKhoeTB: Number(hl.tbDiemDoiNgu.toFixed(1)),
      nvCanKem: hl.weakAlerts.map((x) => `${x.hoTen} (SK ${C.fmtPct(x.diemSucKhoe)}, yếu ${x.soNgayYeuLienTiep} ngày)`),
    };
  }

  function formatSecretaryReportHtml(rawText) {
    const clean = String(rawText || '').replace(/\*\*/g, '').trim();
    if (!clean) return '';
    return clean
      .split(/\r?\n/)
      .map((line) => {
        const t = line.trim();
        if (!t) return '<div style="height:6px"></div>';
        const isHead = /^(?:📊|🏆|👥|🎯|🚀|🤖|☀️|📱|🌍|🔥|💡|#)/.test(t);
        const text = t.replace(/^#+\s*/, '');
        if (isHead) return `<div class="hub-ai-sec-h">${esc(text)}</div>`;
        return `<div class="hub-ai-sec-p">${esc(text)}</div>`;
      })
      .join('');
  }

  function markMorningBriefingSeen(ngay) {
    if (!ngay) return;
    try {
      localStorage.setItem(MORNING_SEEN_KEY, String(ngay));
    } catch {}
  }

  function hasUnreadMorningBriefing() {
    const b = hubState.morningBriefing;
    if (!b?.ngay || !b?.noi_dung) return false;
    try {
      return localStorage.getItem(MORNING_SEEN_KEY) !== String(b.ngay);
    } catch {
      return false;
    }
  }

  function getSecretaryAiSeenKey(storeId, ngay) {
    return `${AI_SECRETARY_SEEN_PREFIX}${storeId || 'default'}:${ngay || ''}`;
  }

  function markSecretaryAiSeen(storeId, ngay, fp) {
    if (!ngay || !fp) return;
    try {
      localStorage.setItem(getSecretaryAiSeenKey(storeId, ngay), String(fp));
    } catch {}
  }

  function hasUnreadSecretaryAi(storeId, ngay, fp) {
    if (!ngay || !fp || !hubState.aiBriefingText) return false;
    try {
      return localStorage.getItem(getSecretaryAiSeenKey(storeId, ngay)) !== String(fp);
    } catch {
      return false;
    }
  }

  function isViewingOverviewDocTab(docTabName) {
    return hubState.activeTab === 'overview' && hubState.overviewDocTab === docTabName;
  }

  function syncSecretaryAiUnreadNotice(storeId, storeName, ngay, source, fp) {
    const token = String(fp || `${ngay}:ready`);
    if (isViewingOverviewDocTab('secretary')) {
      markSecretaryAiSeen(storeId, ngay, token);
      hubState.aiNewReportNotice = null;
      return;
    }
    if (hasUnreadSecretaryAi(storeId, ngay, token)) {
      hubState.aiNewReportNotice = {
        storeId: storeId || hubState.activeStore?.id || 'default',
        storeName: storeName || hubState.activeStore?.ten_sieu_thi || 'Siêu thị',
        ngay,
        source: source || 'VPS AI',
        fingerprint: token,
      };
    } else {
      hubState.aiNewReportNotice = null;
    }
  }

  function stopMorningPoll() {
    if (morningPollTimer) {
      clearTimeout(morningPollTimer);
      morningPollTimer = null;
    }
  }

  function startMorningPoll(jobId, { manual = false } = {}) {
    stopMorningPoll();
    if (!jobId) return;
    let attempts = 0;
    const maxAttempts = 35; // ~105 giây tối đa, không bao giờ quay mãi

    const pollOnce = async () => {
      attempts++;
      try {
        const res = await window.apiFetch(`/api/hub/morning-briefing?job_id=${encodeURIComponent(jobId)}`);
        const job = res?.job;
        if (job?.status === 'done' && job?.noi_dung) {
          stopMorningPoll();
          hubState.morningBriefingLoading = false;
          hubState.morningBriefing = {
            ngay: job.ngay,
            tieu_de: job.tieu_de,
            noi_dung: job.noi_dung,
            tom_tat: job.tom_tat,
            nguon: job.nguon,
            so_tin: job.so_tin,
            ngay_cap_nhat: job.ngay_cap_nhat,
          };
          hubState.morningBriefingIsToday = true;
          if (isViewingOverviewDocTab('morning') || manual) {
            markMorningBriefingSeen(job.ngay);
            hubState.morningBriefingNotice = null;
          } else {
            hubState.morningBriefingNotice = hubState.morningBriefing;
          }
          if (manual) toast('✅ Đã cập nhật Bản tin Sáng 07:30!');
          renderHubWorkspace();
          return;
        }
        if (job?.status === 'error') {
          stopMorningPoll();
          hubState.morningBriefingLoading = false;
          if (manual) toast(`❌ VPS tổng hợp Bản tin Sáng lỗi: ${job.loi || 'Vui lòng thử lại'}`);
          renderHubWorkspace();
          return;
        }
      } catch {}

      if (attempts < maxAttempts) {
        morningPollTimer = setTimeout(pollOnce, 3000);
      } else {
        stopMorningPoll();
        hubState.morningBriefingLoading = false;
        renderHubWorkspace();
      }
    };

    morningPollTimer = setTimeout(pollOnce, 2500);
  }

  async function loadMorningBriefing({ force = false, silent = true, auto = false } = {}) {
    const user = window.state?.user;
    if (!user || user.role === 'guest' || user.role === 'pg_manager') return;
    if (hubState.morningBriefingLoading && !force) return;

    hubState.morningBriefingLoading = true;
    if (!silent || isViewingOverviewDocTab('morning') || hubState.activeTab === 'my-card') {
      renderHubWorkspace();
    }

    try {
      let res;
      if (force) {
        res = await window.apiFetch('/api/hub/morning-briefing', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({}),
        });
        if (res?.queued && res?.job?.id) {
          startMorningPoll(res.job.id, { manual: true });
          renderHubWorkspace();
          return;
        }
      } else {
        res = await window.apiFetch(`/api/hub/morning-briefing${auto ? '?auto=1' : ''}`);
      }
      const b = res?.briefing || null;
      hubState.morningBriefing = b;
      hubState.morningBriefingIsToday = Boolean(res?.la_hom_nay);

      if (res?.active_job?.id && (res.active_job.status === 'pending' || res.active_job.status === 'processing')) {
        hubState.morningBriefingLoading = true;
        startMorningPoll(res.active_job.id, { manual: force });
      } else {
        hubState.morningBriefingLoading = false;
      }

      if (b?.ngay && b?.noi_dung) {
        if (force || isViewingOverviewDocTab('morning')) {
          markMorningBriefingSeen(b.ngay);
          hubState.morningBriefingNotice = null;
          if (force) toast('✅ Đã cập nhật Bản tin Sáng 07:30 mới nhất!');
        } else if (hasUnreadMorningBriefing()) {
          hubState.morningBriefingNotice = b;
        } else {
          hubState.morningBriefingNotice = null;
        }
      }
      renderHubWorkspace();
    } catch (err) {
      hubState.morningBriefingLoading = false;
      if (!silent) toast(err.message || 'Không tải được Bản tin Sáng 07:30.');
      renderHubWorkspace();
    }
  }

  function stopSecretaryAiPoll() {
    if (aiSecretaryPollTimer) {
      clearTimeout(aiSecretaryPollTimer);
      aiSecretaryPollTimer = null;
    }
  }

  function startSecretaryAiPoll(jobId, storeId, ngay, fp, storeName, { manual = false } = {}) {
    stopSecretaryAiPoll();
    if (!jobId) return;
    let attempts = 0;
    const maxAttempts = 35; // ~105s tối đa, không bao giờ quay mãi

    const pollOnce = async () => {
      attempts++;
      try {
        const res = await window.apiFetch(`/api/hub/ai-briefing?job_id=${encodeURIComponent(jobId)}`);
        const job = res?.job;
        if (job?.status === 'done' && job?.noi_dung) {
          stopSecretaryAiPoll();
          const nowLabel = new Date().toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' });
          const text = String(job.noi_dung).trim();
          const source = String(job.nguon || 'VPS AI');
          const resolvedFp = fp || job.fingerprint || `${ngay}:ready`;
          hubState.aiBriefingText = text;
          hubState.aiBriefingMeta = { source, updatedAt: nowLabel, fingerprint: resolvedFp, loading: false };
          writeSecretaryAiCache(storeId, ngay, { fingerprint: resolvedFp, analysis: text, source, updatedAt: nowLabel });
          if (manual || isViewingOverviewDocTab('secretary')) {
            markSecretaryAiSeen(storeId, ngay, resolvedFp);
            hubState.aiNewReportNotice = null;
            if (manual) toast('✅ Đã cập nhật Báo cáo Thư ký Điều hành!');
          } else {
            syncSecretaryAiUnreadNotice(storeId, storeName, ngay, source, resolvedFp);
          }
          renderHubWorkspace();
          return;
        }
        if (job?.status === 'error') {
          stopSecretaryAiPoll();
          hubState.aiBriefingMeta = { ...hubState.aiBriefingMeta, loading: false };
          if (manual) toast(`❌ VPS phân tích AI lỗi: ${job.loi || 'Vui lòng thử lại'}`);
          renderHubWorkspace();
          return;
        }
      } catch {}

      if (attempts < maxAttempts) {
        aiSecretaryPollTimer = setTimeout(pollOnce, 3000);
      } else {
        stopSecretaryAiPoll();
        hubState.aiBriefingMeta = { ...hubState.aiBriefingMeta, loading: false };
        renderHubWorkspace();
      }
    };

    aiSecretaryPollTimer = setTimeout(pollOnce, 2500);
  }

  async function runSecretaryAiBriefing({ force = false, silentAuto = false } = {}) {
    if (!hubState.activeStore || hubState.mode !== 'management_full') return;
    const storeId = hubState.activeStore.id;
    const storeName = hubState.activeStore.ten_sieu_thi || 'Siêu thị';
    const ngay = hubState.ngay;
    const fp = computeStoreAiFingerprint();
    if (!fp) {
      if (force) toast('Chưa có dữ liệu siêu thị ngày này để Trợ lý AI phân tích.');
      return;
    }

    const cached = readSecretaryAiCache(storeId, ngay);
    if (!force && cached?.analysis && cached.fingerprint === fp) {
      hubState.aiBriefingText = cached.analysis;
      hubState.aiBriefingMeta = {
        source: cached.source || 'VPS AI',
        updatedAt: cached.updatedAt || '',
        fingerprint: fp,
        loading: false,
      };
      syncSecretaryAiUnreadNotice(storeId, storeName, ngay, cached.source || 'VPS AI', fp);
      if (hubState.activeTab === 'overview') renderHubWorkspace();
      return;
    }

    if (hubState.aiBriefingMeta.loading && !force) return;
    stopSecretaryAiPoll();
    hubState.aiBriefingMeta = { ...hubState.aiBriefingMeta, loading: true, fingerprint: fp };
    if (hubState.activeTab === 'overview') renderHubWorkspace();

    try {
      const res = await window.apiFetch('/api/hub/ai-briefing', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          store_id: storeId,
          ngay,
          fingerprint: fp,
          force,
          summary: buildSecretarySummaryPayload(),
        }),
      });
      if (res?.queued && res?.job?.id) {
        startSecretaryAiPoll(res.job.id, storeId, ngay, fp, storeName, { manual: force && !silentAuto });
        if (hubState.activeTab === 'overview') renderHubWorkspace();
        return;
      }

      const nowLabel = new Date().toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' });
      const text = String(res?.analysis || res?.job?.noi_dung || '').trim();
      const source = String(res?.source || res?.job?.nguon || 'VPS AI');
      hubState.aiBriefingText = text;
      hubState.aiBriefingMeta = { source, updatedAt: nowLabel, fingerprint: fp, loading: false };
      if (text) {
        writeSecretaryAiCache(storeId, ngay, { fingerprint: fp, analysis: text, source, updatedAt: nowLabel });
        if (force && !silentAuto) {
          markSecretaryAiSeen(storeId, ngay, fp);
          hubState.aiNewReportNotice = null;
          toast('✅ Đã cập nhật Báo cáo Thư ký Điều hành!');
        } else {
          syncSecretaryAiUnreadNotice(storeId, storeName, ngay, source, fp);
        }
      }
      renderHubWorkspace();
    } catch (err) {
      hubState.aiBriefingMeta = { ...hubState.aiBriefingMeta, loading: false };
      if (!silentAuto) toast(err.message || 'Không gửi được yêu cầu báo cáo Trợ lý AI lên VPS.');
      if (hubState.activeTab === 'overview') renderHubWorkspace();
    }
  }

  async function scheduleAutoSecretaryAiIfNeeded() {
    if (hubState.mode !== 'management_full' || !hubState.activeStore) return;
    const storeId = hubState.activeStore.id;
    const storeName = hubState.activeStore.ten_sieu_thi || 'Siêu thị';
    const ngay = hubState.ngay;
    const fp = computeStoreAiFingerprint();

    // 1. Luôn kiểm tra nhanh xem VPS đã có bản báo cáo hoàn chỉnh sẵn trên D1 chưa (từ App iOS hoặc lần quét VPS trước)
    try {
      const latestRes = await window.apiFetch(
        `/api/hub/ai-briefing?store_id=${encodeURIComponent(storeId)}&ngay=${encodeURIComponent(ngay)}`
      );
      if (latestRes?.latest_done?.noi_dung) {
        const done = latestRes.latest_done;
        const tsLabel = done.ngay_cap_nhat
          ? new Date(done.ngay_cap_nhat).toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' })
          : '';
        const resolvedFp = done.fingerprint || fp || `${ngay}:ready`;
        hubState.aiBriefingText = done.noi_dung;
        hubState.aiBriefingMeta = {
          source: done.nguon || 'VPS AI',
          updatedAt: tsLabel,
          fingerprint: resolvedFp,
          loading: false,
        };
        writeSecretaryAiCache(storeId, ngay, {
          fingerprint: resolvedFp,
          analysis: done.noi_dung,
          source: done.nguon || 'VPS AI',
          updatedAt: tsLabel,
        });
        syncSecretaryAiUnreadNotice(storeId, storeName, ngay, done.nguon || 'VPS AI', resolvedFp);
        if (hubState.activeTab === 'overview') renderHubWorkspace();
        if (!latestRes?.active_job) {
          return;
        }
      }
      if (latestRes?.active_job?.id) {
        hubState.aiBriefingMeta = { ...hubState.aiBriefingMeta, loading: true };
        startSecretaryAiPoll(latestRes.active_job.id, storeId, ngay, fp, storeName, { manual: false });
        if (hubState.activeTab === 'overview') renderHubWorkspace();
        return;
      }
    } catch {}

    if (!fp) {
      hubState.aiNewReportNotice = null;
      return;
    }
    const cached = readSecretaryAiCache(storeId, ngay);
    if (cached?.analysis && cached.fingerprint === fp) {
      hubState.aiBriefingText = cached.analysis;
      hubState.aiBriefingMeta = {
        source: cached.source || 'VPS AI',
        updatedAt: cached.updatedAt || '',
        fingerprint: fp,
        loading: false,
      };
      syncSecretaryAiUnreadNotice(storeId, storeName, ngay, cached.source || 'VPS AI', fp);
      if (hubState.activeTab === 'overview') renderHubWorkspace();
      return;
    }
    if (aiSecretaryTimer) clearTimeout(aiSecretaryTimer);
    aiSecretaryTimer = setTimeout(() => {
      runSecretaryAiBriefing({ force: false, silentAuto: true });
    }, 1200);
  }

  async function saveDaySections(sections, { caiDatPatch = null, mergeNestedMaps = false, strictVersion = false, successMsg = 'Đã lưu đồng bộ lên D1!' } = {}) {
    if (!hubState.activeStore) return false;
    try {
      const body = {
        store_id: hubState.activeStore.id,
        ngay: hubState.ngay,
        expected_version: hubState.dataVersion || undefined,
        strict_version: strictVersion,
        merge_nested_maps: mergeNestedMaps,
      };
      if (sections) body.sections = sections;
      if (caiDatPatch) body.cai_dat_patch = caiDatPatch;

      const res = await fetch('/api/hub/day', {
        method: 'PATCH',
        credentials: 'same-origin',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      });
      const data = await res.json().catch(() => ({}));

      if (res.status === 409 && data.conflict) {
        const confirmForce = confirm(
          `${data.error}\n\nBấm OK để gộp/ghi nhận bản sửa hiện tại của bạn, hoặc Cancel để nạp lại dữ liệu mới nhất từ máy chủ.`
        );
        if (!confirmForce) {
          await loadHubBootstrap({ storeId: hubState.activeStore.id, ngay: hubState.ngay });
          return false;
        }
        const retry = await window.apiFetch('/api/hub/day', {
          method: 'PATCH',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ ...body, force: true }),
        });
        applySavedResponse(retry);
        toast(successMsg);
        return true;
      }

      if (!res.ok) {
        throw new Error(data.error || `Lỗi lưu dữ liệu (${res.status})`);
      }

      applySavedResponse(data);
      toast(successMsg);
      return true;
    } catch (err) {
      toast(err.message);
      return false;
    }
  }

  function applySavedResponse(data) {
    if (data.data_version) hubState.dataVersion = Number(data.data_version);
    if (data.du_lieu && typeof data.du_lieu === 'object') {
      hubState.duLieu = data.du_lieu;
      if (hubState.ngay) {
        hubState.monthDays = { ...hubState.monthDays, [hubState.ngay]: data.du_lieu };
      }
    }
    if (data.cai_dat && typeof data.cai_dat === 'object') {
      hubState.caiDat = data.cai_dat;
      if (hubState.activeStore && typeof hubState.activeStore === 'object') {
        hubState.activeStore.cai_dat = data.cai_dat;
      }
    }
    clearOfflineSnapshots();
    renderHubWorkspace();
  }

  /* ==================== 3. RENDER GIAO DIỆN TỔNG THỂ HUB ==================== */

  function openHubTab(tabKey) {
    const user = window.state?.user;
    if (!user || user.role === 'guest' || user.role === 'pg_manager') return;

    const wantsMorning = tabKey === 'morning';
    if (wantsMorning) {
      hubState.aiCardSubTab = 'morning';
      hubState.morningBriefingNotice = null;
      if (hubState.morningBriefing?.ngay) markMorningBriefingSeen(hubState.morningBriefing.ngay);
    }

    if (user.role === 'user') {
      if (tabKey === 'competition' || tabKey === 'staff') {
        hubState.activeTab = tabKey;
      } else {
        hubState.activeTab = 'my-card';
      }
    } else {
      if (tabKey === 'automation' && user.role !== 'admin' && !user.is_super_admin) {
        toast('Chỉ Chủ siêu thị (Admin) mới truy cập mục LINE Bot, Fanpage AI & Cấu hình gốc.');
        hubState.activeTab = 'overview';
      } else if (wantsMorning) {
        hubState.activeTab = 'overview';
      } else {
        hubState.activeTab = tabKey || 'overview';
      }
    }

    renderPwaBottomNav();
    if (!hubState.initialized || (!hubState.activeStore && !hubState.personalData)) {
      hubState.initialized = true;
      loadHubBootstrap();
    } else {
      renderHubWorkspace();
      if (wantsMorning) {
        if (!hubState.morningBriefing) loadMorningBriefing({ force: false, silent: false, auto: true });
        setTimeout(() => {
          const target = document.getElementById('hub-ai-secretary-card') || document.getElementById('hub-morning-staff-card');
          target?.scrollIntoView({ behavior: 'smooth', block: 'start' });
        }, 80);
      }
      if (hubState.activeTab === 'automation') {
        loadAutomationConfigs();
      }
      if (hubState.activeTab === 'my-card' && user.role !== 'user' && !hubState.personalData) {
        loadPersonalPreviewForManager();
      }
    }
  }

  let personalAiReqSeq = 0;

  function fetchPersonalLiveAiCheer({ maNV = '', vibe = '', isReroll = false } = {}) {
    if (!hubState.personalData || !Array.isArray(hubState.personalData.stores) || !hubState.personalData.stores.length) {
      return Promise.resolve();
    }
    const targetMa = maNV || hubState.personalData.ma_nv || hubState.personalData.stores[0]?.ma_nv || '';
    const chosenVibe = vibe || '';
    hubState.personalAiVibe = chosenVibe;
    const reqSeq = ++personalAiReqSeq;
    hubState.personalAiRerolling = true;

    const textEl = document.querySelector('#hub-personal-ai-cheer-text-0');
    const btnEl = document.querySelector('[data-reroll-personal-ai]');
    if (isReroll && textEl) {
      textEl.innerHTML = `${esc(hubState.personalData.stores[0].ai_cheer)} <span class="muted" style="font-size:0.82em">(⏳ đang pha trò câu mới...)</span>`;
    }
    if (btnEl) {
      btnEl.disabled = true;
      btnEl.textContent = '⏳ Đang tạo...';
    }

    const qs = new URLSearchParams();
    if (targetMa) qs.set('ma_nv', targetMa);
    if (hubState.ngay) qs.set('ngay', hubState.ngay);
    qs.set('only_ai', '1');
    if (chosenVibe) qs.set('vibe', chosenVibe);

    return window
      .apiFetch(`/api/hub/my-performance?${qs.toString()}`)
      .then((aiRes) => {
        if (reqSeq !== personalAiReqSeq) return;
        hubState.personalAiRerolling = false;
        if (hubState.personalData && Array.isArray(hubState.personalData.stores) && hubState.personalData.stores[0]) {
          if (aiRes?.ai_cheer) {
            hubState.personalData.stores[0].ai_cheer = aiRes.ai_cheer;
          }
          hubState.personalData.ai_pending = false;
          const tEl = document.querySelector('#hub-personal-ai-cheer-text-0');
          if (tEl) {
            tEl.textContent = hubState.personalData.stores[0].ai_cheer;
          }
        }
        const bEl = document.querySelector('[data-reroll-personal-ai]');
        if (bEl) {
          bEl.disabled = false;
          bEl.textContent = '🔄 Đổi câu khác';
        }
      })
      .catch(() => {
        if (reqSeq !== personalAiReqSeq) return;
        hubState.personalAiRerolling = false;
        if (hubState.personalData) hubState.personalData.ai_pending = false;
        const bEl = document.querySelector('[data-reroll-personal-ai]');
        if (bEl) {
          bEl.disabled = false;
          bEl.textContent = '🔄 Đổi câu khác';
        }
      });
  }

  async function loadPersonalPreviewForManager(maNVOverride = '') {
    try {
      const rk = window.DMXHubCore.computeEmployeeRanking(hubState.duLieu, hubState.caiDat, { realtime: false });
      const targetMa = maNVOverride || userMaOrFirst(rk.rows);
      if (!targetMa) return;
      const reqSeq = ++personalAiReqSeq;
      hubState.personalLoading = true;
      renderHubWorkspace();

      // Bước 1: Tải nhanh thông tin & số liệu cá nhân (<150ms, KHÔNG chờ Gemini)
      const data = await window.apiFetch(
        `/api/hub/my-performance?ma_nv=${encodeURIComponent(targetMa)}&ngay=${encodeURIComponent(hubState.ngay)}&include_ai=0`
      );
      if (reqSeq !== personalAiReqSeq) return;
      hubState.personalLoading = false;
      hubState.personalData = data;
      renderHubWorkspace();

      // Bước 2: Nếu có Gemini Key, tải lời nhắn AI ngầm và tự cập nhật khi có kết quả
      if (data?.ai_pending && Array.isArray(data.stores) && data.stores.length > 0) {
        fetchPersonalLiveAiCheer({ maNV: targetMa, vibe: hubState.personalAiVibe || '' });
      }
    } catch (err) {
      hubState.personalLoading = false;
      toast(err.message);
      renderHubWorkspace();
    }
  }

  function userMaOrFirst(rows) {
    if (window.state?.user?.ma_nv) return window.state.user.ma_nv;
    return rows?.[0]?.maNV || '';
  }

  function renderHubWorkspace() {
    const root = el('dmx-hub-root');
    if (!root) return;
    const user = window.state?.user;
    if (!user) return;

    if (hubState.loading && !hubState.activeStore && !hubState.personalData) {
      root.innerHTML = `<div class="hub-loading-card">⏳ Đang đồng bộ dữ liệu siêu thị từ Cloudflare D1...</div>`;
      return;
    }

    const isPC = hubState.effectiveShell === 'pc' && window.innerWidth >= 820;
    if (!isPC && document.documentElement.getAttribute('data-shell') !== 'pwa') {
      hubState.effectiveShell = 'pwa';
      document.documentElement.setAttribute('data-shell', 'pwa');
    }
    const isAdmin = user.role === 'admin' || user.is_super_admin === true;
    const isStaffOnly = user.role === 'user';

    // Thanh tab nội bộ của ĐMX Hub
    const tabs = isStaffOnly
      ? [
          { key: 'my-card', label: '🏅 Thẻ Thành Tích & AI Cá Nhân' },
          ...(hubState.policies?.allow_staff_board_view
            ? [
                { key: 'competition', label: '🏆 Thi Đua Siêu Thị (Chỉ xem)' },
                { key: 'staff', label: '👥 BXH Nhân Viên (Chỉ xem)' },
              ]
            : []),
        ]
      : [
          { key: 'overview', label: isPC ? '📊 Tổng quan & Báo cáo Ca' : '📊 Tổng quan' },
          { key: 'ocr', label: isPC ? '📷 Nhập số & Quét ảnh AI' : '📷 Quét số' },
          { key: 'competition', label: isPC ? '🏆 Thi đua & Thi đua Tỉnh' : '🏆 Thi đua' },
          { key: 'staff', label: isPC ? '👥 Nhân viên, Sức khỏe & Event' : '👥 Nhân viên' },
          { key: 'my-card', label: isPC ? '🏅 Xem thẻ Cá nhân NV' : '🏅 Thẻ NV' },
          ...(isAdmin ? [{ key: 'automation', label: isPC ? '🤖 LINE Bot, Fanpage AI & Cài đặt ST' : '🤖 Bot & ST' }] : []),
        ];

    const contextBarHtml = isStaffOnly && !hubState.policies?.allow_staff_board_view
      ? renderStaffPersonalBanner()
      : renderManagementContextBar(isPC, isAdmin, isStaffOnly);

    const tabsHtml = `
      <div class="hub-subnav">
        ${tabs
          .map(
            (t) =>
              `<button type="button" class="hub-subnav-btn${hubState.activeTab === t.key ? ' active' : ''}" data-hub-tab="${t.key}">${t.label}</button>`
          )
          .join('')}
      </div>
    `;

    let bodyHtml = '';
    if (hubState.activeTab === 'my-card') {
      bodyHtml = renderPersonalPerformanceTab(isPC, isStaffOnly);
    } else if (hubState.activeTab === 'ocr' && !isStaffOnly) {
      bodyHtml = renderOcrAndInputTab(isPC);
    } else if (hubState.activeTab === 'competition') {
      bodyHtml = renderCompetitionTab(isPC, isStaffOnly);
    } else if (hubState.activeTab === 'staff') {
      bodyHtml = renderStaffHealthEventTab(isPC, isStaffOnly);
    } else if (hubState.activeTab === 'automation' && isAdmin) {
      bodyHtml = renderAutomationAndStoreSettingsTab(isPC);
    } else {
      bodyHtml = renderOverviewTab(isPC);
    }

    const shellStripHtml = hubState.offlineCached
      ? `<div class="hub-shell-badge-strip"><span class="hub-offline-pill">⚡ Bản lưu đệm Offline</span></div>`
      : '';

    root.innerHTML = `
      ${shellStripHtml}
      ${contextBarHtml}
      <div class="hub-tab-panel">${bodyHtml}</div>
    `;

    bindHubEvents(root);
  }

  function renderStaffPersonalBanner() {
    const p = hubState.personalData;
    return `
      <div class="hub-context-bar hub-context-staff">
        <div>
          <strong>👤 Hồ sơ Nhân viên ĐMX: ${esc(window.state?.user?.display_name || window.state?.user?.username)}</strong>
          <span class="hub-ver-pill">${p?.ma_nv ? `MSNV: ${esc(p.ma_nv)}` : 'Chưa gắn MSNV'}</span>
        </div>
        <button type="button" class="btn btn-ghost btn-sm" id="btn-hub-refresh">🔄 Làm mới số liệu</button>
      </div>
    `;
  }

  function renderManagementContextBar(isPC, isAdmin, isReadonly) {
    const stores = hubState.stores || [];
    const curSid = hubState.activeStore?.id || '';
    const isSuperView =
      Boolean(window.state?.user?.is_super_admin) ||
      String(window.state?.user?.username || '').toLowerCase() === 'duongnt';
    const storeOptions = stores
      .map((s) => {
        const showOwner = s.owner_username && (isSuperView || !s.is_own_tenant);
        const ownerSuffix = showOwner ? ` [${s.owner_username}]` : '';
        return `<option value="${esc(s.id)}"${s.id === curSid ? ' selected' : ''}>🏢 ${esc(s.ten_sieu_thi)} (${esc(s.ma_sieu_thi)})${esc(ownerSuffix)}</option>`;
      })
      .join('');

    const isVtbView = hubState.activeTab === 'competition' && hubState.compSubTab === 'vtb';

    if (!isPC) {
      return `
        <div class="app-pwa-ctx">
          <div class="app-pwa-ctx-row1">
            ${
              !isReadonly
                ? `<select id="hub-store-select" class="app-pwa-select" aria-label="Chọn siêu thị">${storeOptions}</select>`
                : `<strong class="app-pwa-store-lbl">${esc(hubState.activeStore?.ten_sieu_thi || 'Siêu thị')}</strong>`
            }
            <input type="date" id="hub-date-input" class="app-pwa-date" value="${esc(hubState.ngay)}" aria-label="Chọn ngày" />
            <button type="button" class="app-pwa-icon-btn" id="btn-hub-refresh" title="Đồng bộ mới nhất">${ico('refresh')}</button>
            ${!isVtbView ? `<button type="button" class="app-pwa-icon-btn app-pwa-icon-export" id="btn-hub-export-png" title="Xuất ảnh báo cáo">${ico('image')}</button>` : ''}
            ${!isReadonly ? `<button type="button" class="app-pwa-icon-btn app-pwa-icon-danger" id="btn-hub-clear-data" title="Xóa dữ liệu">${ico('trash')}</button>` : ''}
          </div>
          ${
            hubState.activeTab === 'competition'
              ? `
            <div class="app-pwa-mode-bar is-comp-4tabs">
              <button type="button" class="app-pwa-mode-btn${hubState.compSubTab === 'store' && !hubState.realtime ? ' active' : ''}" data-hub-rt="0">${ico('chart')} Lũy kế</button>
              <button type="button" class="app-pwa-mode-btn${hubState.compSubTab === 'store' && hubState.realtime ? ' active' : ''}" data-hub-rt="1">${ico('zap')} Realtime</button>
              <button type="button" class="app-pwa-mode-btn${hubState.compSubTab === 'tracked' ? ' active' : ''}" data-comp-sub="tracked">${ico('target')} Theo dõi</button>
              <button type="button" class="app-pwa-mode-btn${hubState.compSubTab === 'chart' ? ' active' : ''}" data-comp-sub="chart">${ico('trend')} Biểu đồ</button>
            </div>
            ${
              !isReadonly
                ? `
              <div class="app-pwa-comp-extras">
                ${hubState.canViewProvinceVtb ? `<button type="button" class="app-pwa-extra-btn${hubState.compSubTab === 'vtb' ? ' active' : ''}" data-comp-sub="vtb">${ico('medal')} Thi đua Tỉnh</button>` : ''}
                <button type="button" class="app-pwa-extra-btn${hubState.compSubTab === 'inventory' ? ' active' : ''}" data-comp-sub="inventory">${ico('box')} Tồn kho</button>
                ${hubState.compSubTab === 'store' ? `<button type="button" class="app-pwa-extra-btn" id="btn-hub-add-subject">${ico('plus')} Thêm môn</button>` : ''}
                ${hubState.compSubTab === 'store' ? `<button type="button" class="app-pwa-extra-btn" id="btn-hub-filter-words">${ico('filter')} Lọc từ</button>` : ''}
              </div>
            `
                : ''
            }
          `
              : `
            <div class="app-pwa-mode-bar">
              <button type="button" class="app-pwa-mode-btn${!hubState.realtime ? ' active' : ''}" data-hub-rt="0">${ico('chart')} Lũy kế</button>
              <button type="button" class="app-pwa-mode-btn${hubState.realtime ? ' active' : ''}" data-hub-rt="1">${ico('zap')} Realtime</button>
              ${isAdmin && !isReadonly ? `<button type="button" class="app-pwa-mode-btn app-pwa-mode-add" id="btn-hub-rename-store" title="Đổi tên siêu thị">${ico('edit')}</button>` : ''}
              ${isAdmin && !isReadonly ? `<button type="button" class="app-pwa-mode-btn app-pwa-mode-add" id="btn-hub-add-store" title="Thêm siêu thị mới">+ ST</button>` : ''}
            </div>
          `
          }
        </div>
      `;
    }

    return `
      <div class="hub-context-bar">
        <div class="hub-ctx-left">
          ${
            !isReadonly
              ? `<select id="hub-store-select" class="hub-select" aria-label="Chọn siêu thị">${storeOptions}</select>`
              : `<strong>${esc(hubState.activeStore?.ten_sieu_thi || 'Siêu thị')}</strong>`
          }
          ${isAdmin && !isReadonly ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-rename-store" title="Đổi tên siêu thị đang chọn">${ico('edit')} Đổi tên</button>` : ''}
          ${isAdmin && !isReadonly ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-add-store" title="Thêm siêu thị mới">${ico('plus')} ST</button>` : ''}
          <div class="hub-date-group">
            <button type="button" class="btn btn-ghost btn-sm" id="btn-hub-prev-day" title="Ngày trước">◀</button>
            <input type="date" id="hub-date-input" class="hub-date-input" value="${esc(hubState.ngay)}" aria-label="Chọn ngày" />
            <button type="button" class="btn btn-ghost btn-sm" id="btn-hub-next-day" title="Ngày sau">▶</button>
          </div>
          ${
            !isVtbView
              ? `
            <div class="hub-mode-seg">
              <button type="button" class="hub-seg-btn${!hubState.realtime ? ' active' : ''}" data-hub-rt="0">${ico('chart')} Lũy kế</button>
              <button type="button" class="hub-seg-btn${hubState.realtime ? ' active' : ''}" data-hub-rt="1">${ico('zap')} Realtime</button>
            </div>
          `
              : ''
          }
        </div>
        <div class="hub-ctx-right">
          <div class="hub-action-menu" id="hub-action-menu">
            <button type="button" class="btn btn-ghost btn-sm" id="btn-hub-actions-toggle" aria-expanded="${hubState.actionMenuOpen ? 'true' : 'false'}">
              Thao tác ${ico('chevronDown')}
            </button>
            <div class="hub-action-dropdown${hubState.actionMenuOpen ? '' : ' hidden'}" id="hub-action-dropdown" role="menu">
              ${!isVtbView ? `<button type="button" class="hub-action-item" id="btn-hub-export-png" role="menuitem">${ico('image')} Xuất ảnh PNG</button>` : ''}
              ${!isReadonly ? `<button type="button" class="hub-action-item" id="btn-hub-export-xlsx" role="menuitem">${ico('sheet')} Xuất Excel (.xlsx)</button>` : ''}
              ${!isReadonly ? `<div class="hub-action-sep"></div><button type="button" class="hub-action-item is-danger" id="btn-hub-clear-data" role="menuitem" title="Xóa dữ liệu đã quét (đồng bộ 2 chiều với App)">${ico('trash')} Xóa dữ liệu...</button>` : ''}
            </div>
          </div>
          <button type="button" class="btn btn-ghost btn-sm" id="btn-hub-refresh" title="Đồng bộ số liệu mới nhất từ App & D1">${ico('refresh')} Làm mới</button>
        </div>
      </div>
    `;
  }

  /* ==================== 4. TAB TỔNG QUAN & BÁO CÁO CA ==================== */

  function renderAppStyleKpiGrid(ov, td) {
    const C = window.DMXHubCore;
    const pctMain = hubState.realtime ? ov.ptHTQD : ov.ptDuKienQD;
    const rows = Array.isArray(td.rows) ? td.rows : [];
    const tongMon = td.tongMonCoTarget || rows.length;
    const soDatThucTe = rows.filter((r) => r.phanTramHT >= 100).length;
    const soDatDuKien = rows.filter((r) => r.phanTramDuBao >= 100).length;
    const ptDatThucTe = tongMon > 0 ? Math.round((soDatThucTe / tongMon) * 100) : 0;
    const ptDatDuKien = tongMon > 0 ? Math.round((soDatDuKien / tongMon) * 100) : 0;
    const tyLeThiDua = tongMon > 0 ? Math.round((td.soMonDat / tongMon) * 100) : 0;

    const tgVal = ov.tangGiamCungKy || 0;
    const tgArrow = tgVal > 0 ? '↑ ' : tgVal < 0 ? '↓ ' : '';
    const tgStr = `${tgArrow}${tgVal > 0 ? '+' : ''}${C.fmtPct(tgVal)}`;
    const tgCls = tgVal > 0 ? 'is-up' : tgVal < 0 ? 'is-down' : 'is-flat';

    const pctDT = ov.targetQD > 0 ? Math.min(100, Math.max(0, (ov.dtQD / ov.targetQD) * 100)) : 0;
    const pctDK = Math.min(100, Math.max(0, pctMain || 0));
    const pctTD = Math.min(100, Math.max(0, hubState.realtime ? tyLeThiDua : ptDatThucTe));
    const tdCountText = hubState.realtime ? `${td.soMonDat}/${tongMon}` : `${soDatThucTe}/${tongMon}`;

    const ringRadius = 42;
    const ringCirc = 2 * Math.PI * ringRadius;
    const dashOffset = (pct) => (ringCirc * (1 - Math.min(100, Math.max(0, pct)) / 100)).toFixed(2);

    return `
      <div class="app-kpi-wrap app-kpi-v3">
        <div class="app-kpi-rings-card">
          <div class="app-kpi-rings-title">HIỆU SUẤT TỔNG HỢP &amp; THI ĐUA</div>
          <div class="app-kpi-rings-grid">
            <div class="app-kpi-ring-item">
              <div class="app-kpi-ring-wrap">
                <svg class="app-kpi-ring-svg" viewBox="0 0 100 100" aria-hidden="true">
                  <circle class="app-kpi-ring-track is-indigo" cx="50" cy="50" r="${ringRadius}" />
                  <circle class="app-kpi-ring-prog is-indigo" cx="50" cy="50" r="${ringRadius}" stroke-dasharray="${ringCirc.toFixed(2)}" stroke-dashoffset="${dashOffset(pctDT)}" />
                </svg>
                <div class="app-kpi-ring-center">
                  <span class="app-kpi-ring-lbl">DT Quy đổi</span>
                  <strong class="app-kpi-ring-val is-indigo">${C.fmtNum(ov.dtQD, 0)}</strong>
                  <span class="app-kpi-ring-sub">/ ${C.fmtNum(ov.targetQD)}</span>
                </div>
              </div>
              <div class="app-kpi-ring-foot">Target: ${C.fmtNum(ov.targetQD)}</div>
            </div>

            <div class="app-kpi-ring-item">
              <div class="app-kpi-ring-wrap">
                <svg class="app-kpi-ring-svg" viewBox="0 0 100 100" aria-hidden="true">
                  <circle class="app-kpi-ring-track is-blue" cx="50" cy="50" r="${ringRadius}" />
                  <circle class="app-kpi-ring-prog is-blue" cx="50" cy="50" r="${ringRadius}" stroke-dasharray="${ringCirc.toFixed(2)}" stroke-dashoffset="${dashOffset(pctDK)}" />
                </svg>
                <div class="app-kpi-ring-center">
                  <span class="app-kpi-ring-lbl">${hubState.realtime ? 'HT Ngày' : 'HT Dự kiến'}</span>
                  <strong class="app-kpi-ring-val is-blue">${C.fmtPct(pctMain)}</strong>
                </div>
              </div>
              <div class="app-kpi-ring-foot">${hubState.realtime ? `Target: ${C.fmtNum(ov.targetQD)}` : `DTQĐ DK: ${C.fmtNum(ov.duKienQD, 0)}`}</div>
            </div>

            <div class="app-kpi-ring-item">
              <div class="app-kpi-ring-wrap">
                <svg class="app-kpi-ring-svg" viewBox="0 0 100 100" aria-hidden="true">
                  <circle class="app-kpi-ring-track is-amber" cx="50" cy="50" r="${ringRadius}" />
                  <circle class="app-kpi-ring-prog is-amber" cx="50" cy="50" r="${ringRadius}" stroke-dasharray="${ringCirc.toFixed(2)}" stroke-dashoffset="${dashOffset(pctTD)}" />
                </svg>
                <div class="app-kpi-ring-center">
                  <span class="app-kpi-ring-lbl">Thi đua (${tdCountText})</span>
                  <strong class="app-kpi-ring-val is-amber">${pctTD}%</strong>
                </div>
              </div>
              <div class="app-kpi-ring-foot">${hubState.realtime ? `TB: ${C.fmtPct(td.tbPhanTram)}` : `Dự kiến: ${soDatDuKien}/${tongMon} - ${ptDatDuKien}%`}</div>
            </div>
          </div>
        </div>

        <div class="app-kpi-strip-card">
          <div class="app-kpi-strip-col">
            <div class="app-kpi-strip-lbl">Trả góp</div>
            <div class="app-kpi-strip-val">${C.fmtPct(ov.phanTramTraGop)}</div>
            <div class="app-kpi-strip-sub">DT: ${C.fmtNum(ov.doanhThuTraGop)}</div>
          </div>
          <div class="app-kpi-strip-col">
            <div class="app-kpi-strip-lbl">Lượt KH</div>
            <div class="app-kpi-strip-val">${C.fmtNum(ov.luotKhach, 0)}</div>
            <div class="app-kpi-strip-sub">Bill: ${C.fmtNum(ov.soBill, 0)}</div>
          </div>
          <div class="app-kpi-strip-col">
            <div class="app-kpi-strip-lbl">Quy đổi</div>
            <div class="app-kpi-strip-val">${C.fmtPct(ov.phanTramQuyDoi, 2)}</div>
            <div class="app-kpi-strip-sub">Mục tiêu: 50%</div>
          </div>
          <div class="app-kpi-strip-col">
            <div class="app-kpi-strip-lbl">Tăng/Giảm</div>
            <div class="app-kpi-strip-val"><span class="app-kpi-trend-pill ${tgCls}">${tgStr}</span></div>
            <div class="app-kpi-strip-sub">TB3T: ${C.fmtNum(ov.tb3Thang, 0)}</div>
          </div>
        </div>
      </div>
    `;
  }

  function renderOverviewOneLineNoticeHtml({ isStaffOnly = false } = {}) {
    const aiNotice = !isStaffOnly ? hubState.aiNewReportNotice : null;
    const morningNotice = hubState.morningBriefingNotice && hasUnreadMorningBriefing() ? hubState.morningBriefingNotice : null;
    if (!aiNotice && !morningNotice) return '';

    if (aiNotice && morningNotice) {
      return `
        <div class="hub-ov-oneline-notice" id="hub-ov-oneline-notice">
          <div class="hub-ov-notice-track">
            <span class="hub-ov-notice-lead">🔔 Mới:</span>
            <button type="button" class="hub-ov-notice-link" data-open-ov-notice="secretary">🤖 Báo cáo Thư ký Điều hành (${esc(aiNotice.ngay)})</button>
            <span class="hub-ov-notice-sep">·</span>
            <button type="button" class="hub-ov-notice-link is-morning" data-open-ov-notice="morning">☀️ Bản tin Sáng 07:30</button>
          </div>
          <button type="button" class="hub-ov-notice-close" id="btn-hub-ov-notice-close" title="Ẩn thông báo" aria-label="Đóng">✕</button>
        </div>
      `;
    }

    if (aiNotice) {
      return `
        <div class="hub-ov-oneline-notice" id="hub-ov-oneline-notice">
          <button type="button" class="hub-ov-notice-main" data-open-ov-notice="secretary">
            <span>🤖 Đã có Báo cáo Thư ký Điều hành mới (${esc(aiNotice.ngay)}) — <u>Xem ngay</u></span>
          </button>
          <button type="button" class="hub-ov-notice-close" id="btn-hub-ov-notice-close" title="Ẩn thông báo" aria-label="Đóng">✕</button>
        </div>
      `;
    }

    return `
      <div class="hub-ov-oneline-notice is-morning" id="hub-ov-oneline-notice">
        <button type="button" class="hub-ov-notice-main" data-open-ov-notice="morning">
          <span>☀️ Đã có ${esc(morningNotice.tieu_de || 'Bản tin Sáng 07:30')} mới — <u>Xem ngay</u></span>
        </button>
        <button type="button" class="hub-ov-notice-close" id="btn-hub-ov-notice-close" title="Ẩn thông báo" aria-label="Đóng">✕</button>
      </div>
    `;
  }

  function renderOverviewTab(isPC) {
    const C = window.DMXHubCore;
    const ov = C.computeRevenueOverview(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: hubState.realtime });
    const td = C.computeCompetitionBoard(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: hubState.realtime });
    const rk = C.computeEmployeeRanking(hubState.duLieu, hubState.caiDat, { realtime: hubState.realtime });
    const shiftText = C.buildShiftReportText(hubState.duLieu, hubState.caiDat, hubState.ngay, hubState.shiftReportType);

    const pctMain = hubState.realtime ? ov.ptHTQD : ov.ptDuKienQD;
    const pctClass = pctMain >= 100 ? 'hub-good' : pctMain >= 85 ? 'hub-warn' : 'hub-bad';

    const kpiHtml = !isPC
      ? renderAppStyleKpiGrid(ov, td)
      : `
      <div class="hub-kpi-grid">
        <div class="hub-kpi-card hub-kpi-primary">
          <span class="hub-kpi-lbl">DOANH THU QUY ĐỔI (${hubState.realtime ? 'REALTIME' : 'LŨY KẾ'})</span>
          <strong class="hub-kpi-val">${C.fmtNum(ov.dtQD)} <small>tr</small></strong>
          <span class="hub-kpi-sub">Target (${C.fmtNum(ov.ptAdj, 0)}%): <b>${C.fmtNum(ov.targetQD)} tr</b></span>
        </div>
        <div class="hub-kpi-card">
          <span class="hub-kpi-lbl">${hubState.realtime ? '% HOÀN THÀNH NGÀY' : 'DỰ KIẾN CUỐI THÁNG'}</span>
          <strong class="hub-kpi-val ${pctClass}">${C.fmtPct(pctMain)}</strong>
          <span class="hub-kpi-sub">${hubState.realtime ? `Còn thiếu: ${C.fmtNum(ov.conThieuQD)} tr` : `Dự kiến: ${C.fmtNum(ov.duKienQD)} tr`}</span>
        </div>
        <div class="hub-kpi-card">
          <span class="hub-kpi-lbl">DOANH THU THỰC &amp; TỶ LỆ QĐ</span>
          <strong class="hub-kpi-val">${C.fmtNum(ov.dtThuc)} <small>tr</small></strong>
          ${
            ov.dtThuc <= 0.0001
              ? '<span class="hub-kpi-empty-badge">Chưa đồng bộ dữ liệu</span>'
              : `<span class="hub-kpi-sub">% Quy đổi: <b>${C.fmtPct(ov.phanTramQuyDoi)}</b> · Trả chậm: <b>${C.fmtPct(ov.phanTramTraGop)}</b></span>`
          }
        </div>
        <div class="hub-kpi-card">
          <span class="hub-kpi-lbl">KHÁCH HÀNG &amp; THI ĐUA</span>
          <strong class="hub-kpi-val">${td.soMonDat}/${td.tongMonCoTarget} <small>môn đạt</small></strong>
          <span class="hub-kpi-sub">${C.fmtNum(ov.soBill, 0)} Bill / ${C.fmtNum(ov.luotKhach, 0)} Khách · PVTC ${C.fmtPct(ov.phanTramPVTC)}</span>
        </div>
      </div>
    `;

    // Full-width 50/50 row cho Ngành hàng trọng tâm & Nhân viên Top/Bottom (không bị bóp cụt tên ở 1280px)
    const topSubjects = td.rows.slice(0, isPC ? 8 : 6);
    const soTopNV = rk.quota.topCount || 3;
    const soBotNV = rk.quota.bottomCount || 3;
    let staffDisplayHtml = '';
    const renderNvMini = (nv) => `
      <div class="hub-mini-row hub-mini-aligned is-clickable ${nv.isTop ? 'row-top' : nv.isBottom ? 'row-bot' : ''}" data-inspect-nv="${esc(nv.maNV)}" title="Bấm xem hồ sơ sức khỏe & tải ảnh SK của ${esc(nv.hoTen)}">
        <span class="hub-mini-name"><b>${esc(nv.medalText)}</b> ${esc(nv.hoTen)} <small class="muted">(${esc(nv.maNV)})</small></span>
        <b class="hub-mini-val">${C.fmtNum(nv.dtQD)} tr</b>
        <span class="hub-mini-badge">${nv.phanTramHTDT !== null ? `<span class="hub-pill ${nv.phanTramHTDT >= 100 ? 'ok' : nv.phanTramHTDT >= 70 ? 'warn' : 'bad'}">${C.fmtPct(nv.phanTramHTDT)}</span>` : '<span class="muted">—</span>'}</span>
      </div>
    `;
    if (rk.rows.length === 0) {
      staffDisplayHtml = '<p class="muted">Chưa có dữ liệu doanh thu nhân viên.</p>';
    } else if (rk.rows.length <= soTopNV + soBotNV) {
      staffDisplayHtml = rk.rows.map(renderNvMini).join('');
    } else {
      const topRows = rk.rows.slice(0, soTopNV);
      const botRows = rk.rows.slice(-soBotNV);
      staffDisplayHtml = `${topRows.map(renderNvMini).join('')}<div class="hub-mini-sep">··· Nhóm cuối cần thúc đẩy ···</div>${botRows.map(renderNvMini).join('')}`;
    }

    const highlightsRowHtml = `
      <div class="hub-overview-highlights">
        <div class="hub-card">
          <h4 class="hub-mini-title">Ngành hàng trọng tâm (${td.soMonDat}/${td.tongMonCoTarget} đạt)</h4>
          ${
            topSubjects.length
              ? topSubjects
                  .map((m) => {
                    const p = hubState.realtime ? m.phanTramHT : m.phanTramDuBao;
                    return `
                      <div class="hub-mini-row hub-mini-aligned is-clickable" data-inspect-subject-idx="${m.idx}" title="Bấm xem toàn bộ nhân viên cho môn ${esc(m.tenNganhHang)}">
                        <span class="hub-mini-name">${m.isStarred ? '★ ' : ''}${esc(m.tenNganhHang)}</span>
                        <b class="hub-mini-val">${C.fmtNum(m.thucHien)}/${C.fmtNum(m.target)}</b>
                        <span class="hub-mini-badge"><span class="hub-pill ${p >= 100 ? 'ok' : p >= 85 ? 'warn' : 'bad'}">${C.fmtPct(p)}</span></span>
                      </div>
                    `;
                  })
                  .join('')
              : '<p class="muted">Chưa có dữ liệu thi đua ngày này. Bấm "Quét số" để nạp ảnh báo cáo.</p>'
          }
        </div>
        <div class="hub-card">
          <h4 class="hub-mini-title">Nhân viên Top đầu &amp; Cuối bảng</h4>
          ${staffDisplayHtml}
        </div>
      </div>
    `;

    const aiMeta = hubState.aiBriefingMeta || {};
    const docTab = hubState.overviewDocTab || 'shift';
    const isShiftTab = docTab === 'shift';
    const isMorningTab = docTab === 'morning';
    const mb = hubState.morningBriefing;
    const unreadSecretaryDot = hubState.aiNewReportNotice ? '<span class="hub-ai-dot"></span>' : '';
    const unreadMorningDot = hasUnreadMorningBriefing() ? '<span class="hub-ai-dot"></span>' : '';
    const canRegenMorning = window.state?.user?.role === 'admin' || window.state?.user?.role === 'manager' || window.state?.user?.is_super_admin;

    const aiStatusText = isMorningTab
      ? hubState.morningBriefingLoading
        ? 'Đang tổng hợp tin Đối thủ (FPT Shop, ĐM Chợ Lớn, CellphoneS, MediaMart...), Thời tiết 7 ngày & Hot Trend...'
        : mb?.noi_dung
        ? `${mb.tieu_de || 'Bản tin Sáng 07:30'}${mb.so_tin ? ` · ${mb.so_tin} tin nguồn thực` : ''}${hubState.morningBriefingIsToday ? ' · Hôm nay' : ' · Bản mới nhất'}`
        : 'Tự động tổng hợp lúc 07:30 mỗi sáng: Đối thủ, Thời tiết 7 ngày & Hot Trend.'
      : aiMeta.loading
      ? 'Thư ký AI đang tổng hợp Doanh thu, Thi đua, Nhân sự & Kế hoạch...'
      : aiMeta.updatedAt
      ? `Cập nhật lúc ${aiMeta.updatedAt}${aiMeta.source ? ` · ${aiMeta.source}` : ''}`
      : 'Tự động tổng hợp điểm mạnh, điểm yếu, đánh giá nhân sự & kế hoạch hành động khi có số liệu.';

    const aiCardBodyHtml = isMorningTab
      ? mb?.noi_dung
        ? formatSecretaryReportHtml(mb.noi_dung)
        : hubState.morningBriefingLoading
        ? '<span class="muted">Đang cào tin Đối thủ (FPT Shop, Điện Máy Chợ Lớn, CellphoneS, MediaMart...), Thời tiết 7 ngày &amp; Google Hot Search VN...</span>'
        : '<span class="muted">Chưa có Bản tin Sáng hôm nay. Hệ thống tự động tạo lúc 07:30 mỗi sáng hoặc bấm "Cập nhật bản tin" để tạo ngay.</span>'
      : hubState.aiBriefingText
      ? formatSecretaryReportHtml(hubState.aiBriefingText)
      : aiMeta.loading
      ? '<span class="muted">Đang tổng hợp báo cáo chi tiết 5 phần cho Quản lý siêu thị...</span>'
      : '<span class="muted">Khi siêu thị có số liệu, Trợ lý AI sẽ tự động lập báo cáo điểm mạnh, điểm yếu, đánh giá nhân viên &amp; kế hoạch phát triển tại đây.</span>';

    const docTabActionsHtml = isShiftTab
      ? `
        <div class="hub-mode-seg">
          <button type="button" class="hub-seg-btn${hubState.shiftReportType === 'dau_ca' ? ' active' : ''}" data-shift-type="dau_ca">Đầu ca</button>
          <button type="button" class="hub-seg-btn${hubState.shiftReportType === 'cuoi_ca' ? ' active' : ''}" data-shift-type="cuoi_ca">Cuối ca</button>
        </div>
        <button type="button" class="btn btn-primary btn-sm" id="btn-hub-copy-shift">${ico('copy')} Copy báo cáo</button>
      `
      : isMorningTab
      ? `
        ${canRegenMorning ? `<button type="button" class="btn btn-primary btn-sm" id="btn-hub-refresh-morning"${hubState.morningBriefingLoading ? ' disabled' : ''}>${ico('refresh')} ${hubState.morningBriefingLoading ? 'Đang tạo...' : 'Cập nhật bản tin'}</button>` : ''}
        ${mb?.noi_dung ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-copy-morning">${ico('copy')} Copy</button>` : ''}
      `
      : `
        <button type="button" class="btn btn-primary btn-sm" id="btn-hub-run-ai-briefing"${aiMeta.loading ? ' disabled' : ''}>${ico('refresh')} ${aiMeta.loading ? 'Đang phân tích...' : 'Phân tích lại'}</button>
        ${hubState.aiBriefingText ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-copy-ai-briefing">${ico('copy')} Copy</button>` : ''}
      `;

    // Gộp Báo cáo Ca + Thư ký AI + Bản tin Sáng thành 1 card có 3 tab gọn gàng (giảm chiều dài trang)
    const unifiedDocCardHtml = `
      <div class="hub-card" id="hub-ai-secretary-card">
        <div class="hub-card-head">
          <div class="hub-ai-subtabs" style="margin-bottom:0">
            <button type="button" class="hub-ai-subtab${isShiftTab ? ' active' : ''}" data-ov-doc-tab="shift">${ico('fileText')} Báo cáo Ca</button>
            <button type="button" class="hub-ai-subtab${docTab === 'secretary' ? ' active' : ''}" data-ov-doc-tab="secretary">${ico('sparkles')} Thư ký Điều hành${unreadSecretaryDot}</button>
            <button type="button" class="hub-ai-subtab${isMorningTab ? ' active' : ''}" data-ov-doc-tab="morning">${ico('sun')} Bản tin Sáng 07:30${unreadMorningDot}</button>
          </div>
          <div class="hub-btn-row">${docTabActionsHtml}</div>
        </div>
        ${
          isShiftTab
            ? `<textarea id="hub-shift-report-box" class="hub-report-textarea" rows="${isPC ? 11 : 9}" readonly>${esc(shiftText)}</textarea>`
            : `
              <div class="hub-ai-meta" style="margin-bottom:8px">${esc(aiStatusText)}</div>
              <div id="hub-ai-briefing-out" class="hub-ai-content">${aiCardBodyHtml}</div>
            `
        }
      </div>
    `;

    const oneLineNoticeHtml = renderOverviewOneLineNoticeHtml({ isStaffOnly: false });

    return `
      ${oneLineNoticeHtml}
      ${kpiHtml}
      ${highlightsRowHtml}
      ${unifiedDocCardHtml}
    `;
  }

  /* ==================== 5. TAB NHẬP SỐ & QUÉT ẢNH AI GEMINI ==================== */

  function renderOcrAndInputTab(isPC) {
    const C = window.DMXHubCore;
    const rev = (hubState.realtime ? hubState.duLieu?.doanhThuRealtime : hubState.duLieu?.doanhThu) || {};
    const keyMask = hubState.caiDat?.geminiApiKeyMask || hubState.caiDat?.geminiApiKey2Mask || '';
    const keyBadge = keyMask
      ? `<span class="hub-pill ok" title="Gemini API Key đã cấu hình">🔑 Key ${esc(keyMask)}</span>`
      : `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-goto-key-settings" title="Chưa nhập key riêng cho siêu thị này — bấm để vào Cài đặt nhập Gemini API Key">⚠️ Nhập Gemini Key</button>`;
    const curModel = hubState.ocrModel || (hubState.caiDat?.geminiModel && !/2\.5|2\.0|1\.5/i.test(hubState.caiDat.geminiModel) ? hubState.caiDat.geminiModel : 'auto');
    const modelOptions = [
      { id: 'auto', label: '🤖 Tự động (Flash 3.x mới nhất)' },
      { id: 'gemini-3.6-flash', label: 'gemini-3.6-flash' },
      { id: 'gemini-3.5-flash-lite', label: 'gemini-3.5-flash-lite' },
      { id: 'gemini-3.5-flash', label: 'gemini-3.5-flash' },
      { id: 'gemini-3.7-flash', label: 'gemini-3.7-flash' },
      { id: 'gemini-3.8-flash', label: 'gemini-3.8-flash' },
      { id: 'gemini-3.1-flash-lite-preview', label: 'gemini-3.1-flash-lite-preview' },
      { id: 'gemini-flash-lite-latest', label: 'gemini-flash-lite-latest' },
      { id: 'gemini-flash-latest', label: 'gemini-flash-latest' },
    ];

    const job = hubState.vpsScanJob;
    let vpsBannerHtml = '';
    if (job) {
      const st = String(job.status || 'pending');
      const stMeta = {
        uploading: { icon: '⬆️', title: 'Đang tải ảnh nguyên gốc lên máy chủ VPS...', cls: 'pending' },
        pending: { icon: '⏳', title: 'Đã gửi lên hàng đợi VPS — đang chờ VPS nhận quét...', cls: 'pending' },
        processing: { icon: '🤖', title: 'VPS đang đọc ảnh nguyên gốc bằng Gemini Flash AI...', cls: 'pending' },
        done: { icon: '✅', title: 'VPS đã quét xong & tự đồng bộ 2 chiều sang App iOS và Web!', cls: 'ok' },
        error: { icon: '❌', title: 'Phiên quét VPS gặp lỗi', cls: 'err' },
      }[st] || { icon: 'ℹ️', title: 'Trạng thái phiên quét VPS', cls: 'pending' };
      const detailText = st === 'error' ? (job.loi || job.tom_tat || 'Không đọc được dữ liệu trong ảnh.') : (job.tom_tat || '');
      vpsBannerHtml = `
        <div class="hub-vps-scan-banner is-${stMeta.cls}">
          <div class="hub-vps-scan-head">
            <span>${stMeta.icon} <strong>${esc(stMeta.title)}</strong></span>
            ${job.so_anh ? `<span class="hub-pill">${Number(job.so_anh)} ảnh gốc</span>` : ''}
          </div>
          ${detailText ? `<pre class="hub-vps-scan-summary">${esc(detailText)}</pre>` : ''}
          ${
            st === 'done'
              ? `
                <div class="hub-vps-scan-actions">
                  <button type="button" class="btn btn-primary btn-sm" id="btn-vps-scan-view-ov">📊 Xem số liệu Tổng quan</button>
                  <button type="button" class="btn btn-ghost btn-sm" id="btn-vps-scan-dismiss">Đóng</button>
                </div>
              `
              : st === 'error'
              ? `<div class="hub-vps-scan-actions"><button type="button" class="btn btn-ghost btn-sm" id="btn-vps-scan-dismiss">Đóng</button></div>`
              : `<div class="muted" style="font-size:0.78rem;margin-top:4px">Bạn có thể chuyển sang tab khác hoặc tắt Web — VPS chạy ngầm và tự đồng bộ kết quả về App iOS &amp; Web.</div>`
          }
        </div>
      `;
    }

    return `
      <div class="${isPC ? 'hub-split-2' : 'hub-stack'}">
        <div class="hub-card">
          <div class="hub-card-head">
            <div>
              <h3>🖥️ Quét ảnh Báo cáo qua VPS AI (Ảnh nguyên gốc)</h3>
              <span class="muted">Gửi nguyên file gốc không nén lên VPS — tự phân loại Lũy kế/Realtime &amp; đồng bộ 2 chiều về App iOS</span>
            </div>
            <div class="hub-ocr-head-tools">
              <select id="hub-ocr-model-select" class="hub-select" title="Chọn model Gemini ưu tiên trên VPS">
                ${modelOptions
                  .map((m) => `<option value="${esc(m.id)}"${curModel === m.id ? ' selected' : ''}>${esc(m.label)}</option>`)
                  .join('')}
              </select>
              ${keyBadge}
            </div>
          </div>
          ${
            isPC
              ? `
                <div id="hub-ocr-dropzone" class="hub-dropzone">
                  <div class="hub-drop-title">📂 Kéo-thả nhiều ảnh báo cáo vào đây hoặc nhấn <code>Ctrl + V</code> để dán ảnh</div>
                  <div class="muted">Web giữ nguyên 100% file ảnh gốc (KHÔNG nén) và chuyển thẳng sang VPS quét AI → tự đồng bộ về App iOS, Web &amp; Bot LINE</div>
                  <input type="file" id="hub-ocr-files" accept="image/*" multiple class="hidden" />
                  <button type="button" class="btn btn-primary" id="btn-hub-pick-ocr" style="margin-top:10px">📤 Chọn nhiều ảnh gốc gửi VPS</button>
                </div>
              `
              : `
                <div class="hub-pwa-camera-box">
                  <input type="file" id="hub-ocr-camera" accept="image/*" capture="environment" class="hidden" />
                  <input type="file" id="hub-ocr-files" accept="image/*" multiple class="hidden" />
                  <button type="button" class="btn btn-primary btn-full hub-big-cam-btn" id="btn-hub-pick-ocr">🖼️ Chọn nhiều ảnh gốc gửi VPS quét</button>
                  <button type="button" class="btn btn-ghost btn-full" id="btn-hub-open-camera" style="margin-top:8px">📸 Chụp trực tiếp bằng Camera</button>
                  <div class="muted" style="font-size:0.78rem;margin-top:6px;text-align:center">Ảnh gửi nguyên bản không nén lên VPS → tự đồng bộ về App iOS &amp; Web</div>
                </div>
              `
          }
          ${vpsBannerHtml}
          <div id="hub-ocr-status-list" class="hub-ocr-queue">
            ${hubState.ocrQueue
              .map(
                (q) => `
                  <div class="hub-ocr-item ${q.status}">
                    <span>${esc(q.name)}</span>
                    <b>${esc(q.message)}</b>
                  </div>
                `
              )
              .join('')}
          </div>
        </div>

        <div class="hub-card">
          <div class="hub-card-head">
            <h3>✏️ Nhập / Chỉnh nhanh Chỉ số Doanh thu (${hubState.realtime ? 'Realtime' : 'Lũy kế'})</h3>
            <span class="muted">Cập nhật phân vùng độc lập — không đè bảng khác</span>
          </div>
          <form id="hub-manual-rev-form" class="hub-form-grid">
            <div class="field">
              <label>DT Quy đổi (tr)</label>
              <input type="number" step="0.01" id="inp-dt-qd" value="${C.num(rev.doanhThuQuyDoi)}" />
            </div>
            <div class="field">
              <label>Target Quy đổi gốc (tr)</label>
              <input type="number" step="0.01" id="inp-tg-qd" value="${C.num(rev.targetQuyDoi)}" />
            </div>
            <div class="field">
              <label>DT Dự kiến QĐ (tr)</label>
              <input type="number" step="0.01" id="inp-dk-qd" value="${C.num(rev.duKienQuyDoi)}" />
            </div>
            <div class="field">
              <label>DT Thực (tr)</label>
              <input type="number" step="0.01" id="inp-dt-thuc" value="${C.num(rev.doanhThuThuc)}" />
            </div>
            <div class="field">
              <label>% Trả chậm / Trả góp</label>
              <input type="number" step="0.1" id="inp-tra-gop" value="${C.num(rev.phanTramTraGop)}" />
            </div>
            <div class="field">
              <label>Số Bill / Lượt khách</label>
              <div class="hub-dual-input">
                <input type="number" step="1" id="inp-so-bill" placeholder="Số Bill" title="Số Bill" value="${C.num(rev.soBill)}" />
                <input type="number" step="1" id="inp-luot-khach" placeholder="Lượt khách" title="Lượt khách" value="${C.num(rev.luotKhach)}" />
              </div>
            </div>
            <div class="field" style="grid-column: 1 / -1">
              <button type="submit" class="btn btn-primary btn-full">💾 Lưu phân vùng Doanh thu ${hubState.realtime ? 'Realtime' : 'Lũy kế'}</button>
            </div>
          </form>

          <div style="margin-top:14px;padding-top:12px;border-top:1px solid var(--border)">
            <h4 class="hub-mini-title">📋 Dán nhanh bảng copy từ Excel / BI (Thi đua hoặc Nhân viên)</h4>
            <div class="hub-paste-bar">
              <select id="hub-tsv-type" class="hub-select">
                <option value="thi_dua">Bảng Thi đua ngành hàng (Tên môn | Thực hiện | Target)</option>
                <option value="nhan_vien">Bảng Doanh thu Nhân viên (Mã NV | Họ tên | DT QĐ | SL)</option>
              </select>
              <button type="button" class="btn btn-primary btn-sm" id="btn-hub-apply-tsv">Nạp &amp; Lưu</button>
            </div>
            <textarea id="hub-tsv-input" class="hub-report-textarea" rows="4" placeholder="Dán các dòng copy từ Excel vào đây..."></textarea>
          </div>
        </div>
      </div>
    `;
  }

  /* ==================== 6. TAB BẢNG THI ĐUA, THI ĐUA TỈNH (VTB) & TỒN KHO ==================== */

  function renderCompetitionTab(isPC, isReadonly) {
    const C = window.DMXHubCore;
    const subNav = isPC
      ? `
      <div class="hub-pill-tabs">
        <button type="button" class="hub-pill-tab${hubState.compSubTab === 'store' ? ' active' : ''}" data-comp-sub="store">${ico('trophy')} Thi đua Ngành hàng</button>
        <button type="button" class="hub-pill-tab${hubState.compSubTab === 'tracked' ? ' active' : ''}" data-comp-sub="tracked">${ico('target')} Theo dõi môn</button>
        <button type="button" class="hub-pill-tab${hubState.compSubTab === 'chart' ? ' active' : ''}" data-comp-sub="chart">${ico('trend')} Biểu đồ</button>
        ${!isReadonly && hubState.canViewProvinceVtb ? `<button type="button" class="hub-pill-tab${hubState.compSubTab === 'vtb' ? ' active' : ''}" data-comp-sub="vtb">${ico('medal')} Thi đua Tỉnh (VTB)</button>` : ''}
        ${!isReadonly ? `<button type="button" class="hub-pill-tab${hubState.compSubTab === 'inventory' ? ' active' : ''}" data-comp-sub="inventory">${ico('box')} Lọc Tồn kho Excel</button>` : ''}
      </div>
    `
      : '';

    if (hubState.compSubTab === 'tracked') {
      const dsDot = Array.isArray(hubState.caiDat?.danhSachDotThiDua) ? hubState.caiDat.danhSachDotThiDua : [];
      const activeDotId = hubState.selectedDotId || hubState.caiDat?.idDotThiDuaDangChon || dsDot[0]?.id || '';
      const activeDot = dsDot.find((d) => String(d.id) === String(activeDotId)) || dsDot[0] || null;
      const rep = activeDot ? C.computeTrackedCampaignReport(activeDot, hubState.monthDays, hubState.ngay) : null;

      return `
        ${subNav}
        <div class="hub-card">
          <div class="hub-card-head">
            <div>
              <h3>🎯 Theo dõi các môn thi đua (Đợt khoảng ngày)</h3>
              <p class="muted">Đồng bộ tự động các đợt thi đua & target riêng từ App iOS, cộng dồn số Realtime theo khoảng ngày</p>
            </div>
            <div class="hub-btn-row hub-comp-toolbar">
              ${
                dsDot.length
                  ? `
                    <select id="hub-dot-select" class="hub-select">
                      ${dsDot
                        .map(
                          (d) =>
                            `<option value="${esc(d.id)}"${String(d.id) === String(activeDot?.id) ? ' selected' : ''}>${esc(d.tenDot || 'Đợt thi đua')} (${esc(d.ngayBatDau || '')} → ${esc(d.ngayKetThuc || '')})</option>`
                        )
                        .join('')}
                    </select>
                  `
                  : ''
              }
              ${activeDot ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-tracked-export-png">${ico('image')} Xuất ảnh</button>` : ''}
              ${!isReadonly && activeDot ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-tracked-add-mon">${ico('plus')} Thêm môn</button>` : ''}
              ${!isReadonly ? `<button type="button" class="btn btn-primary btn-sm" id="btn-tracked-new-dot">${ico('plus')} Tạo đợt mới</button>` : ''}
            </div>
          </div>
          ${
            rep
              ? `
                <div class="hub-summary-strip">
                  📅 <b>${esc(rep.dot.tenDot || 'Đợt thi đua')}</b> (${esc(rep.dot.ngayBatDau)} → ${esc(rep.dot.ngayKetThuc)})
                  • Đạt: <b>${rep.soMonDat}/${rep.tongMonCoTarget}</b> môn
                  • TB: <b>${C.fmtPct(rep.tbPhanTramHT)}</b>
                  • Ngày có số RT: <b>${rep.soNgayCoSoRealtime}/${rep.tongSoNgay}</b>
                  • ${rep.daKetThuc ? '<b>Đã kết thúc</b>' : `Còn lại: <b>${rep.soNgayConLai} ngày</b>`}
                </div>
                ${
                  rep.cacDong.length
                    ? `
                      <div class="hub-subj-list">
                        ${rep.cacDong
                          .map((r, i) => {
                            const fillPct = Math.min(100, Math.max(0, r.phanTramHT));
                            const cls = r.phanTramHT >= 100 ? 'is-ok' : r.phanTramHT >= 70 ? 'is-mid' : 'is-bad';
                            const statusText = r.datTarget
                              ? '<span class="hub-subj-ok">✓ Đã đạt target</span>'
                              : `<span>Thiếu ${C.fmtNum(r.conThieu)} • Cần chạy ${C.fmtNum(r.canChayMoiNgay)}/ngày</span>`;
                            const targetHtml = !isReadonly
                              ? `<button type="button" class="hub-tracked-target-btn" data-edit-tracked-idx="${r.idx}" title="Bấm để sửa Target môn này">${C.fmtNum(r.target)} ✏️</button>`
                              : `<b>${C.fmtNum(r.target)}</b>`;
                            return `
                              <div class="hub-subj-row ${cls}">
                                <div class="hub-subj-fill ${cls}" style="width:${fillPct}%"></div>
                                <div class="hub-subj-stt">${i + 1}</div>
                                <div class="hub-subj-name">
                                  <b>${esc(r.tenMon)}</b>
                                  <span class="tag" style="margin-left:6px">${esc(r.loaiChiTieu)}</span>
                                </div>
                                <div class="hub-subj-num">
                                  <b>${C.fmtNum(r.daDat)}</b> / ${targetHtml}
                                  <div class="hub-subj-sub">${statusText}</div>
                                </div>
                                <div class="hub-subj-pct ${cls}">${C.fmtPct(r.phanTramHT)}</div>
                              </div>
                            `;
                          })
                          .join('')}
                      </div>
                    `
                    : '<div class="empty-state">Đợt này chưa thêm môn thi đua nào. Bấm "+ Thêm môn" ở trên để thêm môn & nhập target.</div>'
                }
              `
              : '<div class="empty-state">Chưa có Đợt theo dõi môn nào. Bấm "+ Tạo đợt mới" ở trên hoặc tạo trên App rồi đồng bộ.</div>'
          }
        </div>
      `;
    }

    if (hubState.compSubTab === 'chart') {
      const ch = C.computeMonthlyRealtimeChart(hubState.monthDays, hubState.ngay, hubState.duLieu, hubState.caiDat);
      const svgW = 860;
      const svgH = 260;
      const padL = 48;
      const padR = 16;
      const padT = 22;
      const padB = 34;
      const plotW = svgW - padL - padR;
      const plotH = svgH - padT - padB;
      const n = Math.max(1, ch.days.length);
      const step = plotW / n;
      const barW = Math.max(8, Math.min(22, step * 0.68));
      const yFor = (val) => padT + plotH - (Math.max(0, val) / ch.maxDT) * plotH;
      const targetY = ch.targetPerDay > 0 ? yFor(ch.targetPerDay) : null;

      const barsSvg = ch.days
        .map((d, idx) => {
          const x = padL + idx * step + (step - barW) / 2;
          const h = d.dtQD > 0 ? Math.max(3, (d.dtQD / ch.maxDT) * plotH) : 2;
          const y = padT + plotH - h;
          const fill = !d.hasData
            ? 'rgba(148,163,184,0.22)'
            : d.target > 0 && d.dtQD >= d.target
            ? '#16a34a'
            : '#2563eb';
          const stroke = d.isSelected ? '#f59e0b' : 'none';
          return `
            <g>
              <rect x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${barW.toFixed(1)}" height="${h.toFixed(1)}" rx="3" fill="${fill}" stroke="${stroke}" stroke-width="${d.isSelected ? 2 : 0}">
                <title>Ngày ${d.ymd}: ${C.fmtNum(d.dtQD)} tr QĐ (${C.fmtPct(d.pct)} target ngày)</title>
              </rect>
              ${d.dtQD > 0 ? `<text x="${(x + barW / 2).toFixed(1)}" y="${Math.max(12, y - 4).toFixed(1)}" text-anchor="middle" font-size="9" fill="currentColor" opacity="0.8">${C.fmtNum(d.dtQD)}</text>` : ''}
              <text x="${(x + barW / 2).toFixed(1)}" y="${svgH - 12}" text-anchor="middle" font-size="10" fill="currentColor" opacity="${d.isSelected ? '1' : '0.65'}" font-weight="${d.isSelected ? '700' : '400'}">${d.day}</text>
            </g>
          `;
        })
        .join('');

      return `
        ${subNav}
        <div class="hub-kpi-grid">
          <div class="hub-kpi-card"><span class="hub-kpi-lbl">TỔNG DT QĐ RT THÁNG</span><strong class="hub-kpi-val">${C.fmtNum(ch.totalDT)} tr</strong><span class="hub-kpi-sub">${ch.activeCount}/${ch.daysInMonth} ngày có số</span></div>
          <div class="hub-kpi-card"><span class="hub-kpi-lbl">TRUNG BÌNH / NGÀY</span><strong class="hub-kpi-val">${C.fmtNum(ch.avgDT)} tr</strong><span class="hub-kpi-sub">Tính trên ngày có số RT</span></div>
          <div class="hub-kpi-card"><span class="hub-kpi-lbl">TARGET / NGÀY</span><strong class="hub-kpi-val">${C.fmtNum(ch.targetPerDay)} tr</strong><span class="hub-kpi-sub">Chia đều ${ch.daysInMonth} ngày</span></div>
          <div class="hub-kpi-card"><span class="hub-kpi-lbl">NGÀY ĐẠT TARGET</span><strong class="hub-kpi-val hub-good">${ch.passDays}/${ch.activeCount}</strong><span class="hub-kpi-sub">Tháng ${esc(ch.monthPrefix)}</span></div>
        </div>
        <div class="hub-card">
          <div class="hub-card-head">
            <div>
              <h3>📈 Biểu đồ Doanh thu Quy đổi Realtime theo ngày — Tháng ${esc(ch.monthPrefix)}</h3>
              <p class="muted">Cột xanh lá: đạt target ngày • Cột xanh dương: chưa đạt • Đường nét đứt đỏ: Target ngày (${C.fmtNum(ch.targetPerDay)} tr)</p>
            </div>
          </div>
          <div class="hub-chart-wrap">
            <svg viewBox="0 0 ${svgW} ${svgH}" class="hub-chart-svg" role="img" aria-label="Biểu đồ doanh thu realtime theo ngày">
              <line x1="${padL}" y1="${padT + plotH}" x2="${svgW - padR}" y2="${padT + plotH}" stroke="currentColor" stroke-opacity="0.2" />
              <text x="${padL - 6}" y="${padT + 4}" text-anchor="end" font-size="10" fill="currentColor" opacity="0.6">${Math.round(ch.maxDT)}</text>
              <text x="${padL - 6}" y="${padT + plotH / 2}" text-anchor="end" font-size="10" fill="currentColor" opacity="0.6">${Math.round(ch.maxDT / 2)}</text>
              <text x="${padL - 6}" y="${padT + plotH}" text-anchor="end" font-size="10" fill="currentColor" opacity="0.6">0</text>
              ${
                targetY !== null
                  ? `<line x1="${padL}" y1="${targetY.toFixed(1)}" x2="${svgW - padR}" y2="${targetY.toFixed(1)}" stroke="#dc2626" stroke-width="1.5" stroke-dasharray="5,4" />`
                  : ''
              }
              ${barsSvg}
            </svg>
          </div>
        </div>
      `;
    }

    if (hubState.compSubTab === 'vtb' && !isReadonly && hubState.canViewProvinceVtb) {
      return `
        ${subNav}
        ${window.DMXProvinceVTB ? window.DMXProvinceVTB.render() : '<div class="empty-state">Đang tải module Thi đua Tỉnh...</div>'}
      `;
    }

    if (hubState.compSubTab === 'inventory' && !isReadonly) {
      const rows = hubState.inventoryRows || [];
      const q = hubState.inventoryQuery.trim().toLowerCase();
      const filtered = q ? rows.filter((r) => r.search.includes(q)).slice(0, 150) : rows.slice(0, 150);
      return `
        ${subNav}
        <div class="hub-card">
          <div class="hub-card-head">
            <h3>📦 Lọc Dữ liệu Tồn kho Siêu thị (.xlsx / .csv)</h3>
            <div class="hub-btn-row">
              <input type="search" id="hub-inv-search" class="hub-input-sm" placeholder="Tìm tên SP, model, ngành hàng..." value="${esc(hubState.inventoryQuery)}" />
              <input type="file" id="hub-inv-file" accept=".xlsx,.xls,.csv" class="hidden" />
              <button type="button" class="btn btn-primary btn-sm" id="btn-hub-pick-inv">📂 Nạp Excel Tồn kho</button>
            </div>
          </div>
          ${
            filtered.length
              ? `
                <p class="muted">Hiển thị ${filtered.length}/${rows.length} dòng khớp bộ lọc</p>
                <div class="table-wrap">
                  <table class="data-table hub-dense-table">
                    <tbody>
                      ${filtered
                        .map((r) => `<tr>${r.cells.map((c) => `<td>${esc(c)}</td>`).join('')}</tr>`)
                        .join('')}
                    </tbody>
                  </table>
                </div>
              `
              : '<div class="empty-state">Nạp file Excel tồn kho ERP để tra cứu nhanh model tồn tại siêu thị.</div>'
          }
        </div>
      `;
    }

    const td = C.computeCompetitionBoard(hubState.duLieu, hubState.caiDat, hubState.ngay, {
      realtime: hubState.realtime,
      sortMode: hubState.compSort,
      onlyTracked: hubState.compOnlyTracked,
    });

    const groupsDef = Array.isArray(td.groupsDef) ? td.groupsDef : [];
    const buildGroupedBuckets = (list) => {
      const buckets = [];
      if (hubState.compGroupEnabled && groupsDef.length > 0) {
        const groupNameById = new Map(groupsDef.map((g) => [String(g.id || ''), String(g.ten || g.id || '')]));
        const byGid = new Map();
        for (const r of list) {
          const gid = r.groupId || '__other__';
          if (!byGid.has(gid)) byGid.set(gid, []);
          byGid.get(gid).push(r);
        }
        for (const g of groupsDef) {
          const gid = String(g.id || '');
          const items = byGid.get(gid);
          if (items && items.length) {
            buckets.push({ id: gid, title: String(g.ten || gid).toUpperCase(), maMau: g.maMau || 'xanh_duong', rows: items });
            byGid.delete(gid);
          }
        }
        const rest = byGid.get('__other__');
        if (rest && rest.length) {
          buckets.push({ id: '__other__', title: 'CÁC MÔN KHÁC', maMau: 'xam', rows: rest });
        }
        for (const [gid, items] of byGid.entries()) {
          if (gid !== '__other__' && items.length) {
            buckets.push({ id: gid, title: (groupNameById.get(gid) || gid).toUpperCase(), maMau: 'xam', rows: items });
          }
        }
      } else {
        buckets.push({ id: '__all__', title: '', maMau: '', rows: list });
      }
      return buckets;
    };

    const GROUP_COLORS = {
      xanh_duong: { label: 'Xanh dương', bg: '#1d4ed8', light: '#eff6ff' },
      vang_cam: { label: 'Vàng cam', bg: '#b45309', light: '#fffbeb' },
      xanh_la: { label: 'Xanh lá', bg: '#0f5132', light: '#ecfdf5' },
      tim: { label: 'Tím', bg: '#6d28d9', light: '#f5f3ff' },
      do_san_ho: { label: 'Đỏ san hô', bg: '#be123c', light: '#fff1f2' },
      xanh_ngoc: { label: 'Xanh ngọc', bg: '#0f766e', light: '#f0fdfa' },
      xam: { label: 'Xám', bg: '#475569', light: '#f8fafc' },
    };
    const groupColorBg = (maMau) => (GROUP_COLORS[maMau] || GROUP_COLORS.xanh_la).bg;

    const toolbar = `
      <div class="hub-card-head">
        <div>
          <h3>Bảng Thi đua Ngành hàng — ${hubState.realtime ? 'Realtime' : 'Lũy kế'} (${td.soMonDat}/${td.tongMonCoTarget} đạt • TB ${C.fmtPct(td.tbPhanTram)})</h3>
          <span class="muted">Bấm vào tên môn để xem chi tiết toàn bộ nhân viên${isPC && !isReadonly ? ' · Bấm vào số Thực hiện / Target để sửa nhanh' : ''}</span>
        </div>
        <div class="hub-btn-row hub-comp-toolbar">
          <button type="button" class="btn btn-sm hub-toggle-btn${hubState.compGroupEnabled ? ' is-active' : ''}" id="btn-hub-config-groups" title="Mở bảng chia nhóm & chọn màu sắc giống App">${ico('layers')} ${hubState.compGroupEnabled ? `Chia nhóm (${groupsDef.length})` : 'Chia nhóm'}</button>
          <button type="button" class="btn btn-sm hub-toggle-btn${hubState.compShowProgress ? ' is-active' : ''}" id="btn-hub-toggle-progress" title="Bật/tắt thanh tiến độ trên cột Chương trình Thi đua">${ico('chart')} Tiến độ</button>
          ${td.hasTrackedFilter ? `<button type="button" class="btn btn-sm hub-toggle-btn${hubState.compOnlyTracked ? ' is-active' : ''}" id="btn-hub-toggle-tracked" title="Chỉ hiện các môn đang theo dõi trên App">${ico('target')} ${hubState.compOnlyTracked ? `Theo dõi (${td.trackedCount})` : `Tất cả (${td.rawCount})`}</button>` : ''}
          <select id="hub-comp-sort" class="hub-select">
            <option value="pct_desc"${hubState.compSort === 'pct_desc' ? ' selected' : ''}>% HT Cao → Thấp</option>
            <option value="pct_asc"${hubState.compSort === 'pct_asc' ? ' selected' : ''}>% HT Thấp → Cao</option>
            <option value="gap_desc"${hubState.compSort === 'gap_desc' ? ' selected' : ''}>Còn thiếu nhiều nhất</option>
            <option value="name_az"${hubState.compSort === 'name_az' ? ' selected' : ''}>Tên môn A → Z</option>
          </select>
          ${!isReadonly ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-add-subject">${ico('plus')} Thêm môn</button>` : ''}
          ${!isReadonly ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-filter-words">${ico('filter')} Lọc cụm từ</button>` : ''}
        </div>
      </div>
    `;

    // Giao diện PWA Di động: giống hệt App iOS (7 thẻ KPI + bộ lọc 2 hàng + bảng thi đua có thanh tiến độ phủ nền từng dòng)
    if (!isPC) {
      const ov = C.computeRevenueOverview(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: hubState.realtime });
      const allRows = td.rows || [];
      const passRows = allRows.filter((r) => r.phanTramHT >= 100);
      const failRows = allRows.filter((r) => r.phanTramHT < 100);
      const visibleRows =
        hubState.compFilter === 'pass' ? passRows : hubState.compFilter === 'fail' ? failRows : allRows;

      const groupedBuckets = buildGroupedBuckets(visibleRows);

      const sortLabels = {
        pct_desc: '⇅ HT Cao↓',
        pct_asc: '⇅ HT Thấp↑',
        gap_desc: '⇅ Thiếu nhiều',
        name_az: '⇅ Tên A-Z',
      };

      let stt = 0;
      const rowsHtml = visibleRows.length
        ? groupedBuckets
            .map((bucket) => {
              const dkDatCount = bucket.rows.filter(
                (r) => (hubState.realtime ? r.phanTramHT : r.phanTramDuBao) >= 100
              ).length;
              const groupHead = bucket.title
                ? `<div class="app-td-group-head" style="background:${groupColorBg(bucket.maMau)}">
                    <span>${esc(bucket.title)} (${bucket.rows.length} môn)</span>
                    <span>${hubState.realtime ? 'Đạt' : 'DK đạt'}: ${dkDatCount}/${bucket.rows.length} môn</span>
                  </div>`
                : '';
              const itemsHtml = bucket.rows
                .map((r) => {
                  stt += 1;
                  const pctDK = hubState.realtime ? r.phanTramHT : r.phanTramDuBao;
                  const pctHT = r.phanTramHT;
                  const fillPct = Math.min(100, Math.max(0, pctHT));
                  const fillCls = pctDK >= 100 ? 'is-ok' : pctDK >= 80 ? 'is-warn' : 'is-bad';
                  const dkBadgeCls = pctDK >= 100 ? 'is-ok' : pctDK >= 80 ? 'is-warn' : 'is-bad';
                  const htCls = pctHT >= 100 ? 'is-ok' : pctHT >= 80 ? 'is-warn' : 'is-bad';
                  const subStatus =
                    r.chenhLech >= 0
                      ? `<span class="app-td-ok">Đã đạt</span>`
                      : `<span class="app-td-miss">Thiếu ${C.fmtNum(r.conThieu)}</span>`;
                  const dkCellHtml = hubState.realtime
                    ? (() => {
                        if (r.lkThuaThieuSauRT === null || r.lkThuaThieuSauRT === undefined) {
                          return `<span class="app-td-dk-pill">—</span>`;
                        }
                        const v = r.lkThuaThieuSauRT;
                        const cls = v >= -0.005 ? 'is-ok' : 'is-bad';
                        const txt = v >= -0.005 ? `+${C.fmtNum(Math.max(0, v))} ✓` : `-${C.fmtNum(Math.abs(v))}`;
                        return `<span class="app-td-dk-pill ${cls}">${txt}</span>`;
                      })()
                    : `<span class="app-td-dk-pill ${dkBadgeCls}">${Math.round(pctDK)}%${pctDK >= 100 ? ' ✓' : ''}</span>`;
                  return `
                    <div class="app-td-row" data-inspect-subject-idx="${r.idx}" title="Bấm xem thi đua toàn bộ nhân viên cho môn này">
                      <div class="app-td-fill ${fillCls}" style="width:${fillPct}%"></div>
                      <div class="app-td-cell app-td-stt">${stt}</div>
                      <div class="app-td-cell app-td-name${r.isStarred ? ' is-star' : ''}">${r.isStarred ? '★ ' : ''}${esc(r.tenNganhHang)}</div>
                      <div class="app-td-cell app-td-th">
                        <div class="app-td-th-val">${C.fmtNum(r.thucHien)} / ${C.fmtNum(r.target)}</div>
                        ${subStatus}
                      </div>
                      <div class="app-td-cell app-td-ht ${htCls}">${C.fmtPct(pctHT, 2)}</div>
                      <div class="app-td-cell app-td-dk">
                        ${dkCellHtml}
                      </div>
                    </div>
                  `;
                })
                .join('');
              return groupHead + itemsHtml;
            })
            .join('')
        : '<div class="empty-state">Chưa có danh sách môn thi đua.</div>';

      const scopeVal = hubState.compOnlyTracked && td.hasTrackedFilter ? 'tracked' : 'all';

      return `
        ${renderAppStyleKpiGrid(ov, td)}
        <div class="app-td-shell-card">
          <div class="app-td-filter-bar">
            <div class="app-td-filter-row1">
              <div class="app-td-seg">
                <button type="button" class="app-td-seg-btn${hubState.compFilter === 'all' ? ' active' : ''}" data-comp-filter="all">Tất cả (${allRows.length})</button>
                <button type="button" class="app-td-seg-btn${hubState.compFilter === 'pass' ? ' active' : ''}" data-comp-filter="pass">Đạt (${passRows.length})</button>
                <button type="button" class="app-td-seg-btn${hubState.compFilter === 'fail' ? ' active' : ''}" data-comp-filter="fail">Chưa đạt (${failRows.length})</button>
              </div>
              <select id="hub-comp-scope" class="app-td-scope-sel" aria-label="Phạm vi môn">
                <option value="all"${scopeVal === 'all' ? ' selected' : ''}>Tất cả môn</option>
                ${td.hasTrackedFilter ? `<option value="tracked"${scopeVal === 'tracked' ? ' selected' : ''}>Theo dõi (${td.trackedCount})</option>` : ''}
                ${!isReadonly && hubState.canViewProvinceVtb ? `<option value="vtb">🏅 Thi đua Tỉnh</option>` : ''}
              </select>
            </div>
            <div class="app-td-filter-row2">
              <button type="button" class="app-td-big-btn${hubState.compGroupEnabled ? ' is-navy' : ''}" id="btn-hub-config-groups">🗂️ ${groupsDef.length > 0 ? `${groupsDef.length} nhóm` : 'Chia nhóm'}</button>
              <select id="hub-comp-sort" class="app-td-big-sel" aria-label="Sắp xếp">
                <option value="pct_desc"${hubState.compSort === 'pct_desc' ? ' selected' : ''}>${sortLabels.pct_desc}</option>
                <option value="pct_asc"${hubState.compSort === 'pct_asc' ? ' selected' : ''}>${sortLabels.pct_asc}</option>
                <option value="gap_desc"${hubState.compSort === 'gap_desc' ? ' selected' : ''}>${sortLabels.gap_desc}</option>
                <option value="name_az"${hubState.compSort === 'name_az' ? ' selected' : ''}>${sortLabels.name_az}</option>
              </select>
            </div>
          </div>
          <div class="app-td-board">
            <div class="app-td-thead">
              <div class="app-td-stt">STT</div>
              <div class="app-td-name">Môn thi đua</div>
              <div class="app-td-th">TH / Target</div>
              <div class="app-td-ht">HT</div>
              <div class="app-td-dk">${hubState.realtime ? 'Thừa/Thiếu LK' : 'DK tháng'}</div>
            </div>
            ${rowsHtml}
          </div>
        </div>
      `;
    }

    // Giao diện PC Màn hình lớn: hiện khối chỉ số Doanh thu phía trên bảng Thi đua giống hệt App
    const ovPC = C.computeRevenueOverview(hubState.duLieu, hubState.caiDat, hubState.ngay, { realtime: hubState.realtime });
    const pcBuckets = buildGroupedBuckets(td.rows || []);
    const colSpan = hubState.realtime ? 8 : 9;
    return `
      ${subNav}
      <div class="hub-pc-kpi-banner">${renderAppStyleKpiGrid(ovPC, td)}</div>
      <div class="hub-card">
        ${toolbar}
        <div class="table-wrap">
          <table class="data-table hub-dense-table hub-comp-table">
            <thead>
              <tr>
                <th style="width:44px">⭐</th>
                <th>Chương trình Thi đua</th>
                <th style="width:70px;text-align:center">Loại</th>
                <th style="text-align:right">Thực hiện</th>
                <th style="text-align:right">Target</th>
                <th style="text-align:right">Còn thiếu / Vượt</th>
                <th style="text-align:center">% HT</th>
                ${
                  hubState.realtime
                    ? '<th style="text-align:right" title="Thừa/Thiếu Lũy kế sau khi trừ đi số đã bán thêm trong Realtime hôm nay">Thừa/Thiếu LK</th>'
                    : '<th style="text-align:right">Dự kiến tháng</th><th style="text-align:center">% Dự kiến</th>'
                }
              </tr>
            </thead>
            <tbody>
              ${
                td.rows.length
                  ? pcBuckets
                      .map((bucket) => {
                        const dkDatCount = bucket.rows.filter(
                          (r) => (hubState.realtime ? r.phanTramHT : r.phanTramDuBao) >= 100
                        ).length;
                        const groupRow = bucket.title
                          ? `<tr class="hub-td-group-tr">
                              <td colspan="${colSpan}">
                                <div class="hub-td-group-bar" style="background:${groupColorBg(bucket.maMau)}">
                                  <span>${esc(bucket.title)} (${bucket.rows.length} môn)</span>
                                  <span>${hubState.realtime ? 'Đạt' : 'DK đạt'}: ${dkDatCount}/${bucket.rows.length} môn</span>
                                </div>
                              </td>
                            </tr>`
                          : '';
                        const itemsHtml = bucket.rows
                          .map((r) => {
                            const pct = hubState.realtime ? r.phanTramHT : r.phanTramDuBao;
                            const fillW = Math.min(100, Math.max(0, r.phanTramHT));
                            const barCls = pct >= 100 ? 'is-ok' : pct >= 80 ? 'is-warn' : 'is-bad';
                            return `
                              <tr class="${pct >= 100 && !hubState.compShowProgress ? 'hub-tr-ok' : ''}">
                                <td>
                                  <button type="button" class="hub-star-btn" data-toggle-star="${esc(r.tenNganhHangGoc)}" ${isReadonly ? 'disabled' : ''}>${r.isStarred ? '⭐' : '☆'}</button>
                                </td>
                                <td class="hub-td-name-cell is-clickable${r.isStarred ? ' is-star' : ''}" data-inspect-subject-idx="${r.idx}" title="Bấm để xem thi đua toàn bộ nhân viên của môn này">
                                  ${hubState.compShowProgress && fillW > 0.2 ? `<span class="hub-td-pc-bar ${barCls}" style="width:${fillW}%"></span>` : ''}
                                  <span class="hub-td-pc-name-inner">
                                    <strong>${r.isStarred ? '★ ' : ''}${esc(r.tenNganhHang)}</strong>
                                    <span class="hub-td-sub-hint">NV &rarr;</span>
                                  </span>
                                </td>
                                <td style="text-align:center"><span class="tag">${esc(r.loaiChiTieu)}</span></td>
                                <td style="text-align:right" class="${!isReadonly ? 'hub-editable-cell' : ''}" data-edit-td-idx="${r.idx}" data-edit-td-field="thucHien">${C.fmtNum(r.thucHien)}</td>
                                <td style="text-align:right" class="${!isReadonly ? 'hub-editable-cell' : ''}" data-edit-td-idx="${r.idx}" data-edit-td-field="target">${C.fmtNum(r.target)}</td>
                                <td style="text-align:right;font-weight:700;color:${r.chenhLech >= 0 ? '#15803d' : '#dc2626'}">${r.chenhLech >= 0 ? `+${C.fmtNum(r.chenhLech)}` : `-${C.fmtNum(r.conThieu)}`}</td>
                                <td style="text-align:center">${C.fmtPct(r.phanTramHT)}</td>
                                ${
                                  hubState.realtime
                                    ? (() => {
                                        if (r.lkThuaThieuSauRT === null || r.lkThuaThieuSauRT === undefined) {
                                          return `<td style="text-align:right" class="muted">—</td>`;
                                        }
                                        const v = r.lkThuaThieuSauRT;
                                        const isOk = v >= -0.005;
                                        const tip = `Lũy kế gốc: ${r.lkChenhLechGoc >= 0 ? '+' : ''}${C.fmtNum(r.lkChenhLechGoc)} | Realtime hôm nay: +${C.fmtNum(r.thucHien)}`;
                                        return `<td style="text-align:right" title="${esc(tip)}"><span class="hub-pill ${isOk ? 'ok' : 'bad'}">${isOk ? `+${C.fmtNum(Math.max(0, v))} ✓` : `-${C.fmtNum(Math.abs(v))}`}</span></td>`;
                                      })()
                                    : `<td style="text-align:right">${C.fmtNum(r.duKien)}</td>
                                       <td style="text-align:center"><span class="hub-pill ${pct >= 100 ? 'ok' : pct >= 85 ? 'warn' : 'bad'}">${C.fmtPct(pct)}</span></td>`
                                }
                              </tr>
                            `;
                          })
                          .join('');
                        return groupRow + itemsHtml;
                      })
                      .join('')
                  : `<tr><td colspan="${colSpan}" class="muted" style="text-align:center;padding:24px">Chưa có dữ liệu môn thi đua.</td></tr>`
              }
            </tbody>
          </table>
        </div>
      </div>
    `;
  }

  /* ==================== 7. TAB NHÂN VIÊN, HỒ SƠ SỨC KHỎE & EVENT ==================== */

  function renderAdminStaffRosterSection(isPC, rosterList) {
    const C = window.DMXHubCore;
    const enabledCmds = C.resolveEnabledStaffBotCommands(hubState.caiDat);
    const totalCmds = C.STAFF_BOT_COMMANDS.length;
    const linkedCount = rosterList.filter((nv) => Boolean(C.normalizeLineAccount(nv.taiKhoanLine))).length;
    const q = String(hubState.rosterSearch || '').trim().toLowerCase();
    const qNorm = C.normalizeKey(q);

    const indexedRoster = rosterList.map((nv, i) => ({ nv, stt: i + 1 }));
    const visibleRoster = !q
      ? indexedRoster
      : indexedRoster.filter(({ nv }) => {
          const rawHay = `${nv.maNV} ${nv.hoTen} ${nv.taiKhoanLine || ''}`.toLowerCase();
          return rawHay.includes(q) || (qNorm && C.normalizeKey(`${nv.maNV} ${nv.hoTen}`).includes(qNorm));
        });

    const cmdSubText = enabledCmds.length
      ? `Đang bật: ${enabledCmds.join(', ')}`
      : 'Đang khóa toàn bộ • Bấm để tick chọn lệnh';

    return `
      <div class="hub-card hub-roster-shell">
        <div class="hub-roster-topbar">
          <div class="hub-roster-title-wrap">
            <h3>Nhân viên (${rosterList.length})</h3>
            <span class="muted">Đã gắn LINE: <b>${linkedCount}/${rosterList.length}</b> • Chỉ Chủ siêu thị (Admin) được quản lý</span>
          </div>
          <div class="hub-roster-actions">
            <button type="button" class="btn btn-ghost btn-sm" id="btn-roster-quick-paste" title="Dán nhanh tin nhắn từ lệnh /layid của Bot (MSNV | LINE_ID) hoặc danh sách MSNV - Họ tên">
              📋 ${isPC ? 'Dán nhanh ID / NV' : 'Dán /layid'}
            </button>
            <button type="button" class="btn btn-ghost btn-sm" id="btn-roster-copy-all" title="Sao chép toàn bộ danh sách (Mã số | Họ tên | LINE_ID)">
              ${ico('copy')} ${isPC ? 'Sao chép DS' : 'Copy'}
            </button>
            <button type="button" class="btn btn-ghost btn-sm" id="btn-roster-load-sample" title="Nạp danh sách nhân viên mẫu siêu thị">
              👥 ${isPC ? 'Nạp NV mẫu' : 'Mẫu'}
            </button>
            <button type="button" class="btn btn-primary btn-sm" id="btn-roster-add-nv">
              ${ico('plus')} Thêm
            </button>
            <button type="button" class="btn btn-sm hub-roster-save-btn" id="btn-roster-save-sync" title="Lưu và đồng bộ ngay danh sách nhân viên & quyền lệnh Bot lên Cloud/VPS">
              Lưu
            </button>
          </div>
        </div>

        <button type="button" class="hub-roster-bot-card" id="btn-roster-bot-perms">
          <div class="hub-roster-bot-main">
            <div class="hub-roster-bot-title">🤖 Quyền lệnh Bot nhân viên (${enabledCmds.length}/${totalCmds})</div>
            <div class="hub-roster-bot-sub">${esc(cmdSubText)}</div>
          </div>
          <span class="hub-roster-chevron" aria-hidden="true">›</span>
        </button>

        <div class="hub-roster-list-head">
          <span>👥 Danh sách nhân viên (${rosterList.length})</span>
          ${
            rosterList.length >= 4 || hubState.rosterSearch
              ? `<input type="search" id="hub-roster-search" class="hub-subj-search hub-roster-search-inp" placeholder="Tìm tên, mã số, ID LINE..." value="${esc(hubState.rosterSearch || '')}" />`
              : ''
          }
        </div>

        <div class="hub-roster-list">
          ${
            !rosterList.length
              ? `<div class="hub-roster-empty">Chưa có nhân viên nào. Hãy bấm <b>+ Thêm</b>, <b>📋 Dán /layid</b> hoặc <b>👥 Nạp NV mẫu</b>.</div>`
              : !visibleRoster.length
              ? `<div class="hub-roster-empty">Không tìm thấy nhân viên khớp từ khóa "${esc(hubState.rosterSearch)}".</div>`
              : visibleRoster
                  .map(({ nv, stt }) => {
                    const lineId = C.normalizeLineAccount(nv.taiKhoanLine);
                    const detailHtml = lineId
                      ? `<div class="hub-roster-item-sub is-linked">Mã số: ${esc(nv.maNV)} • 🤖 LINE: ${esc(lineId)}</div>`
                      : `<div class="hub-roster-item-sub">Mã số: ${esc(nv.maNV)} • Bot VPS: Chưa gắn LINE</div>`;
                    return `
                      <div class="hub-roster-item" data-roster-row="${esc(nv.maNV)}" role="button" tabindex="0">
                        <div class="hub-roster-item-body">
                          <div class="hub-roster-item-name">${stt}. ${esc(nv.hoTen)}</div>
                          ${detailHtml}
                        </div>
                        <div class="hub-roster-item-right">
                          <button type="button" class="hub-roster-icon-btn" data-roster-edit="${esc(nv.maNV)}" title="Sửa nhân viên & ID LINE">${ico('edit')}</button>
                          <button type="button" class="hub-roster-icon-btn is-danger" data-roster-del="${esc(nv.maNV)}" title="Xóa nhân viên">${ico('trash')}</button>
                          <span class="hub-roster-chevron" aria-hidden="true">›</span>
                        </div>
                      </div>
                    `;
                  })
                  .join('')
          }
        </div>
      </div>
    `;
  }

  async function saveAdminRosterAndBotPerms({ nextRoster = null, nextBotCmds = null, successMsg = '✅ Đã lưu danh sách nhân viên & đồng bộ lên Bot!' } = {}) {
    const C = window.DMXHubCore;
    const user = window.state?.user || {};
    const isAdmin = user.role === 'admin' || user.is_super_admin === true;
    if (!isAdmin) {
      toast('Chỉ Chủ siêu thị (Admin) mới được phép thay đổi danh sách nhân viên & lệnh Bot.');
      return false;
    }

    const patch = {};
    if (nextRoster !== null) {
      const sorted = C.normalizeAndSortStaffRoster(nextRoster);
      patch.danhSachNhanVien = sorted.map((nv) =>
        nv.taiKhoanLine
          ? { maNV: nv.maNV, hoTen: nv.hoTen, taiKhoanLine: nv.taiKhoanLine }
          : { maNV: nv.maNV, hoTen: nv.hoTen }
      );
      // Tự lọc bỏ mã nhân viên đã xóa khỏi chiaTargetNganhHang giống ManHinhQuanLyNhanVien.luu trên App iOS
      const curTargets = hubState.caiDat?.chiaTargetNganhHang;
      if (curTargets && typeof curTargets === 'object') {
        const activeSet = new Set(sorted.map((x) => C.normalizeMaNV(x.maNV)));
        const cleaned = {};
        for (const [k, arrMa] of Object.entries(curTargets)) {
          if (Array.isArray(arrMa)) {
            cleaned[k] = arrMa.filter((m) => activeSet.has(C.normalizeMaNV(m)));
          }
        }
        patch.chiaTargetNganhHang = cleaned;
      }
    }

    if (nextBotCmds !== null) {
      const validOrder = C.STAFF_BOT_COMMANDS.map((c) => c.maLenh);
      const picked = new Set((Array.isArray(nextBotCmds) ? nextBotCmds : []).map((x) => String(x || '').trim()));
      patch.lenhBotNhanVienDuocDung = validOrder.filter((m) => picked.has(m));
    }

    return saveDaySections(null, { caiDatPatch: patch, successMsg });
  }

  function openStaffRosterFormModal(editMaNV = '') {
    const C = window.DMXHubCore;
    const roster = C.normalizeAndSortStaffRoster(hubState.caiDat?.danhSachNhanVien || []);
    const normEdit = C.normalizeMaNV(editMaNV);
    const existing = normEdit ? roster.find((x) => C.normalizeMaNV(x.maNV) === normEdit) : null;

    let modal = el('hub-roster-form-modal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'hub-roster-form-modal';
      modal.className = 'modal';
      document.body.appendChild(modal);
    }

    modal.classList.remove('hidden');
    modal.innerHTML = `
      <div class="modal-backdrop" id="hub-roster-form-bg"></div>
      <div class="modal-dialog" style="max-width:460px">
        <div class="modal-head">
          <h3 style="margin:0">${existing ? '✏️ Sửa nhân viên' : '➕ Thêm nhân viên'}</h3>
          <button type="button" class="btn-icon" id="hub-roster-form-x" aria-label="Đóng">✕</button>
        </div>
        <form id="hub-roster-edit-form">
          <div class="modal-body" style="display:grid;gap:12px">
            <p class="muted" style="margin:0;line-height:1.45">
              Ô thứ 3 nhập <b>LINE ID</b> (dạng <code>u...</code>, gõ <code>/myid</code> hoặc <code>/layid</code> trong nhóm LINE để lấy) hoặc đúng <b>Tên hiển thị LINE</b> để Bot OA &amp; Bot VPS chỉ trả số liệu cho đúng nhân viên này.
            </p>
            <div class="field" style="margin:0">
              <label for="roster-inp-ma">Mã số nhân viên (MSNV) *</label>
              <input type="text" id="roster-inp-ma" inputmode="numeric" autocomplete="off" placeholder="VD: 24939 hoặc 00001" value="${esc(existing?.maNV || '')}" required />
            </div>
            <div class="field" style="margin:0">
              <label for="roster-inp-ten">Họ và tên *</label>
              <input type="text" id="roster-inp-ten" autocomplete="off" placeholder="VD: Phan Hoàng Sơn" value="${esc(existing?.hoTen || '')}" required />
            </div>
            <div class="field" style="margin:0">
              <label for="roster-inp-line" style="display:flex;justify-content:space-between;align-items:center">
                <span>🤖 ID LINE (<code>u...</code>) hoặc Tên LINE</span>
                <button type="button" class="hub-inline-link-btn" id="btn-roster-clear-line">Xóa trắng ID</button>
              </label>
              <input type="text" id="roster-inp-line" autocomplete="off" spellcheck="false" placeholder="VD: uddf2b0ff4552969a1453f5209f264a0f" value="${esc(existing?.taiKhoanLine || '')}" />
            </div>
            <div id="roster-form-err" class="hub-roster-err hidden"></div>
          </div>
          <div class="modal-foot" style="display:flex;justify-content:space-between;align-items:center;gap:8px">
            <div>
              ${existing ? `<button type="button" class="btn btn-danger-outline btn-sm" id="btn-roster-modal-del">${ico('trash')} Xóa NV</button>` : ''}
            </div>
            <div style="display:flex;gap:8px">
              <button type="button" class="btn btn-ghost" id="hub-roster-form-cancel">Huỷ</button>
              <button type="submit" class="btn btn-primary" id="hub-roster-form-submit">💾 Lưu</button>
            </div>
          </div>
        </form>
      </div>
    `;

    const close = () => modal.classList.add('hidden');
    modal.querySelector('#hub-roster-form-bg')?.addEventListener('click', close);
    modal.querySelector('#hub-roster-form-x')?.addEventListener('click', close);
    modal.querySelector('#hub-roster-form-cancel')?.addEventListener('click', close);
    modal.querySelector('#btn-roster-clear-line')?.addEventListener('click', () => {
      const inp = modal.querySelector('#roster-inp-line');
      if (inp) {
        inp.value = '';
        inp.focus();
      }
    });

    modal.querySelector('#btn-roster-modal-del')?.addEventListener('click', async () => {
      if (!existing) return;
      if (!confirm(`Xóa nhân viên "${existing.hoTen}" (Mã số: ${existing.maNV}) khỏi danh sách quản lý của siêu thị?`)) return;
      const nextList = roster.filter((x) => C.normalizeMaNV(x.maNV) !== normEdit);
      const ok = await saveAdminRosterAndBotPerms({
        nextRoster: nextList,
        successMsg: `🗑️ Đã xóa nhân viên ${existing.hoTen} (${existing.maNV}).`,
      });
      if (ok) close();
    });

    modal.querySelector('#hub-roster-edit-form')?.addEventListener('submit', async (e) => {
      e.preventDefault();
      const errBox = modal.querySelector('#roster-form-err');
      const showErr = (msg) => {
        if (!errBox) return;
        errBox.textContent = msg;
        errBox.classList.remove('hidden');
      };

      const ma = C.normalizeMaNV(modal.querySelector('#roster-inp-ma')?.value || '');
      const ten = String(modal.querySelector('#roster-inp-ten')?.value || '').trim();
      const lineId = C.normalizeLineAccount(modal.querySelector('#roster-inp-line')?.value || '');

      if (!ma || !ten) {
        showErr('Vui lòng nhập đầy đủ Mã số nhân viên và Họ tên.');
        return;
      }

      if (lineId) {
        const dup = C.findDuplicateLineAccount(roster, lineId, existing ? existing.maNV : ma);
        if (dup && C.normalizeMaNV(dup.staff.maNV) !== ma) {
          showErr(
            `⚠️ Trùng tài khoản Bot LINE: ID/Tên LINE "${dup.conflictToken}" đang được gắn cho ${dup.staff.hoTen} (${dup.staff.maNV}). Mỗi nhân viên cần 1 ID LINE riêng để Bot không nhầm số liệu.`
          );
          return;
        }
      }

      let nextList = [...roster];
      if (existing && normEdit !== ma) {
        nextList = nextList.filter((x) => C.normalizeMaNV(x.maNV) !== normEdit);
      }
      const existIdx = nextList.findIndex((x) => C.normalizeMaNV(x.maNV) === ma);
      const record = { maNV: ma, hoTen: ten, taiKhoanLine: lineId };
      if (existIdx >= 0) {
        nextList[existIdx] = record;
      } else {
        nextList.push(record);
      }

      const btn = modal.querySelector('#hub-roster-form-submit');
      if (btn) btn.disabled = true;
      const ok = await saveAdminRosterAndBotPerms({
        nextRoster: nextList,
        successMsg: existing
          ? `✅ Đã cập nhật ${ten} (${ma})${lineId ? ' kèm ID LINE' : ''}!`
          : `✅ Đã thêm nhân viên ${ten} (${ma})!`,
      });
      if (btn) btn.disabled = false;
      if (ok) close();
    });

    setTimeout(() => {
      const targetInp = existing ? modal.querySelector('#roster-inp-line') : modal.querySelector('#roster-inp-ma');
      targetInp?.focus();
    }, 30);
  }

  function openStaffQuickPasteModal() {
    const C = window.DMXHubCore;
    const roster = C.normalizeAndSortStaffRoster(hubState.caiDat?.danhSachNhanVien || []);

    let modal = el('hub-roster-paste-modal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'hub-roster-paste-modal';
      modal.className = 'modal';
      document.body.appendChild(modal);
    }

    modal.classList.remove('hidden');
    modal.innerHTML = `
      <div class="modal-backdrop" id="hub-roster-paste-bg"></div>
      <div class="modal-dialog" style="max-width:540px">
        <div class="modal-head">
          <h3 style="margin:0">📋 Dán nhanh ID LINE / Nhân viên</h3>
          <button type="button" class="btn-icon" id="hub-roster-paste-x" aria-label="Đóng">✕</button>
        </div>
        <div class="modal-body" style="display:grid;gap:10px">
          <p class="muted" style="margin:0;line-height:1.45">
            Dán nguyên tin nhắn từ lệnh <code>/layid</code> của Bot OA/VPS (dạng <code>MSNV | LINE_ID</code>) để tự động khớp mã số và điền ID LINE hàng loạt, hoặc dán <code>MSNV - Họ tên</code> / <code>MSNV | Họ tên | LINE_ID</code> để thêm mới.
          </p>
          <div style="display:flex;justify-content:flex-end">
            <button type="button" class="btn btn-ghost btn-sm" id="btn-roster-read-clip">📋 Dán từ Clipboard</button>
          </div>
          <textarea id="roster-paste-area" class="hub-report-textarea" rows="8" placeholder="24939 | uddf2b0ff4552969a1453f5209f264a0f&#10;65255 | u89ab12cd34ef5678901234567890abcd&#10;hoặc:&#10;24939 - Phan Hoàng Sơn"></textarea>
          <label style="display:flex;align-items:center;gap:8px;font-size:0.86rem;cursor:pointer">
            <input type="checkbox" id="roster-paste-autocreate" />
            <span>Tự thêm mới nhân viên nếu mã số trong <code>/layid</code> chưa có sẵn trong danh sách</span>
          </label>
          <div id="roster-paste-result" class="hub-roster-paste-res hidden"></div>
        </div>
        <div class="modal-foot">
          <button type="button" class="btn btn-ghost" id="hub-roster-paste-cancel">Đóng</button>
          <button type="button" class="btn btn-primary" id="btn-roster-paste-apply">⚡ Khớp &amp; Lưu đồng bộ</button>
        </div>
      </div>
    `;

    const close = () => modal.classList.add('hidden');
    modal.querySelector('#hub-roster-paste-bg')?.addEventListener('click', close);
    modal.querySelector('#hub-roster-paste-x')?.addEventListener('click', close);
    modal.querySelector('#hub-roster-paste-cancel')?.addEventListener('click', close);

    modal.querySelector('#btn-roster-read-clip')?.addEventListener('click', async () => {
      try {
        const clip = await navigator.clipboard.readText();
        const area = modal.querySelector('#roster-paste-area');
        if (area && clip) {
          area.value = clip;
          area.focus();
        } else {
          toast('Clipboard đang trống.');
        }
      } catch {
        toast('Trình duyệt chặn đọc tự động — hãy bấm giữ / nhấn Ctrl+V vào ô văn bản.');
      }
    });

    modal.querySelector('#btn-roster-paste-apply')?.addEventListener('click', async () => {
      const raw = modal.querySelector('#roster-paste-area')?.value || '';
      const autoCreate = Boolean(modal.querySelector('#roster-paste-autocreate')?.checked);
      const resBox = modal.querySelector('#roster-paste-result');

      const parsed = C.parseQuickPasteStaffAndLineIds(raw, roster, { autoCreateUnmatchedIds: autoCreate });
      if (!parsed.changed && !parsed.maKhongKhop.length) {
        if (resBox) {
          resBox.className = 'hub-roster-err';
          resBox.textContent = 'Không nhận diện được dòng MSNV | LINE_ID hoặc MSNV - Họ tên hợp lệ nào.';
          resBox.classList.remove('hidden');
        }
        return;
      }

      // Kiểm tra trùng ID LINE trước khi lưu lên D1
      const seenLine = new Map();
      for (const nv of parsed.roster) {
        if (!nv.taiKhoanLine) continue;
        for (const tk of nv.taiKhoanLine.split(',').map((t) => t.trim().toLowerCase()).filter(Boolean)) {
          const prev = seenLine.get(tk);
          if (prev && prev.maNV !== nv.maNV) {
            if (resBox) {
              resBox.className = 'hub-roster-err';
              resBox.textContent = `⚠️ Trùng ID LINE "${tk}" giữa ${prev.hoTen} (${prev.maNV}) và ${nv.hoTen} (${nv.maNV}). Vui lòng kiểm tra lại.`;
              resBox.classList.remove('hidden');
            }
            return;
          }
          seenLine.set(tk, nv);
        }
      }

      const btn = modal.querySelector('#btn-roster-paste-apply');
      if (btn) btn.disabled = true;
      const ok = await saveAdminRosterAndBotPerms({
        nextRoster: parsed.roster,
        successMsg: `✅ Đã khớp LINE ID cho ${parsed.soDaDienId} NV${parsed.soThemHoacCapNhat ? `, thêm/cập nhật ${parsed.soThemHoacCapNhat} NV` : ''}!`,
      });
      if (btn) btn.disabled = false;
      if (!ok) return;

      const summaryLines = [];
      if (parsed.soDaDienId > 0) summaryLines.push(`✅ Đã tự động khớp mã số và điền LINE ID cho ${parsed.soDaDienId} nhân viên.`);
      if (parsed.soThemHoacCapNhat > 0) summaryLines.push(`👥 Đã thêm / cập nhật ${parsed.soThemHoacCapNhat} nhân viên.`);
      if (parsed.maKhongKhop.length > 0) {
        summaryLines.push(
          `⚠️ Bỏ qua ${parsed.maKhongKhop.length} mã chưa có trong danh sách: ${parsed.maKhongKhop.join(', ')} (tick ô "Tự thêm mới" nếu muốn thêm luôn).`
        );
      }
      if (parsed.maKhongKhop.length > 0 && resBox) {
        resBox.className = 'hub-roster-paste-res';
        resBox.innerHTML = summaryLines.map((l) => `<div>${esc(l)}</div>`).join('');
        resBox.classList.remove('hidden');
      } else {
        close();
      }
    });
  }

  function openStaffBotPermissionsModal() {
    const C = window.DMXHubCore;
    let activeSet = new Set(C.resolveEnabledStaffBotCommands(hubState.caiDat));

    let modal = el('hub-roster-botcmd-modal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'hub-roster-botcmd-modal';
      modal.className = 'modal';
      document.body.appendChild(modal);
    }

    const renderModalContent = () => {
      const total = C.STAFF_BOT_COMMANDS.length;
      modal.innerHTML = `
        <div class="modal-backdrop" id="hub-botcmd-bg"></div>
        <div class="modal-dialog" style="max-width:500px">
          <div class="modal-head" style="display:flex;justify-content:space-between;align-items:center;gap:8px">
            <button type="button" class="btn btn-ghost btn-sm" id="btn-botcmd-default">Mặc định</button>
            <h3 style="margin:0;font-size:1rem">Lệnh Bot NV (${activeSet.size}/${total})</h3>
            <button type="button" class="btn btn-primary btn-sm" id="btn-botcmd-done">Xong</button>
          </div>
          <div class="modal-body" style="display:grid;gap:10px">
            <div style="display:flex;gap:8px;justify-content:flex-end">
              <button type="button" class="hub-inline-link-btn" id="btn-botcmd-all">Bật tất cả (${total}/${total})</button>
              <span class="muted">•</span>
              <button type="button" class="hub-inline-link-btn" id="btn-botcmd-none">Khóa tất cả (0/${total})</button>
            </div>
            <div class="hub-botcmd-list">
              ${C.STAFF_BOT_COMMANDS.map((item) => {
                const checked = activeSet.has(item.maLenh);
                return `
                  <button type="button" class="hub-botcmd-row${checked ? ' is-on' : ''}" data-toggle-botcmd="${esc(item.maLenh)}">
                    <div class="hub-botcmd-txt">
                      <div class="hub-botcmd-title">${esc(item.tenHienThi)}</div>
                      <div class="hub-botcmd-desc">${esc(item.moTa)}</div>
                    </div>
                    <span class="hub-botcmd-check" aria-hidden="true">${checked ? '✓' : ''}</span>
                  </button>
                `;
              }).join('')}
            </div>
            <p class="muted" style="margin:2px 0 0;font-size:0.8rem;line-height:1.45">
              Bot OA &amp; Bot VPS chỉ trả lời các lệnh được tick chọn. Mọi lệnh khác sẽ báo không có quyền; nhắn nội dung không phải lệnh sẽ báo câu lệnh sai kèm gợi ý.
            </p>
          </div>
        </div>
      `;

      const close = () => modal.classList.add('hidden');
      modal.querySelector('#hub-botcmd-bg')?.addEventListener('click', close);
      modal.querySelector('#btn-botcmd-default')?.addEventListener('click', () => {
        activeSet = new Set(C.DEFAULT_STAFF_BOT_COMMANDS);
        renderModalContent();
      });
      modal.querySelector('#btn-botcmd-all')?.addEventListener('click', () => {
        activeSet = new Set(C.STAFF_BOT_COMMANDS.map((x) => x.maLenh));
        renderModalContent();
      });
      modal.querySelector('#btn-botcmd-none')?.addEventListener('click', () => {
        activeSet = new Set();
        renderModalContent();
      });
      modal.querySelectorAll('[data-toggle-botcmd]').forEach((row) => {
        row.addEventListener('click', () => {
          const code = row.dataset.toggleBotcmd;
          if (activeSet.has(code)) activeSet.delete(code);
          else activeSet.add(code);
          renderModalContent();
        });
      });
      modal.querySelector('#btn-botcmd-done')?.addEventListener('click', async () => {
        const btn = modal.querySelector('#btn-botcmd-done');
        if (btn) btn.disabled = true;
        const ok = await saveAdminRosterAndBotPerms({
          nextBotCmds: [...activeSet],
          successMsg: `🤖 Đã lưu Quyền lệnh Bot nhân viên (${activeSet.size}/${total} lệnh)!`,
        });
        if (btn) btn.disabled = false;
        if (ok) close();
      });
    };

    modal.classList.remove('hidden');
    renderModalContent();
  }

  function renderStaffHealthEventTab(isPC, isReadonly) {
    const C = window.DMXHubCore;
    const user = window.state?.user || {};
    const isAdmin = user.role === 'admin' || user.is_super_admin === true;
    const rosterList = C.normalizeAndSortStaffRoster(hubState.caiDat?.danhSachNhanVien || []);

    if (hubState.staffSubTab === 'roster' && (!isAdmin || isReadonly)) {
      hubState.staffSubTab = 'ranking';
    }

    const subNav = `
      <div class="hub-pill-tabs">
        <button type="button" class="hub-pill-tab${hubState.staffSubTab === 'ranking' ? ' active' : ''}" data-staff-sub="ranking">${ico('trophy')} ${isPC ? 'Bảng Xếp Hạng NV' : 'BXH NV'}</button>
        ${!isReadonly ? `<button type="button" class="hub-pill-tab${hubState.staffSubTab === 'health' ? ' active' : ''}" data-staff-sub="health">${ico('heart')} ${isPC ? 'Sức Khỏe Đội Ngũ' : 'Sức Khỏe'}</button>` : ''}
        ${!isReadonly ? `<button type="button" class="hub-pill-tab${hubState.staffSubTab === 'event' ? ' active' : ''}" data-staff-sub="event">${ico('target')} ${isPC ? 'Event Nhân Viên' : 'Event'}</button>` : ''}
        ${isAdmin && !isReadonly ? `<button type="button" class="hub-pill-tab${hubState.staffSubTab === 'roster' ? ' active' : ''}" data-staff-sub="roster">${ico('users')} ${isPC ? `Quản lý NV & LINE (${rosterList.length})` : `NV & LINE (${rosterList.length})`}</button>` : ''}
      </div>
    `;

    if (hubState.staffSubTab === 'roster' && isAdmin && !isReadonly) {
      return `
        ${subNav}
        ${renderAdminStaffRosterSection(isPC, rosterList)}
      `;
    }

    if (hubState.staffSubTab === 'health' && !isReadonly) {
      const hl = C.computeTeamHealthReport(hubState.monthDays, hubState.ngay, hubState.duLieu, hubState.caiDat);
      return `
        ${subNav}
        <div class="hub-kpi-grid">
          <div class="hub-kpi-card"><span class="hub-kpi-lbl">NHÂN SỰ KHỎE (≥95%)</span><strong class="hub-kpi-val hub-good">${hl.khoeCount} NV</strong></div>
          <div class="hub-kpi-card"><span class="hub-kpi-lbl">TRUNG BÌNH (75–94%)</span><strong class="hub-kpi-val hub-warn">${hl.tbCount} NV</strong></div>
          <div class="hub-kpi-card"><span class="hub-kpi-lbl">CẦN BỨT TỐC (&lt;75%)</span><strong class="hub-kpi-val hub-bad">${hl.yeuCount} NV</strong></div>
          <div class="hub-kpi-card"><span class="hub-kpi-lbl">ĐIỂM TB TOÀN ĐỘI</span><strong class="hub-kpi-val">${C.fmtPct(hl.tbDiemDoiNgu)}</strong></div>
        </div>
        ${
          hl.weakAlerts.length
            ? `
              <div class="hub-alert-card">
                <strong>⚠️ Phát hiện nhân sự có điểm sức khỏe thấp / yếu nhiều ngày liên tiếp cần kèm cặp:</strong>
                <div class="hub-weak-chips">
                  ${hl.weakAlerts
                    .map(
                      (w) =>
                        `<span class="hub-weak-chip" data-inspect-nv="${esc(w.maNV)}">${esc(w.hoTen)} (${C.fmtPct(w.diemSucKhoe)} • ${w.soNgayYeuLienTiep} ngày)</span>`
                    )
                    .join('')}
                </div>
              </div>
            `
            : ''
        }
        <div class="hub-card">
          <h3>❤️ Biểu đồ Sức khỏe Toàn đội ngũ (Bấm vào nhân viên để xem &amp; chấm điểm 8 cột từng môn)</h3>
          <div class="hub-mobile-card-list">
            ${hl.rows
              .map((nv) => {
                const cls = nv.isTop ? `hub-tr-top${Math.min(nv.hang, 3)}` : nv.isBottom ? `hub-tr-bot${Math.min(nv.fromBottom + 1, 3)}` : '';
                const barW = Math.min(100, Math.max(4, nv.diemSucKhoe));
                return `
                  <div class="hub-m-card ${cls}" data-inspect-nv="${esc(nv.maNV)}" style="cursor:pointer">
                    <div class="hub-m-card-top">
                      <span><b>#${nv.hang}</b> ${esc(nv.hoTen)} <small class="muted">(id: ${esc(nv.maNV)})</small> ${
                        nv.isTop ? `<span class="hub-rank-pill top">TOP ${nv.hang}</span>` : nv.isBottom ? `<span class="hub-rank-pill bot">BOTTOM</span>` : ''
                      }</span>
                      <b>${C.fmtPct(nv.diemSucKhoe)} · ${nv.soMonDat}/${nv.tongMonGiao} môn</b>
                    </div>
                    <div class="hub-m-bar"><div style="width:${barW}%" class="${nv.diemSucKhoe >= 95 ? 'ok' : nv.diemSucKhoe >= 75 ? 'warn' : 'bad'}"></div></div>
                    <div class="hub-m-meta">
                      <span>DT QĐ: <b>${C.fmtNum(nv.dtQD)} tr</b> ${nv.phanTramHTDT !== null ? `(${C.fmtPct(nv.phanTramHTDT)})` : ''} · % Thi đua TB: <b>${C.fmtPct(nv.phanTramHTTB)}</b></span>
                      <button type="button" class="hub-nv-sk-btn" data-export-nv-sk="${esc(nv.maNV)}" title="Tải ảnh Sức khỏe chi tiết của ${esc(nv.hoTen)}">${ico('download')} Tải ảnh SK</button>
                    </div>
                  </div>
                `;
              })
              .join('')}
          </div>
        </div>
      `;
    }

    if (hubState.staffSubTab === 'event' && !isReadonly) {
      const events = Array.isArray(hubState.caiDat?.danhSachEventNhanVien) ? hubState.caiDat.danhSachEventNhanVien : [];
      const curId = hubState.caiDat?.idEventNhanVienDangChon || events[0]?.id || '';
      const activeEv = events.find((e) => e.id === curId) || events[0] || null;
      const evReport = activeEv ? C.computeEventRanking(activeEv, hubState.monthDays, hubState.caiDat, hubState.ngay) : null;

      return `
        ${subNav}
        <div class="hub-card hub-event-card">
          <div class="hub-card-head">
            <div style="min-width:0;flex:1">
              <h3>🎯 Event Nhân Viên</h3>
              <span class="muted">Cộng dồn DT Realtime theo khoảng ngày Event</span>
            </div>
            <div class="hub-btn-row hub-event-controls">
              ${
                events.length
                  ? `<select id="hub-event-select" class="hub-select hub-event-select">
                      ${events.map((e) => `<option value="${esc(e.id)}"${e.id === activeEv?.id ? ' selected' : ''}>${esc(e.tenEvent)} (${esc(e.ngayBatDau)} → ${esc(e.ngayKetThuc)})</option>`).join('')}
                     </select>`
                  : ''
              }
              <button type="button" class="btn btn-primary btn-sm" id="btn-hub-create-event">+ Tạo Event</button>
              ${activeEv ? `<button type="button" class="btn btn-danger-outline btn-sm" id="btn-hub-del-event">Xóa</button>` : ''}
            </div>
          </div>
          ${
            evReport
              ? `
                <div class="hub-summary-strip">
                  Target: <b>${C.fmtNum(evReport.tongTarget)} tr</b> · DT Event: <b>${C.fmtNum(evReport.tongDT)} tr (${C.fmtPct(evReport.phanTramTong)})</b> · Đạt: <b>${evReport.soDat}/${evReport.rows.length} NV</b> · ${evReport.soNgayConLai > 0 ? `Còn ${evReport.soNgayConLai} ngày` : 'Đã kết thúc'}
                </div>
                ${
                  !isPC
                    ? `
                      <div class="app-nv-board hub-event-mobile-board">
                        <div class="app-nv-thead hub-event-m-head">
                          <div class="app-nv-c-rank">#</div>
                          <div class="app-nv-c-name">Nhân viên</div>
                          <div class="app-nv-c-dt">DT / Target</div>
                          <div class="app-nv-c-td">% HT</div>
                        </div>
                        ${evReport.rows
                          .map((r) => {
                            const cls = r.isTop ? 'hub-tr-top1' : r.isBottom ? 'hub-tr-bot1' : '';
                            const subNeed =
                              r.conThieu <= 0.01
                                ? '<span class="app-td-ok">Đã đạt ✓</span>'
                                : evReport.soNgayConLai > 0
                                ? `Cần ${C.fmtNum(r.canMoiNgay)} tr/ng`
                                : `Thiếu ${C.fmtNum(r.conThieu)} tr`;
                            return `
                              <div class="app-nv-row hub-event-m-row ${cls}" data-inspect-nv="${esc(r.maNV)}">
                                <div class="app-nv-c-rank"><b>${esc(r.medalText)}</b></div>
                                <div class="app-nv-c-name">
                                  <div class="app-nv-name-txt">${esc(r.hoTen)}</div>
                                  <div class="app-nv-sub-txt">id: ${esc(r.maNV)} · ${subNeed}</div>
                                </div>
                                <div class="app-nv-c-dt">
                                  <div class="app-nv-dt-top"><b style="color:var(--success)">${C.fmtNum(r.tongDT)}</b></div>
                                  <div class="app-nv-sub-txt">/ ${C.fmtNum(r.target)} tr</div>
                                </div>
                                <div class="app-nv-c-td">
                                  <span class="hub-pill ${r.phanTramHT >= 100 ? 'ok' : r.phanTramHT >= 80 ? 'warn' : 'bad'}">${C.fmtPct(r.phanTramHT, 1)}</span>
                                </div>
                              </div>
                            `;
                          })
                          .join('')}
                      </div>
                    `
                    : `
                      <div class="table-wrap hub-staff-table-wrap no-top-scroll">
                        <table class="data-table hub-dense-table hub-staff-table">
                          <thead>
                            <tr>
                              <th class="hub-col-sticky-rank" style="text-align:center">Hạng</th>
                              <th class="hub-col-sticky-nv">Nhân viên</th>
                              <th style="text-align:right">DT Event</th>
                              <th style="text-align:right">Target NV</th>
                              <th style="text-align:center">% HT</th>
                              <th style="text-align:right">Cần chạy/ngày</th>
                            </tr>
                          </thead>
                          <tbody>
                            ${evReport.rows
                              .map(
                                (r) => `
                                  <tr class="${r.isTop ? 'hub-tr-top1' : r.isBottom ? 'hub-tr-bot1' : ''}">
                                    <td class="hub-col-sticky-rank" style="text-align:center"><b>${esc(r.medalText)}</b></td>
                                    <td class="hub-col-sticky-nv"><strong class="hub-link-nv" data-inspect-nv="${esc(r.maNV)}">${esc(r.hoTen)}</strong> <small class="muted">(${esc(r.maNV)})</small></td>
                                    <td style="text-align:right;font-weight:700;color:var(--success)">${C.fmtNum(r.tongDT)} tr</td>
                                    <td style="text-align:right">${C.fmtNum(r.target)} tr</td>
                                    <td style="text-align:center"><span class="hub-pill ${r.phanTramHT >= 100 ? 'ok' : r.phanTramHT >= 80 ? 'warn' : 'bad'}">${C.fmtPct(r.phanTramHT)}</span></td>
                                    <td style="text-align:right">${r.conThieu <= 0.01 ? '✅ Đạt' : evReport.soNgayConLai > 0 ? `${C.fmtNum(r.canMoiNgay)} tr/ng` : `Thiếu ${C.fmtNum(r.conThieu)}`}</td>
                                  </tr>
                                `
                              )
                              .join('')}
                          </tbody>
                        </table>
                      </div>
                    `
                }
              `
              : '<div class="empty-state">Chưa có đợt Event nào. Bấm "+ Tạo Event" để theo dõi thi đua ngắn ngày.</div>'
          }
        </div>
      `;
    }

    const rk = C.computeEmployeeRanking(hubState.duLieu, hubState.caiDat, {
      realtime: hubState.realtime,
      sortBy: hubState.staffSort,
    });

    const quotaNote =
      rk.quota.topCount > 0 && rk.quota.bottomCount > 0
        ? `Đánh dấu tự co giãn: ${rk.quota.topCount} TOP dẫn đầu & ${rk.quota.bottomCount} BOTTOM cuối bảng`
        : 'Bảng xếp hạng nhân viên';

    const hideGioHT = !hubState.realtime && hubState.staffCompactMode && Math.abs(rk.tongGioHT || 0) < 0.001;
    const hideDtVay = hubState.staffCompactMode && Math.abs(rk.tongVay || 0) < 0.001;
    const hiddenZeroCount = (hideGioHT ? 1 : 0) + (hideDtVay ? 1 : 0);
    const hasZeroColsToToggle = (!hubState.realtime && Math.abs(rk.tongGioHT || 0) < 0.001) || Math.abs(rk.tongVay || 0) < 0.001;

    const headHtml = `
      <div class="hub-card-head">
        <div>
          <h3>Bảng Xếp Hạng Nhân Viên — ${hubState.realtime ? 'Realtime' : 'Lũy kế'} (${rk.totalStaff} NV)</h3>
          <span class="muted">Target DT/NV: <b>${rk.targetMoiNV > 0 ? `${C.fmtNum(rk.targetMoiNV)} tr` : '--'}</b>  •  ${esc(quotaNote)}</span>
        </div>
        <div class="hub-btn-row">
          ${
            isPC && hasZeroColsToToggle
              ? `<button type="button" class="btn btn-sm hub-toggle-btn${hubState.staffCompactMode ? ' is-active' : ''}" id="btn-hub-staff-compact" title="Ẩn/hiện các cột đang bằng 0 (Giờ hỗ trợ, DT Vay)">${ico('sliders')} ${hubState.staffCompactMode ? `Gọn (ẩn ${hiddenZeroCount} cột 0)` : 'Đầy đủ'}</button>`
              : ''
          }
          <select id="hub-staff-sort" class="hub-select">
            <option value="dt_desc"${hubState.staffSort === 'dt_desc' ? ' selected' : ''}>DT QĐ Cao → Thấp</option>
            <option value="pttb_desc"${hubState.staffSort === 'pttb_desc' ? ' selected' : ''}>% HT Thi đua TB</option>
            <option value="mon_desc"${hubState.staffSort === 'mon_desc' ? ' selected' : ''}>Số môn hoàn thành</option>
            <option value="gio_desc"${hubState.staffSort === 'gio_desc' ? ' selected' : ''}>Giờ công tại ST</option>
            <option value="name_az"${hubState.staffSort === 'name_az' ? ' selected' : ''}>Tên A → Z</option>
          </select>
          ${!isReadonly ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-add-nv-row" title="Nhập số doanh thu ngày cho 1 NV">${ico('plus')} Nhập DT</button>` : ''}
          ${isAdmin && !isReadonly ? `<button type="button" class="btn btn-primary btn-sm" id="btn-hub-goto-roster" title="Thêm/xóa nhân viên, nhập LINE ID và bật/tắt lệnh Bot">🤖 NV &amp; LINE (${rosterList.length})</button>` : ''}
        </div>
      </div>
      <div class="hub-summary-strip">
        Tổng DT QĐ: <b>${C.fmtNum(rk.tongDTQD)} tr</b>  •  Tổng SL: <b>${C.fmtNum(rk.tongSL, 0)}</b>  •  Giờ công ST: <b>${C.fmtNum(rk.tongGioST)}h</b> (+${C.fmtNum(rk.tongGioHT)}h HT)  •  % HT TB: <b>${C.fmtPct(rk.tbHT)}</b>
      </div>
    `;

    // Trên PWA Di động: Bảng xếp hạng nhân viên giống hệt App iOS (header vàng, sticker TOP/BOT, chạm mở chi tiết)
    if (!isPC) {
      return `
        ${subNav}
        <div class="hub-card" style="padding:10px">
          ${headHtml}
          <div class="app-nv-board">
            <div class="app-nv-thead">
              <div class="app-nv-c-rank">#</div>
              <div class="app-nv-c-name">Nhân viên</div>
              <div class="app-nv-c-dt">DT QĐ</div>
              <div class="app-nv-c-td">${hubState.realtime ? 'SL / %HT' : 'Thi đua TB'}</div>
            </div>
            ${
              rk.rows.length
                ? rk.rows
                    .map((nv) => {
                      const cls = nv.isTop ? `hub-tr-top${Math.min(nv.hang, 3)}` : nv.isBottom ? `hub-tr-bot${Math.min(nv.fromBottom + 1, 3)}` : '';
                      const dtBadge = nv.badgeDT
                        ? `<span class="hub-rank-pill ${nv.badgeDT.isTop ? 'top' : 'bot'}">${esc(nv.badgeDT.text)}</span>`
                        : '';
                      const tbBadge = !hubState.realtime && nv.badgeTB
                        ? `<span class="hub-rank-pill ${nv.badgeTB.isTop ? 'top' : 'bot'}">${esc(nv.badgeTB.text)}</span>`
                        : '';
                      const htDtCls = (nv.phanTramHTDT || 0) >= 100 ? 'is-ok' : (nv.phanTramHTDT || 0) >= 80 ? 'is-warn' : 'is-bad';
                      return `
                        <div class="app-nv-row ${cls}" data-inspect-nv="${esc(nv.maNV)}">
                          <div class="app-nv-c-rank"><b>${esc(nv.medalText)}</b></div>
                          <div class="app-nv-c-name">
                            <div class="app-nv-name-txt">${esc(nv.hoTen)}</div>
                            <div class="app-nv-sub-txt">id: ${esc(nv.maNV)} · ${C.fmtPct(nv.phanTramTiTrong)}</div>
                          </div>
                          <div class="app-nv-c-dt">
                            <div class="app-nv-dt-top">${dtBadge}<b>${C.fmtNum(nv.dtQD)}</b></div>
                            <div class="app-nv-sub-txt ${htDtCls}">${nv.phanTramHTDT !== null ? C.fmtPct(nv.phanTramHTDT) : '--'}</div>
                          </div>
                          <div class="app-nv-c-td">
                            ${
                              hubState.realtime
                                ? `<div class="app-nv-td-top"><b>${C.fmtNum(nv.soLuong, 0)}</b> đơn</div>
                                   <div class="app-nv-sub-txt">${C.fmtPct(nv.phanTramTiTrong)}</div>`
                                : `<div class="app-nv-td-top">${tbBadge}<b>${C.fmtPct(nv.phanTramHTTB)}</b></div>
                                   <div class="app-nv-sub-txt">${nv.soMonDat}/${nv.tongMonGiao} môn</div>`
                            }
                            <button type="button" class="hub-pwa-sk-mini-btn" data-export-nv-sk="${esc(nv.maNV)}" title="Tải ảnh SK của ${esc(nv.hoTen)}">Ảnh SK</button>
                          </div>
                        </div>
                      `;
                    })
                    .join('')
                : '<div class="empty-state">Chưa có dữ liệu nhân viên.</div>'
            }
          </div>
        </div>
      `;
    }

    // Trên PC Màn hình lớn: cố định 2 cột đầu (HẠNG + NHÂN VIÊN), bỏ cuộn dọc lồng nhau, hỗ trợ chế độ Gọn/Đầy đủ & nút Tải ảnh SK từng NV
    const totalColsPC = hubState.realtime ? (hideDtVay ? 7 : 8) : (12 - (hideGioHT ? 1 : 0) - (hideDtVay ? 1 : 0));
    return `
      ${subNav}
      <div class="hub-card">
        ${headHtml}
        <div class="table-wrap hub-staff-table-wrap no-top-scroll">
          <table class="data-table hub-dense-table hub-staff-table">
            <thead>
              ${
                hubState.realtime
                  ? `<tr>
                      <th class="hub-col-sticky-rank" style="text-align:center">HẠNG</th>
                      <th class="hub-col-sticky-nv">NHÂN VIÊN</th>
                      <th style="text-align:right">SỐ LƯỢNG</th>
                      <th style="text-align:right">DOANH THU QĐ</th>
                      <th style="text-align:center">% HT DOANH THU</th>
                      ${!hideDtVay ? '<th style="text-align:right">DT QĐ VAY</th>' : ''}
                      <th style="text-align:right">% TỈ TRỌNG</th>
                      <th style="text-align:center">ẢNH SK</th>
                    </tr>`
                  : `<tr>
                      <th class="hub-col-sticky-rank" style="text-align:center">HẠNG</th>
                      <th class="hub-col-sticky-nv">NHÂN VIÊN</th>
                      <th style="text-align:right">% TỈ TRỌNG</th>
                      <th style="text-align:right">DOANH THU QĐ</th>
                      <th style="text-align:center">% HT DT</th>
                      <th style="text-align:right">% HT THI ĐUA TB</th>
                      <th style="text-align:right">SỐ LƯỢNG</th>
                      <th style="text-align:center">SỐ MÔN ĐẠT</th>
                      <th style="text-align:right">GIỜ CÔNG ST</th>
                      ${!hideGioHT ? '<th style="text-align:right">GIỜ HỖ TRỢ</th>' : ''}
                      ${!hideDtVay ? '<th style="text-align:right">DT VAY</th>' : ''}
                      <th style="text-align:center">ẢNH SK</th>
                    </tr>`
              }
            </thead>
            <tbody>
              ${
                rk.rows.length
                  ? rk.rows
                      .map((nv) => {
                        const rowCls = nv.isTop
                          ? `hub-tr-top${Math.min(nv.hang, 3)}`
                          : nv.isBottom
                          ? `hub-tr-bot${Math.min(nv.fromBottom + 1, 3)}`
                          : '';
                        const dtCell = `
                          ${nv.badgeDT ? `<span class="hub-rank-pill ${nv.badgeDT.isTop ? 'top' : 'bot'}">${esc(nv.badgeDT.text)}</span>` : ''}
                          <b style="color:var(--success)">${C.fmtNum(nv.dtQD)}</b>
                        `;
                        const pctPill =
                          nv.phanTramHTDT !== null
                            ? `<span class="hub-pill ${nv.phanTramHTDT >= 100 ? 'ok' : nv.phanTramHTDT >= 80 ? 'warn' : 'bad'}">${C.fmtPct(nv.phanTramHTDT)}</span>`
                            : '--';
                        const skBtnHtml = `<button type="button" class="hub-nv-sk-btn" data-export-nv-sk="${esc(nv.maNV)}" title="Tải ảnh Hồ sơ Sức khỏe của ${esc(nv.hoTen)}">${ico('download')} Tải SK</button>`;

                        if (hubState.realtime) {
                          return `
                            <tr class="${rowCls}">
                              <td class="hub-col-sticky-rank" style="text-align:center"><b>${esc(nv.medalText)}</b></td>
                              <td class="hub-col-sticky-nv">
                                <strong class="hub-link-nv" data-inspect-nv="${esc(nv.maNV)}">${esc(nv.hoTen)}</strong>
                                <div class="muted" style="font-size:0.76rem">id: ${esc(nv.maNV)}</div>
                              </td>
                              <td style="text-align:right" class="${!isReadonly ? 'hub-editable-cell' : ''}" data-edit-nv="${esc(nv.maNV)}" data-nv-field="soLuong">${C.fmtNum(nv.soLuong, 0)}</td>
                              <td style="text-align:right" class="${!isReadonly ? 'hub-editable-cell' : ''}" data-edit-nv="${esc(nv.maNV)}" data-nv-field="doanhThuQD">${dtCell}</td>
                              <td style="text-align:center">${pctPill}</td>
                              ${!hideDtVay ? `<td style="text-align:right">${C.fmtNum(nv.dtVay)}</td>` : ''}
                              <td style="text-align:right">${C.fmtPct(nv.phanTramTiTrong)}</td>
                              <td style="text-align:center">${skBtnHtml}</td>
                            </tr>
                          `;
                        }

                        return `
                          <tr class="${rowCls}">
                            <td class="hub-col-sticky-rank" style="text-align:center"><b>${esc(nv.medalText)}</b></td>
                            <td class="hub-col-sticky-nv">
                              <strong class="hub-link-nv" data-inspect-nv="${esc(nv.maNV)}">${esc(nv.hoTen)}</strong>
                              <div class="muted" style="font-size:0.76rem">id: ${esc(nv.maNV)}</div>
                            </td>
                            <td style="text-align:right">${C.fmtPct(nv.phanTramTiTrong)}</td>
                            <td style="text-align:right" class="${!isReadonly ? 'hub-editable-cell' : ''}" data-edit-nv="${esc(nv.maNV)}" data-nv-field="doanhThuQD">${dtCell}</td>
                            <td style="text-align:center">${pctPill}</td>
                            <td style="text-align:right">
                              ${nv.badgePTTB ? `<span class="hub-rank-pill ${nv.badgePTTB.isTop ? 'top' : 'bot'}">${esc(nv.badgePTTB.text)}</span>` : ''}
                              <b>${C.fmtPct(nv.phanTramHTTB)}</b>
                            </td>
                            <td style="text-align:right" class="${!isReadonly ? 'hub-editable-cell' : ''}" data-edit-nv="${esc(nv.maNV)}" data-nv-field="soLuong">${C.fmtNum(nv.soLuong, 0)}</td>
                            <td style="text-align:center"><button type="button" class="btn btn-ghost btn-xs" data-inspect-nv="${esc(nv.maNV)}">${nv.soMonDat}/${nv.tongMonGiao}</button></td>
                            <td style="text-align:right" class="${!isReadonly ? 'hub-editable-cell' : ''}" data-edit-nv="${esc(nv.maNV)}" data-nv-field="gioCong">${C.fmtNum(nv.gioCongTaiST)}h</td>
                            ${!hideGioHT ? `<td style="text-align:right">${C.fmtNum(nv.gioCongHoTro)}h</td>` : ''}
                            ${!hideDtVay ? `<td style="text-align:right">${C.fmtNum(nv.dtVay)}</td>` : ''}
                            <td style="text-align:center">${skBtnHtml}</td>
                          </tr>
                        `;
                      })
                      .join('')
                  : `<tr><td colspan="${totalColsPC}" class="muted" style="text-align:center;padding:24px">Chưa có danh sách nhân viên.</td></tr>`
              }
            </tbody>
          </table>
        </div>
      </div>
    `;
  }

  /* ==================== 8. TAB THÀNH TÍCH CÁ NHÂN ĐA SIÊU THỊ (NHÂN VIÊN MSNV) ==================== */

  function renderPersonalPerformanceTab(isPC, isStaffOnly) {
    const C = window.DMXHubCore;
    const p = hubState.personalData;

    const managerPicker = !isStaffOnly
      ? (() => {
          const rk = C.computeEmployeeRanking(hubState.duLieu, hubState.caiDat, { realtime: false });
          return `
            <div class="hub-card" style="margin-bottom:12px">
              <div style="display:flex;align-items:center;gap:10px;flex-wrap:wrap">
                <strong>🔎 Xem thử giao diện Thẻ Cá Nhân Đa Siêu Thị của nhân viên:</strong>
                <select id="hub-preview-nv-select" class="hub-select">
                  ${rk.rows.map((r) => `<option value="${esc(r.maNV)}"${p?.ma_nv === r.maNV ? ' selected' : ''}>${esc(r.hoTen)} (${esc(r.maNV)})</option>`).join('')}
                </select>
                <button type="button" class="btn btn-primary btn-sm" id="btn-hub-preview-nv">Xem thẻ &amp; Góc AI</button>
              </div>
            </div>
          `;
        })()
      : '';

    if (hubState.personalLoading && !p) {
      return `${managerPicker}<div class="hub-card"><p class="muted">⏳ Đang tải thông tin nhân viên đã chọn...</p></div>`;
    }
    if (!p) {
      return `${managerPicker}<div class="hub-card"><p class="muted">Chọn một nhân viên ở trên để xem ngay doanh thu, sức khỏe &amp; các môn thi đua cá nhân.</p></div>`;
    }
    if (!p.linked) {
      return `
        ${managerPicker}
        <div class="hub-card">
          <h3>🏅 Hồ sơ Doanh thu &amp; Sức khỏe Cá nhân</h3>
          <p>${esc(p.message)}</p>
        </div>
      `;
    }
    if (!Array.isArray(p.stores) || p.stores.length === 0) {
      return `
        ${managerPicker}
        <div class="hub-card">
          <h3>🏅 Mã nhân viên: ${esc(p.ma_nv)}</h3>
          <p class="muted">Chưa ghi nhận phát sinh doanh thu hoặc danh sách phân công cho mã nhân viên ${esc(p.ma_nv)} trong kỳ hiện tại.</p>
        </div>
      `;
    }

    const staffNoticeHtml = isStaffOnly ? renderOverviewOneLineNoticeHtml({ isStaffOnly: true }) : '';

    return `
      ${staffNoticeHtml}
      ${managerPicker}
      ${
        p.stores.length > 1
          ? `
            <div class="hub-summary-strip" style="margin-bottom:12px">
              🌐 Tổng hợp Đa Siêu Thị (${p.stores.length} siêu thị đóng góp)  •  Tổng DT QĐ Lũy kế: <b>${C.fmtNum(p.tong_doanh_thu_luy_ke)} tr</b>  •  Tổng Realtime: <b>${C.fmtNum(p.tong_doanh_thu_realtime)} tr</b>
            </div>
          `
          : ''
      }
      <div class="${isPC && p.stores.length > 1 ? 'hub-split-2' : 'hub-stack'}">
        ${p.stores
          .map(
            (st, idxSt) => `
              <div class="hub-card">
                <div class="hub-card-head">
                  <div>
                    <h3>${esc(st.ten_sieu_thi)} — ${esc(st.ho_ten)} (${esc(st.ma_nv)})</h3>
                    <span class="muted">Ngày ${esc(st.ngay)} ${st.cap_nhat_luc ? `• Cập nhật ${esc(st.cap_nhat_luc)}` : ''}</span>
                  </div>
                  <div class="hub-btn-row">
                    <span class="hub-pill ${st.luy_ke.tier === 'top' ? 'ok' : st.luy_ke.tier === 'bottom' ? 'bad' : 'warn'}">
                      Hạng ${st.luy_ke.rank}/${st.total_staff} • ${esc(st.luy_ke.tier_label)}
                    </span>
                    <button type="button" class="btn btn-primary btn-sm" data-export-personal-sk="${idxSt}">${ico('download')} Tải ảnh SK</button>
                  </div>
                </div>

                <div class="hub-ai-cheer-banner" id="hub-personal-ai-cheer-${idxSt}">
                  <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;flex-wrap:wrap;margin-bottom:4px">
                    <strong>🎭 Góc AI Truyền Lửa:</strong>
                    ${
                      idxSt === 0
                        ? `<div style="display:inline-flex;align-items:center;gap:6px;flex-wrap:wrap">
                            <select class="input" data-personal-ai-vibe style="padding:2px 6px;font-size:0.78rem;height:26px;width:auto">
                              <option value="" ${!hubState.personalAiVibe ? 'selected' : ''}>🎲 Ngẫu nhiên</option>
                              <option value="cakhia" ${hubState.personalAiVibe === 'cakhia' ? 'selected' : ''}>😈 Cà khịa vui</option>
                              <option value="boique" ${hubState.personalAiVibe === 'boique' ? 'selected' : ''}>🔮 Gieo quẻ</option>
                              <option value="tho" ${hubState.personalAiVibe === 'tho' ? 'selected' : ''}>📜 Thơ chế</option>
                              <option value="nhiemvu" ${hubState.personalAiVibe === 'nhiemvu' ? 'selected' : ''}>🎯 Nhiệm vụ ca</option>
                              <option value="amap" ${hubState.personalAiVibe === 'amap' ? 'selected' : ''}>💛 Động viên ấm áp</option>
                            </select>
                            <button type="button" class="btn btn-sm" data-reroll-personal-ai style="padding:2px 8px;font-size:0.78rem;height:26px">🔄 Đổi câu khác</button>
                          </div>`
                        : ''
                    }
                  </div>
                  <div id="hub-personal-ai-cheer-text-${idxSt}" style="white-space:pre-line">${
                    idxSt === 0 && p.ai_pending
                      ? `${esc(st.ai_cheer)} <span class="muted" style="font-size:0.8em">(⏳ đang tải gợi ý AI...)</span>`
                      : esc(st.ai_cheer)
                  }</div>
                </div>

                <div class="hub-kpi-grid" style="margin-top:10px">
                  <div class="hub-kpi-card">
                    <span class="hub-kpi-lbl">DT QĐ LŨY KẾ</span>
                    <strong class="hub-kpi-val">${C.fmtNum(st.luy_ke.doanh_thu_qd)} tr</strong>
                    <span class="hub-kpi-sub">Target NV: ${C.fmtNum(st.luy_ke.target_nv)} tr (${C.fmtPct(st.luy_ke.phan_tram_ht)})</span>
                  </div>
                  <div class="hub-kpi-card">
                    <span class="hub-kpi-lbl">DT REALTIME HÔM NAY</span>
                    <strong class="hub-kpi-val">${C.fmtNum(st.realtime.doanh_thu_qd)} tr</strong>
                    <span class="hub-kpi-sub">Hạng ngày: #${st.realtime.rank}/${st.total_staff} (${st.realtime.so_luong} đơn)</span>
                  </div>
                  <div class="hub-kpi-card">
                    <span class="hub-kpi-lbl">SỨC KHỎE CÁ NHÂN</span>
                    <strong class="hub-kpi-val">${C.fmtPct(st.suc_khoe.diem)}</strong>
                    <span class="hub-kpi-sub">${esc(st.suc_khoe.muc)} • ${st.suc_khoe.so_mon_dat}/${st.suc_khoe.tong_mon} môn đạt</span>
                  </div>
                </div>

                ${
                  st.suc_khoe.subjects?.length
                    ? `
                      <h4 class="hub-mini-title" style="margin-top:12px">Chi tiết các môn Thi đua cá nhân (${st.suc_khoe.subjects.length} môn)</h4>
                      <div class="hub-subj-list">
                        ${st.suc_khoe.subjects
                          .map((m, idx) => {
                            const fillW = Math.min(100, Math.max(0, m.phanTramHT || 0));
                            const fillCls = m.daDat ? 'is-ok' : m.phanTramHT >= 80 ? 'is-warn' : 'is-bad';
                            const diff = (m.thucHien || 0) - (m.target || 0);
                            return `
                              <div class="hub-subj-row">
                                <div class="hub-subj-fill ${fillCls}" style="width:${fillW}%"></div>
                                <span class="hub-subj-stt">${idx + 1}</span>
                                <span class="hub-subj-name">${esc(m.tenMon)}</span>
                                <span class="hub-subj-val">
                                  <b>${C.fmtNum(m.thucHien)} / ${C.fmtNum(m.target)}</b>
                                  <small class="${diff >= 0 ? 'is-ok' : 'is-miss'}">${diff >= 0 ? 'Đã đạt' : `Thiếu ${C.fmtNum(Math.abs(diff))}`}</small>
                                </span>
                                <span class="hub-subj-pct ${fillCls}">${C.fmtPct(m.phanTramHT)}${m.daDat ? ' ✓' : ''}</span>
                              </div>
                            `;
                          })
                          .join('')}
                      </div>
                    `
                    : ''
                }
              </div>
            `
          )
          .join('')}
        ${
          isStaffOnly && (hubState.morningBriefing?.noi_dung || hubState.morningBriefingLoading)
            ? `
              <div class="hub-card hub-ai-secretary-card" id="hub-morning-staff-card">
                <div class="hub-card-head">
                  <div>
                    <h3>${esc(hubState.morningBriefing?.tieu_de || '☀️ Bản tin Sáng 07:30')}</h3>
                    <span class="muted">Công nghệ Gia dụng ĐMX · Thời sự Thế giới - Xã hội · Top Hot Search VN</span>
                  </div>
                  ${hubState.morningBriefing?.noi_dung ? '<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-copy-morning">📋 Copy</button>' : ''}
                </div>
                <div class="hub-ai-content">${
                  hubState.morningBriefing?.noi_dung
                    ? formatSecretaryReportHtml(hubState.morningBriefing.noi_dung)
                    : '<span class="muted">⏳ Đang tải Bản tin Sáng 07:30...</span>'
                }</div>
              </div>
            `
            : ''
        }
      </div>
    `;
  }

  /* ==================== 9. TAB LINE BOT, FANPAGE AI & CÀI ĐẶT SIÊU THỊ ==================== */

  const LINE_REPORT_OPTIONS = [
    { key: 'luyke_du_kien', label: 'Lũy kế — % dự kiến cuối tháng' },
    { key: 'doanhthu_thidua_luyke', label: 'Doanh thu & thi đua lũy kế' },
    { key: 'doanhthu_thidua_realtime', label: 'Doanh thu & thi đua realtime' },
    { key: 'xep_hang_nv_realtime', label: 'Bảng xếp hạng nhân viên realtime' },
    { key: 'xep_hang_nv_luyke', label: 'Bảng xếp hạng nhân viên lũy kế' },
    { key: 'bieu_do_realtime_thang', label: 'Biểu đồ realtime tháng' },
    { key: 'bieu_do_suc_khoe_nv', label: 'Biểu đồ sức khỏe nhân viên' },
    { key: 'cac_event_dang_chay', label: '🏆 Các Event (đang diễn ra hôm nay)' },
    { key: 'cac_nhom_theo_doi', label: '🎯 Các nhóm theo dõi (đang diễn ra hôm nay)' },
  ];
  const LINE_REPORT_LABELS = Object.fromEntries(LINE_REPORT_OPTIONS.map((x) => [x.key, x.label]));
  const LINE_DOW_LABELS = { 1: 'T2', 2: 'T3', 3: 'T4', 4: 'T5', 5: 'T6', 6: 'T7', 7: 'CN' };
  const TONG_QUAN_DAU_CA_TOKEN = '__TONG_QUAN_DAU_CA__';

  async function loadAutomationConfigs() {
    if (!hubState.activeStore) return;
    const [lineRes, fbRes] = await Promise.allSettled([
      window.apiFetch(`/api/hub/line?store_id=${encodeURIComponent(hubState.activeStore.id)}`),
      window.apiFetch('/api/hub/fb-messenger'),
    ]);
    if (lineRes.status === 'fulfilled' && lineRes.value) {
      hubState.lineConfig = lineRes.value;
    }
    if (fbRes.status === 'fulfilled' && fbRes.value) {
      hubState.fbPages = fbRes.value.pages || [];
    }
    renderHubWorkspace();
  }

  function formatLineScheduleSummary(l) {
    const items = Array.isArray(l.cac_noi_dung) ? l.cac_noi_dung : [];
    if (l.kieu_gui === 'text') {
      const txt = String(items[0] || '').trim();
      if (txt === TONG_QUAN_DAU_CA_TOKEN) return '📊 Tổng quan Đầu ca (Tự động)';
      return `📝 ${txt.slice(0, 56)}${txt.length > 56 ? '…' : ''}`;
    }
    return `🖼️ ${items.map((k) => LINE_REPORT_LABELS[k] || k).join(', ')}`;
  }

  function formatLineDaysSummary(cacThu) {
    const arr = Array.isArray(cacThu) ? cacThu.map(Number).filter((n) => n >= 1 && n <= 7).sort((a, b) => a - b) : [];
    if (arr.length === 7) return 'Cả tuần';
    return arr.map((d) => LINE_DOW_LABELS[d] || d).join(', ') || 'Cả tuần';
  }

  function renderAutomationAndStoreSettingsTab(isPC) {
    const cd = hubState.caiDat || {};
    const dsNV = Array.isArray(cd.danhSachNhanVien) ? cd.danhSachNhanVien : [];
    const lc = hubState.lineConfig || {};
    const lineGroups = Array.isArray(lc.groups) ? lc.groups : [];
    const lineSchedules = Array.isArray(lc.schedules) ? lc.schedules : [];
    const groupNameById = Object.fromEntries(lineGroups.map((g) => [g.line_group_id, g.ten_nhom]));
    const choDungBot = lc.cho_dung_bot !== false;
    const daLienKetLine = Boolean(lc.da_lien_ket_line);
    const otpInfo = hubState.lineGroupOtp || null;
    const schedKind = hubState.lineSchedKind || 'anh';
    const fbPages = hubState.fbPages || [];

    const botOpen = Boolean(hubState.lineBotPanelOpen);

    return `
      <div class="${isPC ? 'hub-split-2' : 'hub-stack'}">
        <div class="hub-stack">
          <div class="hub-card">
            <div class="hub-card-head" style="${botOpen ? '' : 'margin-bottom:0'}">
              <div>
                <h3>🤖 Liên kết Bot LINE &amp; Lịch gửi tự động</h3>
                <div style="display:flex;align-items:center;flex-wrap:wrap;gap:6px;margin-top:4px">
                  ${
                    daLienKetLine
                      ? `<span class="vtb-pill vtb-ok">🟢 Đã liên kết${lc.line_user_id_mask ? ` (${esc(lc.line_user_id_mask)})` : ''}</span>`
                      : `<span class="vtb-pill vtb-mid">⚪ Chưa liên kết</span>`
                  }
                  <span class="vtb-pill vtb-mid">${lineGroups.length} nhóm</span>
                  <span class="vtb-pill vtb-mid">${lineSchedules.length} lịch</span>
                </div>
              </div>
              <div class="hub-btn-row">
                <button type="button" class="btn btn-sm hub-toggle-btn${botOpen ? ' is-active' : ''}" id="btn-hub-toggle-line-bot" aria-expanded="${botOpen ? 'true' : 'false'}">
                  ${botOpen ? 'Thu gọn ▴' : 'Liên kết Bot ▾'}
                </button>
                ${botOpen ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-hub-line-refresh">${ico('refresh')} Tải lại</button>` : ''}
              </div>
            </div>

            <div class="${botOpen ? '' : 'hidden'}" id="hub-line-bot-body">
            ${
              !choDungBot
                ? `<div class="alert alert-danger" style="margin-bottom:10px">🔒 Tài khoản này chưa được Admin bật quyền dùng Bot LINE (Bot OA &amp; Bot VPS). Hãy bật quyền trong mục Quản trị.</div>`
                : ''
            }

            <div class="line-connect-box">
              <div class="line-connect-head">
                <strong>1. Liên kết Tài khoản LINE cá nhân (Bot OA)</strong>
                ${
                  daLienKetLine
                    ? `<span class="vtb-pill vtb-ok">🟢 Đã liên kết${lc.line_user_id_mask ? ` (${esc(lc.line_user_id_mask)})` : ''}</span>`
                    : `<span class="vtb-pill vtb-mid">⚪ Chưa liên kết</span>`
                }
              </div>
              <div class="muted" style="font-size:0.81rem;margin:4px 0 8px">
                Nhắn <code>/lienket</code> vào khung chat riêng (1:1) với Bot OA trên LINE → nhập mã 6 số Bot trả về vào ô dưới đây.
              </div>
              <div class="line-inline-row">
                <button type="button" class="btn btn-outline btn-sm" id="btn-hub-copy-lienket">📋 Chép /lienket</button>
                <input type="text" inputmode="numeric" maxlength="6" id="hub-line-link-code" class="hub-input-sm" style="width:130px;letter-spacing:0.12em;text-align:center" placeholder="Mã 6 số..." ${!choDungBot ? 'disabled' : ''} />
                <button type="button" class="btn btn-primary btn-sm" id="btn-hub-line-link-submit" ${!choDungBot ? 'disabled' : ''}>🔗 Liên kết ngay</button>
                ${
                  daLienKetLine
                    ? `<button type="button" class="btn btn-danger-outline btn-xs" id="btn-hub-line-unlink" ${!choDungBot ? 'disabled' : ''}>Hủy liên kết</button>`
                    : ''
                }
              </div>
            </div>

            <div class="line-connect-box">
              <div class="line-connect-head">
                <strong>2. Gắn Nhóm LINE (1 lần cho cả Bot OA &amp; Bot VPS)</strong>
                <button type="button" class="btn btn-primary btn-sm" id="btn-hub-line-otp" ${!choDungBot ? 'disabled' : ''}>🔑 Tạo mã 6 số /gannhom</button>
              </div>
              <div class="muted" style="font-size:0.81rem;margin:4px 0 8px">
                Mời Bot OA &amp; Bot VPS vào nhóm LINE siêu thị → bấm tạo mã → dán lệnh <code>/gannhom MÃ</code> vào nhóm (hiệu lực 10 phút).
              </div>
              ${
                otpInfo?.otp
                  ? `
                    <div id="hub-line-otp-box" class="line-otp-banner">
                      <div>
                        Mã gắn nhóm (10 phút): <strong style="font-size:1.15rem;letter-spacing:0.08em">${esc(otpInfo.otp)}</strong>
                        <div class="muted" style="font-size:0.79rem">Gõ trong nhóm LINE: <code>/gannhom ${esc(otpInfo.otp)}</code></div>
                      </div>
                      <button type="button" class="btn btn-primary btn-sm" id="btn-hub-copy-gannhom" data-cmd="/gannhom ${esc(otpInfo.otp)}">📋 Chép lệnh</button>
                    </div>
                  `
                  : `<div id="hub-line-otp-box" class="alert hidden"></div>`
              }

              ${
                lineGroups.length
                  ? `
                    <div style="margin-top:8px">
                      <div class="muted" style="font-size:0.8rem;font-weight:700;margin-bottom:4px">Nhóm LINE đã gắn (${lineGroups.length} nhóm VPS${lc.oa_groups_count ? ` • ${lc.oa_groups_count} nhóm OA` : ''}):</div>
                      ${lineGroups
                        .map(
                          (g) => `
                            <div class="hub-mini-row" style="flex-wrap:wrap;gap:6px">
                              <span style="display:inline-flex;align-items:center;gap:6px">
                                💬 <b>${esc(g.ten_nhom)}</b>
                                <span class="vtb-pill ${g.da_gan_oa ? 'vtb-ok' : 'vtb-mid'}">${g.da_gan_oa ? 'OA + VPS' : 'VPS'}</span>
                              </span>
                              <span style="display:inline-flex;align-items:center;gap:6px;flex-wrap:wrap">
                                <label style="font-size:0.79rem;display:inline-flex;align-items:center;gap:4px;cursor:pointer">
                                  <input type="checkbox" data-line-remind="${esc(g.line_group_id)}" ${g.bat_nhac_phan_hoi ? 'checked' : ''} ${!choDungBot ? 'disabled' : ''} />
                                  Nhắc @tag
                                </label>
                                <select class="hub-select" style="padding:3px 6px;font-size:0.78rem" data-line-remind-mins="${esc(g.line_group_id)}" ${!choDungBot ? 'disabled' : ''}>
                                  ${[15, 30, 45, 60]
                                    .map((m) => `<option value="${m}"${Number(g.so_phut_cho || 30) === m ? ' selected' : ''}>${m}p</option>`)
                                    .join('')}
                                </select>
                                <button type="button" class="btn btn-danger-outline btn-xs" data-del-line-group="${esc(g.line_group_id)}" data-group-name="${esc(g.ten_nhom)}" ${!choDungBot ? 'disabled' : ''}>Gỡ nhóm</button>
                              </span>
                            </div>
                          `
                        )
                        .join('')}
                    </div>
                  `
                  : `<div class="muted" style="font-size:0.81rem;margin-top:6px">Chưa có nhóm LINE nào được gắn. Bấm "Tạo mã 6 số /gannhom" ở trên để gắn nhóm.</div>`
              }
            </div>

            <div class="line-connect-box">
              <div class="line-connect-head" style="margin-bottom:8px">
                <strong>3. Đặt lịch gửi Báo cáo tự động (Bot VPS)</strong>
                <span class="vtb-pill vtb-mid">${lineSchedules.length} lịch</span>
              </div>
              ${
                lineGroups.length
                  ? `
                    <div class="line-inline-row" style="margin-bottom:8px">
                      <select id="line-sched-group" class="hub-select" style="flex:1 1 170px">
                        ${lineGroups.map((g) => `<option value="${esc(g.line_group_id)}">${esc(g.ten_nhom)}</option>`).join('')}
                      </select>
                      <input type="time" id="line-sched-time" class="hub-input-sm" value="${esc(hubState.lineSchedTime || '08:30')}" />
                      <select id="line-sched-kind" class="hub-select">
                        <option value="anh"${schedKind === 'anh' ? ' selected' : ''}>🖼️ Ảnh báo cáo</option>
                        <option value="text_tongquan"${schedKind === 'text_tongquan' ? ' selected' : ''}>📊 Tổng quan Đầu ca</option>
                        <option value="text_custom"${schedKind === 'text_custom' ? ' selected' : ''}>📝 Văn bản tự nhập</option>
                      </select>
                    </div>
                    <div class="line-dow-row" style="margin-bottom:8px">
                      ${[1, 2, 3, 4, 5, 6, 7]
                        .map(
                          (d) => `
                            <label class="line-dow-chip">
                              <input type="checkbox" name="line-sched-dow" value="${d}" checked />
                              <span>${LINE_DOW_LABELS[d]}</span>
                            </label>
                          `
                        )
                        .join('')}
                    </div>
                    ${
                      schedKind === 'anh'
                        ? `
                          <div class="line-report-grid" style="margin-bottom:8px">
                            ${LINE_REPORT_OPTIONS.map(
                              (opt, idx) => `
                                <label class="line-report-opt">
                                  <input type="checkbox" name="line-sched-report" value="${esc(opt.key)}" ${idx === 0 ? 'checked' : ''} />
                                  <span>${esc(opt.label)}</span>
                                </label>
                              `
                            ).join('')}
                          </div>
                        `
                        : schedKind === 'text_tongquan'
                          ? `<div class="muted" style="font-size:0.81rem;margin-bottom:8px">Tự động tổng hợp Doanh thu lũy kế, Top 5 ngành hàng tốt/kém và Top 5 nhân viên bán tốt gửi vào nhóm theo giờ hẹn.</div>`
                          : `<textarea id="line-sched-text" class="hub-report-textarea" rows="3" style="margin-bottom:8px" placeholder="Nhập nội dung tin nhắn hẹn giờ (hỗ trợ @all hoặc @TênNV)..."></textarea>`
                    }
                    <button type="button" class="btn btn-primary btn-sm" id="btn-hub-add-line-sched" ${!choDungBot ? 'disabled' : ''}>+ Lưu lịch gửi tự động</button>
                  `
                  : `<p class="muted" style="margin:0;font-size:0.82rem">Gắn ít nhất 1 nhóm LINE ở Bước 2 để tạo lịch gửi báo cáo tự động.</p>`
              }
              ${
                lineSchedules.length
                  ? `
                    <div style="margin-top:10px;border-top:1px solid var(--border);padding-top:8px">
                      ${lineSchedules
                        .map(
                          (l) => `
                            <div class="hub-mini-row" style="align-items:flex-start;gap:8px">
                              <div style="min-width:0;flex:1">
                                <div>⏰ <b>${esc(l.gio)}</b> • <span class="muted">${esc(groupNameById[l.line_group_id] || 'Nhóm LINE')} · ${esc(formatLineDaysSummary(l.cac_thu))}</span></div>
                                <div style="font-size:0.82rem;margin-top:2px">${esc(formatLineScheduleSummary(l))}</div>
                              </div>
                              <button type="button" class="btn btn-danger-outline btn-xs" data-del-line-sched="${esc(l.id)}">Xóa</button>
                            </div>
                          `
                        )
                        .join('')}
                    </div>
                  `
                  : ''
              }
            </div>
            </div>
          </div>

          <div class="hub-card">
            <div class="hub-card-head">
              <h3>💬 Cấu hình AI Trực Fanpage Messenger</h3>
              <button type="button" class="btn btn-primary btn-sm" id="btn-hub-add-fb">+ Thêm / Sửa Fanpage</button>
            </div>
            ${
              fbPages.length
                ? fbPages
                    .map(
                      (p) => `
                        <div class="hub-mini-row">
                          <div>
                            <b>${esc(p.ten_fanpage || p.page_id)}</b> <small class="muted">(${esc(p.page_id)})</small>
                            <div class="muted" style="font-size:0.78rem">${p.bat_ai ? '🟢 Đang bật AI tự trả lời' : '⚪ Đang tắt AI'} • Đã trả lời ${p.tong_tin_da_tra_loi || 0} tin</div>
                          </div>
                          <button type="button" class="btn btn-danger-outline btn-xs" data-del-fb="${esc(p.page_id)}">Xóa</button>
                        </div>
                      `
                    )
                    .join('')
                : '<p class="muted">Chưa gắn Fanpage nào. Bấm "+ Thêm / Sửa Fanpage" để cấu hình kiến thức AI tư vấn khách hàng.</p>'
            }
          </div>
        </div>

        <div class="hub-card">
          <div class="hub-card-head">
            <h3>🏢 Cài đặt Siêu thị, Target, Gemini Key &amp; Quyền Nhân viên</h3>
            <div class="hub-btn-row">
              <button type="button" class="btn btn-ghost btn-sm" id="btn-hub-rename-store">Đổi tên ST</button>
              ${hubState.stores.length > 1 ? `<button type="button" class="btn btn-danger-outline btn-sm" id="btn-hub-delete-store">Xóa ST</button>` : ''}
            </div>
          </div>
          <form id="hub-store-settings-form" class="hub-form-grid">
            <div class="field">
              <label>% Điều chỉnh Target Lũy kế</label>
              <input type="number" min="50" max="200" id="set-pt-lk" value="${cd.phanTramTargetLuyKe || 100}" />
            </div>
            <div class="field">
              <label>% Điều chỉnh Target Realtime</label>
              <input type="number" min="50" max="200" id="set-pt-rt" value="${cd.phanTramTargetRealtime || 100}" />
            </div>
            <div class="field" style="grid-column:1/-1">
              <label>Gemini API Key 1 — Chính (để trống nếu giữ nguyên ${cd.geminiApiKeyMask ? `— Đã lưu ${esc(cd.geminiApiKeyMask)}` : ''})</label>
              <input type="password" id="set-gemini-key1" placeholder="AIzaSy... (Lưu bảo mật trên D1 Server)" />
            </div>
            <div class="field">
              <label>Gemini Key 2 — Dự phòng ${cd.geminiApiKey2Mask ? `(${esc(cd.geminiApiKey2Mask)})` : ''}</label>
              <input type="password" id="set-gemini-key2" placeholder="AIzaSy... (tự xoay vòng khi hết hạn mức 429)" />
            </div>
            <div class="field">
              <label>Gemini Key 3 — Dự phòng ${cd.geminiApiKey3Mask ? `(${esc(cd.geminiApiKey3Mask)})` : ''}</label>
              <input type="password" id="set-gemini-key3" placeholder="AIzaSy... (tự xoay vòng khi hết hạn mức 429)" />
            </div>
            <div class="field" style="grid-column:1/-1">
              <label style="display:flex;align-items:center;gap:8px;cursor:pointer">
                <input type="checkbox" id="set-allow-staff-board" ${hubState.policies?.allow_staff_board_view ? 'checked' : ''} />
                <span>Cho phép tài khoản Nhân viên (user) xem Bảng Thi đua &amp; BXH chung (chế độ chỉ đọc)</span>
              </label>
            </div>
            <div class="field" style="grid-column:1/-1">
              <label style="display:flex;align-items:center;gap:8px;cursor:pointer">
                <input type="checkbox" id="set-allow-group-sk" ${cd.choPhepBaoSucKhoeTrongNhom ? 'checked' : ''} />
                <span>Cho phép Bot báo kết quả sức khỏe nhân viên (<code>sk</code>) trực tiếp trong nhóm LINE <small class="muted">(Tắt = chỉ gửi qua tin nhắn riêng DM)</small></span>
              </label>
            </div>
            <div class="field" style="grid-column:1/-1">
              <div class="hub-roster-jump-box">
                <div>
                  <strong>👥 Danh sách Nhân viên, ID LINE &amp; Quyền lệnh Bot (${dsNV.length} NV)</strong>
                  <div class="muted">Đã gắn LINE: <b>${dsNV.filter((x) => Boolean(x?.taiKhoanLine)).length}/${dsNV.length}</b> • Lệnh Bot đang bật: <b>${window.DMXHubCore.resolveEnabledStaffBotCommands(cd).length}/${window.DMXHubCore.STAFF_BOT_COMMANDS.length}</b></div>
                </div>
                <button type="button" class="btn btn-ghost btn-sm" id="btn-settings-open-roster">Mở Quản lý NV &amp; LINE →</button>
              </div>
            </div>
            <div class="field" style="grid-column:1/-1">
              <button type="submit" class="btn btn-primary btn-full">💾 Lưu cấu hình Siêu thị &amp; Gemini Key</button>
            </div>
          </form>
        </div>
      </div>
    `;
  }

  /* ==================== 10. SỰ KIỆN TƯƠNG TÁC & MODAL CHI TIẾT NV ==================== */

  async function compressImageToBase64(file) {
    const bmp = await createImageBitmap(file);
    const maxEdge = 1650;
    let w = bmp.width;
    let h = bmp.height;
    if (Math.max(w, h) > maxEdge) {
      const ratio = maxEdge / Math.max(w, h);
      w = Math.round(w * ratio);
      h = Math.round(h * ratio);
    }
    const canvas = document.createElement('canvas');
    canvas.width = w;
    canvas.height = h;
    const ctx = canvas.getContext('2d');
    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(0, 0, w, h);
    ctx.drawImage(bmp, 0, 0, w, h);
    bmp.close();
    const dataUrl = canvas.toDataURL('image/jpeg', 0.86);
    return dataUrl.replace(/^data:image\/jpeg;base64,/, '');
  }

  async function scanImageDirectFromBrowser(b64, mimeType, directCfg) {
    const cleanB64 = String(b64 || '').replace(/^data:image\/[a-zA-Z0-9.+-]+;base64,/, '').trim();
    const keys = Array.isArray(directCfg?.keys) ? directCfg.keys : [];
    const baseModels = Array.isArray(directCfg?.models) && directCfg.models.length
      ? directCfg.models
      : ['gemini-3.6-flash', 'gemini-3.5-flash-lite', 'gemini-3.5-flash', 'gemini-3.7-flash', 'gemini-3.8-flash', 'gemini-flash-latest'];
    const promptText = directCfg?.prompt || 'Đọc bảng số liệu ĐMX và trả về JSON.';

    let lastErr = 'Không đọc được JSON từ Gemini.';
    for (const key of keys) {
      const tried = new Set();
      const queue = [...baseModels];
      let discovered = false;

      for (let qi = 0; qi < queue.length; qi++) {
        const model = queue[qi];
        if (!model || tried.has(model)) continue;
        tried.add(model);

        const isGemini3 = /^gemini-3/i.test(model);
        const genCfg = {
          temperature: 0,
          maxOutputTokens: 32768,
          responseMimeType: 'application/json',
          ...(isGemini3 ? { thinkingConfig: { thinkingLevel: 'minimal' } } : {}),
        };
        try {
          let resp = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(key)}`, {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({
              contents: [{ parts: [{ text: promptText }, { inlineData: { mimeType: mimeType || 'image/jpeg', data: cleanB64 } }] }],
              generationConfig: genCfg,
            }),
          });
          if (resp.status === 400 && genCfg.thinkingConfig) {
            const { thinkingConfig, ...plainCfg } = genCfg;
            resp = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(key)}`, {
              method: 'POST',
              headers: { 'Content-Type': 'application/json' },
              body: JSON.stringify({
                contents: [{ parts: [{ text: promptText }, { inlineData: { mimeType: mimeType || 'image/jpeg', data: cleanB64 } }] }],
                generationConfig: plainCfg,
              }),
            });
          }
          if (!resp.ok) {
            const errJ = await resp.json().catch(() => null);
            const detail = errJ?.error?.message ? ` (${String(errJ.error.message).slice(0, 120)})` : '';
            lastErr = `${model}: HTTP ${resp.status}${detail}`;
            if (resp.status === 401 || resp.status === 403 || /API_KEY_INVALID/i.test(detail)) break;
            if (resp.status === 404 && !discovered) {
              discovered = true;
              try {
                const listR = await fetch(`https://generativelanguage.googleapis.com/v1beta/models?key=${encodeURIComponent(key)}&pageSize=100`);
                if (listR.ok) {
                  const listD = await listR.json().catch(() => null);
                  const live = (Array.isArray(listD?.models) ? listD.models : [])
                    .filter((m) => Array.isArray(m?.supportedGenerationMethods) && m.supportedGenerationMethods.includes('generateContent'))
                    .map((m) => String(m?.name || '').replace(/^models\//, '').trim())
                    .filter((n) => /^gemini-/i.test(n) && /flash/i.test(n) && !/2\.5|2\.0|1\.5|1\.0|tts|audio|image|embedding|aqa|vision|robotics/i.test(n))
                    .sort((a, b) => b.localeCompare(a, 'en', { numeric: true }));
                  for (const lm of live) if (!tried.has(lm) && !queue.includes(lm)) queue.push(lm);
                }
              } catch {}
            }
            continue;
          }
          const raw = await resp.json().catch(() => null);
          const parts = raw?.candidates?.[0]?.content?.parts || [];
          const txt = parts
            .filter((p) => p?.thought !== true)
            .map((p) => (typeof p?.text === 'string' ? p.text : ''))
            .join('\n')
            .trim()
            .replace(/^```(?:json)?\s*/i, '')
            .replace(/\s*```$/i, '')
            .trim();
          const s = txt.indexOf('{');
          const e = txt.lastIndexOf('}');
          if (s >= 0 && e > s) {
            const parsed = JSON.parse(txt.slice(s, e + 1));
            if (parsed && typeof parsed === 'object') {
              return { ok: true, model, result: parsed, viaDirect: true };
            }
          }
        } catch (err) {
          lastErr = `${model}: ${err?.message || 'Lỗi mạng'}`;
        }
      }
    }
    throw new Error(`Quét trực tiếp từ máy thất bại: ${lastErr}`);
  }

  function formatOriginalFileSize(bytes) {
    const b = Number(bytes || 0);
    if (b >= 1024 * 1024) return `${(b / (1024 * 1024)).toFixed(2).replace('.', ',')} MB`;
    if (b >= 1024) return `${Math.round(b / 1024)} KB`;
    return `${b} B`;
  }

  function stopVpsScanPolling() {
    if (vpsScanPollTimer) {
      clearTimeout(vpsScanPollTimer);
      vpsScanPollTimer = null;
    }
  }

  function startVpsScanPolling(jobId, storeId, ngay) {
    stopVpsScanPolling();
    let attempts = 0;
    const maxAttempts = 80; // ~3.3 phút

    const pollOnce = async () => {
      attempts++;
      try {
        const res = await window.apiFetch(
          `/api/hub/vps-scan?job_id=${encodeURIComponent(jobId)}&store_id=${encodeURIComponent(storeId || '')}`
        );
        const job = res?.job;
        if (job) {
          const prevStatus = hubState.vpsScanJob?.status;
          hubState.vpsScanJob = {
            id: job.id || jobId,
            status: job.status || 'pending',
            so_anh: Number(job.so_anh || hubState.vpsScanJob?.so_anh || 0),
            tom_tat: job.tom_tat || '',
            loi: job.loi || '',
            storeId,
            ngay,
          };

          if (job.status === 'done') {
            stopVpsScanPolling();
            clearOfflineSnapshots();
            await loadHubBootstrap({ storeId, ngay, forceSync: true, silent: true });
            toast('✅ VPS đã quét xong & tự đồng bộ 2 chiều sang App iOS và Web!');
            renderHubWorkspace();
            return;
          }

          if (job.status === 'error') {
            stopVpsScanPolling();
            toast(`❌ VPS quét lỗi: ${job.loi || job.tom_tat || 'Vui lòng thử lại'}`);
            renderHubWorkspace();
            return;
          }

          if (prevStatus !== job.status && hubState.activeTab === 'ocr') {
            renderHubWorkspace();
          }
        }
      } catch {
        // Bỏ qua lỗi mạng thoáng qua, thử lại ở nhịp tiếp theo
      }

      if (attempts < maxAttempts) {
        vpsScanPollTimer = setTimeout(pollOnce, 2500);
      } else {
        stopVpsScanPolling();
        if (hubState.vpsScanJob && (hubState.vpsScanJob.status === 'pending' || hubState.vpsScanJob.status === 'processing')) {
          hubState.vpsScanJob = {
            ...hubState.vpsScanJob,
            tom_tat: 'VPS vẫn đang xử lý ngầm. Khi xong dữ liệu sẽ tự đồng bộ về App iOS & Web — bạn có thể bấm nút Làm mới sau vài giây.',
          };
          if (hubState.activeTab === 'ocr') renderHubWorkspace();
        }
      }
    };

    vpsScanPollTimer = setTimeout(pollOnce, 2000);
  }

  async function processOcrFiles(fileList) {
    const files = Array.from(fileList || []).filter((f) => f && (f.type.startsWith('image/') || /\.(png|jpe?g|webp|heic|heif)$/i.test(f.name || '')));
    if (!files.length || !hubState.activeStore) return;
    if (vpsScanBusy) {
      toast('⏳ Đang gửi ảnh gốc của phiên trước lên VPS, vui lòng chờ giây lát...');
      return;
    }

    vpsScanBusy = true;
    stopVpsScanPolling();
    const storeId = hubState.activeStore.id;
    const todayVN = (() => {
      try {
        const parts = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Ho_Chi_Minh', year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(new Date());
        const g = (t) => parts.find((p) => p.type === t)?.value || '';
        return `${g('year')}-${g('month')}-${g('day')}`;
      } catch {
        return new Date().toISOString().slice(0, 10);
      }
    })();
    const ngay = hubState.ngay || todayVN;
    const cheDo = hubState.realtime ? 'realtime' : 'luy_ke';
    const selectedModel = el('hub-ocr-model-select')?.value || hubState.ocrModel || 'auto';

    hubState.ocrQueue = files.map((f) => ({
      name: f.name || 'anh-bao-cao.jpg',
      status: 'pending',
      message: `⏳ Chờ gửi gốc (${formatOriginalFileSize(f.size)})`,
    }));
    hubState.vpsScanJob = {
      id: '',
      status: 'uploading',
      so_anh: files.length,
      tom_tat: '',
      loi: '',
      storeId,
      ngay,
    };
    renderHubWorkspace();

    try {
      // Bước 1: Tạo phiên quét trên hàng đợi VPS Worker (lấy đúng Gemini Key của tài khoản siêu thị)
      const created = await window.apiFetch('/api/hub/vps-scan', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          step: 'create',
          store_id: storeId,
          ngay,
          che_do: cheDo,
          preferred_model: selectedModel,
        }),
      });
      const jobId = String(created?.job_id || '').trim();
      if (!jobId) throw new Error('Không nhận được mã phiên quét từ máy chủ VPS.');

      hubState.vpsScanJob.id = jobId;
      let uploadedCount = 0;

      // Bước 2: Gửi NGUYÊN FILE ẢNH GỐC (KHÔNG NÉN, KHÔNG CANVAS) lên R2 để VPS đọc chất lượng cao nhất
      for (let i = 0; i < files.length; i++) {
        const f = files[i];
        const szLabel = formatOriginalFileSize(f.size);
        hubState.ocrQueue[i] = {
          name: f.name || `anh-${i + 1}.jpg`,
          status: 'pending',
          message: `⬆️ Đang gửi ảnh gốc (${szLabel})...`,
        };
        renderHubWorkspace();
        try {
          const uploadRes = await fetch(
            `/api/hub/vps-scan?step=upload&job_id=${encodeURIComponent(jobId)}&idx=${i}`,
            {
              method: 'POST',
              credentials: 'same-origin',
              headers: {
                'Content-Type': f.type || 'image/jpeg',
              },
              body: f,
            }
          );
          const upData = await uploadRes.json().catch(() => ({}));
          if (!uploadRes.ok) {
            throw new Error(upData?.error || upData?.loi || `HTTP ${uploadRes.status}`);
          }
          uploadedCount++;
          hubState.ocrQueue[i] = {
            name: f.name || `anh-${i + 1}.jpg`,
            status: 'ok',
            message: `✅ Đã gửi gốc (${szLabel}) lên VPS`,
          };
        } catch (err) {
          hubState.ocrQueue[i] = {
            name: f.name || `anh-${i + 1}.jpg`,
            status: 'err',
            message: `❌ ${err.message}`,
          };
        }
        renderHubWorkspace();
      }

      if (uploadedCount === 0) {
        throw new Error('Không tải lên được ảnh gốc nào. Vui lòng kiểm tra mạng và thử lại.');
      }

      // Bước 3: Kích hoạt hàng đợi VPS (status = pending)
      await window.apiFetch('/api/hub/vps-scan', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ step: 'submit', job_id: jobId }),
      });

      hubState.vpsScanJob = {
        id: jobId,
        status: 'pending',
        so_anh: uploadedCount,
        tom_tat: '',
        loi: '',
        storeId,
        ngay,
      };
      renderHubWorkspace();
      toast(`🚀 Đã gửi ${uploadedCount} ảnh gốc lên VPS! Kết quả sẽ tự đồng bộ về App iOS & Web.`);

      // Bước 4: Theo dõi ngầm trạng thái VPS & tự nạp lại số liệu mới khi xong
      startVpsScanPolling(jobId, storeId, ngay);
    } catch (err) {
      hubState.vpsScanJob = {
        id: hubState.vpsScanJob?.id || '',
        status: 'error',
        so_anh: files.length,
        tom_tat: '',
        loi: err?.message || 'Lỗi gửi ảnh lên VPS.',
        storeId,
        ngay,
      };
      toast(`❌ ${err?.message || 'Lỗi gửi ảnh lên VPS.'}`);
      renderHubWorkspace();
    } finally {
      vpsScanBusy = false;
    }
  }

  async function downloadOrSharePngBlob(blob, filename, successMsg) {
    if (!blob) {
      toast('Không tạo được ảnh báo cáo.');
      return;
    }
    const file = new File([blob], filename, { type: 'image/png' });
    if (hubState.effectiveShell === 'pwa' && navigator.canShare && navigator.canShare({ files: [file] })) {
      try {
        await navigator.share({ files: [file], title: filename });
        return;
      } catch {}
    }
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 5000);
    if (successMsg) toast(successMsg);
  }

  async function handleExportEmployeeHealthImage(maNV, personalStore = null) {
    const C = window.DMXHubCore;
    if (!C?.renderEmployeeHealthCanvasBlob) return;
    toast('Đang tạo ảnh Hồ sơ Sức khỏe nhân viên...');
    try {
      const blob = await C.renderEmployeeHealthCanvasBlob({
        maNV,
        storeName: personalStore?.ten_sieu_thi || hubState.activeStore?.ten_sieu_thi || 'ĐMX Hub',
        ngay: personalStore?.ngay || hubState.ngay,
        capNhatLuc: personalStore?.cap_nhat_luc || hubState.duLieu?.capNhatLuc || '',
        duLieu: hubState.duLieu,
        caiDat: hubState.caiDat,
        realtime: hubState.realtime,
        personalStore,
      });
      if (!blob) {
        toast('Không tìm thấy dữ liệu nhân viên để xuất ảnh.');
        return;
      }
      const safeMa = String(personalStore?.ma_nv || maNV || 'nv').replace(/[^a-zA-Z0-9_-]/g, '_');
      const modeTag = hubState.realtime ? 'RT' : 'LK';
      await downloadOrSharePngBlob(
        blob,
        `SK_${safeMa}_${modeTag}_${hubState.ngay || 'homnay'}.png`,
        `Đã tải ảnh Sức khỏe nhân viên (${safeMa})!`
      );
    } catch (err) {
      toast(err?.message || 'Lỗi tạo ảnh Sức khỏe nhân viên.');
    }
  }

  async function handleExportSubjectStaffImage(subjectIdx) {
    const C = window.DMXHubCore;
    if (!C?.renderSubjectStaffCanvasBlob) return;
    const td = C.computeCompetitionBoard(hubState.duLieu, hubState.caiDat, hubState.ngay, {
      realtime: hubState.realtime,
      sortMode: hubState.compSort,
      onlyTracked: false,
    });
    const subjectRow = (td.rows || []).find((r) => r.idx === Number(subjectIdx));
    if (!subjectRow) {
      toast('Không tìm thấy môn thi đua để xuất ảnh.');
      return;
    }
    toast('Đang tạo ảnh bảng thi đua nhân viên theo môn...');
    try {
      const blob = await C.renderSubjectStaffCanvasBlob({
        subjectRow,
        storeName: hubState.activeStore?.ten_sieu_thi || 'ĐMX Hub',
        ngay: hubState.ngay,
        capNhatLuc: hubState.duLieu?.capNhatLuc || '',
        duLieu: hubState.duLieu,
        caiDat: hubState.caiDat,
        realtime: hubState.realtime,
      });
      const safeSubj = C.normalizeKey(subjectRow.tenNganhHang).slice(0, 28) || 'mon';
      const modeTag = hubState.realtime ? 'RT' : 'LK';
      await downloadOrSharePngBlob(
        blob,
        `ThiDuaNV_${safeSubj}_${modeTag}_${hubState.ngay || 'homnay'}.png`,
        `Đã tải ảnh chi tiết nhân viên môn ${subjectRow.tenNganhHang}!`
      );
    } catch (err) {
      toast(err?.message || 'Lỗi xuất ảnh môn thi đua.');
    }
  }

  function openSubjectDetailModal(subjectIdx) {
    const C = window.DMXHubCore;
    const td = C.computeCompetitionBoard(hubState.duLieu, hubState.caiDat, hubState.ngay, {
      realtime: hubState.realtime,
      sortMode: hubState.compSort,
      onlyTracked: false,
    });
    const subjectRow = (td.rows || []).find((r) => r.idx === Number(subjectIdx));
    if (!subjectRow) return;
    const bd = C.computeSubjectEmployeeBreakdown(subjectRow, hubState.duLieu, hubState.caiDat, {
      realtime: hubState.realtime,
    });
    if (!bd) return;

    const isReadonly = window.state?.user?.role === 'user';
    let modal = el('hub-subject-detail-modal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'hub-subject-detail-modal';
      modal.className = 'modal';
      document.body.appendChild(modal);
    }

    let searchQuery = '';

    const renderBody = () => {
      const q = searchQuery.trim().toLowerCase();
      const filteredRows = q
        ? bd.rows.filter(
            (r) =>
              String(r.hoTen || '').toLowerCase().includes(q) ||
              String(r.maNV || '').toLowerCase().includes(q)
          )
        : bd.rows;

      const pctMain = hubState.realtime ? bd.phanTramST : bd.phanTramDuBaoST;
      const pctCls = pctMain >= 100 ? 'hub-good' : pctMain >= 85 ? 'hub-warn' : 'hub-bad';

      modal.innerHTML = `
        <div class="modal-backdrop" id="hub-subj-modal-bg"></div>
        <div class="modal-dialog modal-lg">
          <div class="modal-head">
            <div>
              <h3 style="margin:0">${bd.isStarred ? '★ ' : ''}${esc(bd.tenMon)}</h3>
              <span class="muted">Thi đua NV (${hubState.realtime ? 'Realtime' : 'Lũy kế'}) • ${bd.loaiChiTieu === 'SL' ? 'SL' : 'DT'} • ${esc(hubState.ngay)}</span>
            </div>
            <div class="hub-btn-row" style="flex-wrap:nowrap;flex-shrink:0">
              <button type="button" class="btn btn-primary btn-sm hub-modal-head-dl" id="hub-subj-export-png">${ico('download')} Tải ảnh môn</button>
              <button type="button" class="icon-btn" id="hub-subj-modal-close" aria-label="Đóng">&times;</button>
            </div>
          </div>
          <div class="modal-body">
            <div class="hub-detail-kpi-strip">
              <div class="hub-detail-kpi-box">
                <span>ST: TH / Target</span>
                <strong>${C.fmtNum(bd.thucHienST)} / ${C.fmtNum(bd.targetST)}</strong>
                <small>HT: ${C.fmtPct(bd.phanTramST)}</small>
              </div>
              <div class="hub-detail-kpi-box">
                <span>${hubState.realtime ? '% HT Ngày' : '% DK Tháng'}</span>
                <strong class="${pctCls}">${C.fmtPct(pctMain)}</strong>
                <small>${bd.thucHienST >= bd.targetST ? 'Đạt ST ✓' : `Thiếu ${C.fmtNum(Math.max(0, bd.targetST - bd.thucHienST))}`}</small>
              </div>
              <div class="hub-detail-kpi-box">
                <span>NV đạt</span>
                <strong class="hub-good">${bd.soNVDat}/${bd.totalStaff} NV</strong>
                <small>Chia ${bd.soNguoiChia} NV</small>
              </div>
              <div class="hub-detail-kpi-box">
                <span>Target / NV</span>
                <strong>${C.fmtNum(bd.targetMoiNV)}</strong>
                <small>Tổng NV: ${C.fmtNum(bd.tongThucHienNV)}</small>
              </div>
            </div>

            <div class="hub-modal-toolbar">
              <input type="search" id="hub-subj-nv-search" class="hub-modal-search" placeholder="Tìm nhanh nhân viên hoặc mã NV..." value="${esc(searchQuery)}" />
              ${!isReadonly ? '<span class="muted hub-modal-hint">Bấm tên NV xem SK · Bấm số TH để sửa</span>' : '<span class="muted hub-modal-hint">Bấm tên NV xem Hồ sơ SK</span>'}
            </div>

            <div class="table-wrap no-top-scroll hub-subj-staff-wrap">
              <table class="data-table hub-dense-table hub-subj-staff-table">
                <thead>
                  <tr>
                    <th style="width:34px;text-align:center">#</th>
                    <th>Nhân viên</th>
                    <th style="text-align:right">Thực hiện</th>
                    <th class="hub-col-desktop-only" style="text-align:right">Target NV</th>
                    <th class="hub-col-desktop-only" style="text-align:right">Vượt / Thiếu</th>
                    <th class="hub-col-desktop-only" style="text-align:right">% Đóng góp</th>
                    <th style="text-align:center">% HT</th>
                    <th class="hub-col-desktop-only" style="text-align:center">SK</th>
                  </tr>
                </thead>
                <tbody>
                  ${
                    filteredRows.length
                      ? filteredRows
                          .map((r) => {
                            const rowCls = r.isTop
                              ? `hub-tr-top${Math.min(r.hang, 3)}`
                              : r.isBottom
                              ? `hub-tr-bot${Math.min(r.fromBottom + 1, 3)}`
                              : '';
                            const fillW = Math.min(100, Math.max(0, r.phanTramHT));
                            const barCls = r.daDat ? 'is-ok' : r.phanTramHT >= 70 ? 'is-warn' : 'is-bad';
                            return `
                              <tr class="${rowCls}">
                                <td style="text-align:center"><b>${esc(r.medalText)}</b></td>
                                <td class="hub-prog-cell">
                                  ${fillW > 0.2 ? `<div class="hub-prog-bar ${barCls}" style="width:${fillW}%"></div>` : ''}
                                  <div class="hub-prog-inner">
                                    <strong class="hub-link-nv" data-subj-open-nv="${esc(r.maNV)}">${esc(r.hoTen)}</strong>
                                    <div class="muted" style="font-size:0.72rem">id: ${esc(r.maNV)}${!r.duocGiao ? ' · Ko giao' : ''}</div>
                                  </div>
                                </td>
                                <td style="text-align:right;font-weight:800" class="${!isReadonly ? 'hub-editable-cell' : ''}" data-subj-edit-nv="${esc(r.maNV)}" data-subj-cur="${r.thucHien}">
                                  <div>${C.fmtNum(r.thucHien)}</div>
                                  <div class="hub-mobile-sub">/ ${C.fmtNum(r.targetCaNhan)}</div>
                                </td>
                                <td class="hub-col-desktop-only" style="text-align:right">${C.fmtNum(r.targetCaNhan)}</td>
                                <td class="hub-col-desktop-only" style="text-align:right;font-weight:700;color:${r.chenhLech >= -0.005 ? '#15803d' : '#dc2626'}">${r.chenhLech >= -0.005 ? `+${C.fmtNum(Math.max(0, r.chenhLech))}` : `-${C.fmtNum(r.conThieu)}`}</td>
                                <td class="hub-col-desktop-only" style="text-align:right">${C.fmtPct(r.tyTrongDongGop, 1)}</td>
                                <td style="text-align:center"><span class="hub-pill ${r.daDat ? 'ok' : r.phanTramHT >= 70 ? 'warn' : 'bad'}">${C.fmtPct(r.phanTramHT, 1)}${r.daDat ? ' ✓' : ''}</span></td>
                                <td class="hub-col-desktop-only" style="text-align:center"><button type="button" class="hub-nv-sk-btn" data-subj-dl-nv="${esc(r.maNV)}" title="Tải ảnh SK của ${esc(r.hoTen)}">${ico('download')}</button></td>
                              </tr>
                            `;
                          })
                          .join('')
                      : '<tr><td colspan="8" class="muted" style="text-align:center;padding:20px">Không có nhân viên nào khớp tìm kiếm.</td></tr>'
                  }
                </tbody>
              </table>
            </div>
          </div>
          <div class="modal-foot">
            <button type="button" class="btn btn-primary btn-sm" id="hub-subj-export-png-2">${ico('download')} Tải ảnh bảng môn</button>
            <button type="button" class="btn btn-ghost" id="hub-subj-modal-close-2">Đóng</button>
          </div>
        </div>
      `;

      const close = () => modal.classList.add('hidden');
      modal.querySelector('#hub-subj-modal-bg')?.addEventListener('click', close);
      modal.querySelector('#hub-subj-modal-close')?.addEventListener('click', close);
      modal.querySelector('#hub-subj-modal-close-2')?.addEventListener('click', close);
      modal.querySelector('#hub-subj-export-png')?.addEventListener('click', () => handleExportSubjectStaffImage(subjectIdx));
      modal.querySelector('#hub-subj-export-png-2')?.addEventListener('click', () => handleExportSubjectStaffImage(subjectIdx));

      const searchInp = modal.querySelector('#hub-subj-nv-search');
      if (searchInp) {
        searchInp.addEventListener('input', (e) => {
          searchQuery = e.target.value;
          const caret = e.target.selectionStart || searchQuery.length;
          renderBody();
          const nextInp = modal.querySelector('#hub-subj-nv-search');
          if (nextInp) {
            nextInp.focus();
            nextInp.setSelectionRange?.(caret, caret);
          }
        });
      }

      modal.querySelectorAll('[data-subj-open-nv]').forEach((node) => {
        node.addEventListener('click', () => {
          close();
          openStaffDetailModal(node.dataset.subjOpenNv);
        });
      });

      modal.querySelectorAll('[data-subj-dl-nv]').forEach((btn) => {
        btn.addEventListener('click', (e) => {
          e.stopPropagation();
          handleExportEmployeeHealthImage(btn.dataset.subjDlNv);
        });
      });

      if (!isReadonly) {
        modal.querySelectorAll('[data-subj-edit-nv]').forEach((cell) => {
          cell.addEventListener('click', async () => {
            const ma = cell.dataset.subjEditNv;
            const nvRow = bd.rows.find((x) => x.maNV === ma);
            const raw = prompt(
              `Nhập kết quả môn "${bd.tenMon}" cho ${nvRow?.hoTen || ma} (${ma}):\n• Gõ kèm dấu % (VD: 25%) để tự tính = Thực hiện ST (${C.fmtNum(bd.thucHienST)}) × %\n• Hoặc gõ số lượng/doanh thu trực tiếp:`,
              String(cell.dataset.subjCur || '0')
            );
            if (raw === null) return;
            const trimmed = raw.trim();
            const val =
              trimmed.includes('%') && bd.thucHienST > 0
                ? Math.round(((bd.thucHienST * C.num(trimmed)) / 100) * 10000) / 10000
                : C.num(trimmed);
            const secKey = hubState.realtime ? 'thiDuaNhanVienRealtime' : 'thiDuaNhanVien';
            const ok = await saveDaySections(
              { [secKey]: { [bd.khoaMon]: { [ma]: val } } },
              { mergeNestedMaps: true, successMsg: `Đã lưu môn ${bd.tenMon} cho ${nvRow?.hoTen || ma}.` }
            );
            if (ok) openSubjectDetailModal(subjectIdx);
          });
        });
      }
    };

    modal.classList.remove('hidden');
    renderBody();
  }

  function openStaffDetailModal(maNV) {
    const C = window.DMXHubCore;
    const rk = C.computeEmployeeRanking(hubState.duLieu, hubState.caiDat, { realtime: hubState.realtime });
    const nv = rk.rows.find((r) => r.maNV === maNV || r.maKey === C.normalizeMaNV(maNV));
    if (!nv) return;

    const isReadonly = window.state?.user?.role === 'user';
    let modal = el('hub-nv-detail-modal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'hub-nv-detail-modal';
      modal.className = 'modal';
      document.body.appendChild(modal);
    }

    const sortedSubjects = [...(nv.chiTietMon || [])].sort(
      (a, b) => b.phanTramHT - a.phanTramHT || a.tenMon.localeCompare(b.tenMon, 'vi')
    );
    const mucSK = nv.diemSucKhoe >= 95 ? 'KHỎE' : nv.diemSucKhoe >= 75 ? 'TRUNG BÌNH' : 'CẦN BỨT TỐC';
    const tierTag = nv.isTop ? `TOP ${nv.hang}` : nv.isBottom ? 'CẦN ĐẨY SỐ' : `HẠNG #${nv.hang}/${rk.totalStaff}`;
    const skColor = nv.diemSucKhoe >= 95 ? '#15803D' : nv.diemSucKhoe >= 75 ? '#B45309' : '#DC2626';
    const storeUpper = String(hubState.storeName || hubState.storeCode || 'ĐIỆN MÁY XANH').toUpperCase();
    const subDon = (nv.gioCongTaiST > 0 || nv.gioCongHoTro > 0)
      ? `ST: ${C.fmtNum(nv.gioCongTaiST)}h · HT: ${C.fmtNum(nv.gioCongHoTro)}h`
      : `Hạng #${nv.hang}/${rk.totalStaff} siêu thị`;

    const allRows = Array.isArray(rk.rows) && rk.rows.length ? rk.rows : [nv];
    const nStaff = allRows.length;
    const tbDTQD = allRows.reduce((s, r) => s + C.num(r.dtQD), 0) / nStaff;
    const rowsWithTarget = allRows.filter((r) => r.phanTramHTDT !== null && r.phanTramHTDT !== undefined);
    const tbPTTarget = rowsWithTarget.length
      ? rowsWithTarget.reduce((s, r) => s + C.num(r.phanTramHTDT), 0) / rowsWithTarget.length
      : (rk.targetMoiNV > 0 ? (tbDTQD / rk.targetMoiNV) * 100 : 0);
    const tbSoBill = allRows.reduce((s, r) => s + C.num(r.soLuong), 0) / nStaff;
    const tbTiTrong = allRows.reduce((s, r) => s + C.num(r.phanTramTiTrong), 0) / nStaff;
    const rowsWithGio = allRows.filter((r) => C.num(r.gioCongTaiST) > 0);
    const tbGioST = rowsWithGio.length
      ? rowsWithGio.reduce((s, r) => s + C.num(r.gioCongTaiST), 0) / rowsWithGio.length
      : 0;
    const showGioCong = !hubState.realtime && (C.num(nv.gioCongTaiST) > 0 || tbGioST > 0);

    const ptTargetVal = nv.phanTramHTDT !== null && nv.phanTramHTDT !== undefined ? C.num(nv.phanTramHTDT) : null;
    const ptTargetStr = ptTargetVal !== null ? C.fmtPct(ptTargetVal) : '--';
    const dtUp = C.num(nv.dtQD) >= tbDTQD;
    const billUp = C.num(nv.soLuong) >= tbSoBill;
    const ttUp = C.num(nv.phanTramTiTrong) >= tbTiTrong;
    const gioUp = C.num(nv.gioCongTaiST) >= tbGioST;
    const skBg = nv.diemSucKhoe >= 95 ? '#ECFDF5' : nv.diemSucKhoe >= 75 ? '#FFFBEB' : '#FEF2F2';
    const skBorder = nv.diemSucKhoe >= 95 ? '#86EFAC' : nv.diemSucKhoe >= 75 ? '#FDE68A' : '#FECACA';

    const renderUniformCard = ({ title, mainVal, subVal, bg, border, accent, valColor, solidGreen = false }) => `
      <div style="background:${solidGreen ? 'linear-gradient(180deg,#16A34A,#0F683B)' : bg};border:1.2px solid ${border};${solidGreen ? '' : `border-left:4px solid ${accent};`}border-radius:11px;padding:10px 8px;text-align:center;min-width:0;display:flex;flex-direction:column;justify-content:center;min-height:92px">
        <div style="font-size:10.5px;font-weight:800;color:${solidGreen ? 'rgba(255,255,255,0.94)' : '#475569'};white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${esc(title)}</div>
        <div style="font-size:23px;font-weight:900;margin:4px 0;line-height:1.12;color:${solidGreen ? '#FFFFFF' : valColor};white-space:nowrap">${esc(mainVal)}</div>
        <div style="font-size:10.5px;font-weight:700;color:${solidGreen ? 'rgba(255,255,255,0.92)' : '#475569'};white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${esc(subVal)}</div>
      </div>
    `;

    const sixCardsHtml = `
      <div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:9px;margin-bottom:12px">
        ${renderUniformCard({
          title: hubState.realtime ? '💰 DT QĐ REALTIME' : '💰 DT QĐ & TARGET',
          mainVal: rk.targetMoiNV > 0 ? `${C.fmtNum(nv.dtQD)} tr · ${ptTargetStr}` : `${C.fmtNum(nv.dtQD)} tr`,
          subVal: rk.targetMoiNV > 0
            ? `MT ${C.fmtNum(rk.targetMoiNV)} tr · ${dtUp ? '↑' : '↓'} TB ${C.fmtNum(tbDTQD)} tr`
            : `${dtUp ? '↑' : '↓'} TB ${C.fmtNum(tbDTQD)} tr`,
          solidGreen: true,
          border: '#16A34A',
          accent: '#16A34A',
          valColor: '#FFFFFF',
        })}
        ${renderUniformCard({
          title: '💚 ĐIỂM SỨC KHỎE',
          mainVal: C.fmtPct(nv.diemSucKhoe),
          subVal: `Mức: ${mucSK}`,
          bg: skBg,
          border: skBorder,
          accent: skColor,
          valColor: skColor,
        })}
        ${renderUniformCard({
          title: '🏆 MÔN THI ĐUA ĐẠT',
          mainVal: `${nv.soMonDat}/${nv.tongMonGiao}`,
          subVal: `TB % HT môn: ${C.fmtPct(nv.phanTramHTTB)}`,
          bg: '#EFF6FF',
          border: '#BFDBFE',
          accent: '#2563EB',
          valColor: '#1D4ED8',
        })}
        ${renderUniformCard({
          title: '🧾 SỐ LƯỢT BILL',
          mainVal: C.fmtNum(nv.soLuong, 0),
          subVal: `${billUp ? '↑' : '↓'} TB ${C.fmtNum(tbSoBill, 0)} bill`,
          bg: '#FFF7ED',
          border: '#FED7AA',
          accent: '#EA580C',
          valColor: '#9A3412',
        })}
        ${renderUniformCard({
          title: '📊 % TỈ TRỌNG / QĐ',
          mainVal: C.fmtPct(nv.phanTramTiTrong),
          subVal: `${ttUp ? '↑' : '↓'} TB ${C.fmtPct(tbTiTrong)}`,
          bg: '#F5F3FF',
          border: '#DDD6FE',
          accent: '#7C3AED',
          valColor: '#5B21B6',
        })}
        ${
          !hubState.realtime
            ? renderUniformCard({
                title: '⏱️ GIỜ CÔNG TẠI ST',
                mainVal: `${C.fmtNum(nv.gioCongTaiST, 1)} giờ`,
                subVal: C.num(nv.gioCongHoTro) > 0
                  ? `${gioUp ? '↑' : '↓'} TB ${C.fmtNum(tbGioST, 1)}h · HT +${C.fmtNum(nv.gioCongHoTro, 1)}h`
                  : `${gioUp ? '↑' : '↓'} TB ${C.fmtNum(tbGioST, 1)}h`,
                bg: '#ECFEFF',
                border: '#A5F3FC',
                accent: '#0891B2',
                valColor: '#0E7490',
              })
            : renderUniformCard({
                title: '🏅 XẾP HẠNG SIÊU THỊ',
                mainVal: `#${nv.hang}/${rk.totalStaff}`,
                subVal: tierTag,
                bg: '#ECFEFF',
                border: '#A5F3FC',
                accent: '#0891B2',
                valColor: '#0E7490',
              })
        }
      </div>
    `;

    modal.classList.remove('hidden');
    modal.innerHTML = `
      <div class="modal-backdrop" id="hub-nv-modal-bg"></div>
      <div class="modal-dialog modal-lg" style="overflow:hidden;border-radius:14px;max-width:min(760px,calc(100vw - 16px));width:100%">
        <div style="background:linear-gradient(90deg,#0B3B8C,#1E56C5);border-bottom:4px solid #FFD914;padding:12px 14px;display:flex;align-items:flex-start;justify-content:space-between;gap:10px">
          <div style="min-width:0;flex:1">
            <div style="font-size:11px;font-weight:700;color:#BFDBFE;letter-spacing:0.3px">${esc(storeUpper)}  •  Ngày ${esc(hubState.ngay)}</div>
            <h3 style="margin:3px 0 4px;font-size:18px;font-weight:800;color:#FFFFFF;line-height:1.25;word-break:break-word">HỒ SƠ SỨC KHỎE: ${esc(String(nv.hoTen || nv.maNV).toUpperCase())}</h3>
            <div style="font-size:11.5px;font-weight:600;color:#FEF08A;line-height:1.35">MSNV: ${esc(nv.maNV)}  •  ${esc(tierTag)}  •  ${hubState.realtime ? 'Realtime' : 'Lũy kế'}  •  ${esc(mucSK)}</div>
          </div>
          <div class="hub-btn-row" style="flex-wrap:nowrap;flex-shrink:0;gap:6px">
            <button type="button" class="btn btn-sm hub-modal-head-dl" id="hub-nv-export-sk" style="background:#FFD914;color:#0F172A;font-weight:800;border:none;white-space:nowrap;padding:6px 10px">${ico('download')} Tải ảnh SK</button>
            <button type="button" class="icon-btn" id="hub-nv-modal-close" aria-label="Đóng" style="color:#FFFFFF;background:rgba(255,255,255,0.15)">&times;</button>
          </div>
        </div>
        <div class="modal-body" style="background:#F4F6F9;padding:12px">
          ${sixCardsHtml}

          ${!isReadonly ? '<p class="muted hub-modal-hint" style="margin:0 0 8px;color:#475569;font-size:12px">Bấm vào dòng môn thi đua bất kỳ để nhập % đóng góp hoặc số thực hiện của nhân viên này (giống hệt trên App iOS).</p>' : ''}
          <div style="background:#FFFFFF;border:1px solid #CBD5E1;border-radius:12px;overflow:hidden">
            <div style="background:#FFD914;color:#0F172A;font-weight:800;font-size:12px;display:grid;grid-template-columns:26px minmax(0,1fr) auto auto;gap:6px;align-items:center;padding:9px 10px">
              <span style="text-align:center">#</span>
              <span>Môn thi đua</span>
              <span style="text-align:right;white-space:nowrap">TH / Target</span>
              <span style="text-align:right;white-space:nowrap">% HT</span>
            </div>
            ${
              sortedSubjects.length
                ? sortedSubjects
                    .map((m, idx) => {
                      const pct = C.num(m.phanTramHT);
                      const ok = Boolean(m.daDat) || pct >= 99.995;
                      const diff = C.num(m.thucHien) - C.num(m.targetCaNhan);
                      const fillW = Math.min(82, Math.max(0, pct * 0.82));
                      const barBg = ok ? '#BBF7D0' : pct >= 70 ? '#FDE68A' : pct >= 40 ? '#BFDBFE' : '#FECACA';
                      const pillBg = ok ? '#DCFCE7' : pct >= 70 ? '#FEF3C7' : '#FEE2E2';
                      const pillFg = ok ? '#14532D' : pct >= 70 ? '#92400E' : '#991B1B';
                      const rowBg = idx % 2 === 0 ? '#FFFFFF' : '#FBFDFF';
                      return `
                        <div data-score-mon="${esc(m.khoaMon)}" data-score-ten="${esc(m.tenMon)}" data-score-st="${m.thucHienMonST}" data-score-cur="${m.thucHien}" style="position:relative;display:grid;grid-template-columns:26px minmax(0,1fr) auto auto;gap:6px;align-items:center;padding:9px 10px;background:${rowBg};border-top:1px solid #E2E8F0;${!isReadonly ? 'cursor:pointer;' : ''}">
                          ${fillW > 0.2 ? `<div style="position:absolute;left:0;top:4px;bottom:4px;width:${fillW}%;background:${barBg};border-radius:7px;pointer-events:none;z-index:0"></div>` : ''}
                          <span style="position:relative;z-index:1;text-align:center;font-weight:700;font-size:12.5px;color:#475569">${idx + 1}</span>
                          <div style="position:relative;z-index:1;min-width:0;padding-right:2px">
                            <div style="font-weight:800;font-size:13.5px;color:#0F172A;line-height:1.25;overflow-wrap:break-word">${esc(m.tenMon)}</div>
                            <div style="font-size:10.5px;font-weight:600;color:#64748B;margin-top:1px">${m.loaiChiTieu === 'SL' ? 'Số lượng (SL)' : 'Doanh thu (DT)'}</div>
                          </div>
                          <div style="position:relative;z-index:1;text-align:right;white-space:nowrap">
                            <div style="font-weight:900;font-size:14.5px;color:#0F172A;line-height:1.2">${C.fmtNum(m.thucHien)} / ${C.fmtNum(m.targetCaNhan)}</div>
                            <div style="font-size:10.5px;font-weight:700;color:${diff >= -0.005 ? '#15803D' : '#DC2626'};margin-top:1px">${diff >= -0.005 ? 'Đã đạt ✓' : `Thiếu ${C.fmtNum(Math.abs(diff))}`}</div>
                          </div>
                          <div style="position:relative;z-index:1;text-align:right;white-space:nowrap">
                            <span style="display:inline-block;padding:4px 8px;border-radius:999px;background:${pillBg};color:${pillFg};font-weight:900;font-size:13px">${C.fmtPct(pct)}${ok ? ' ✓' : ''}</span>
                          </div>
                        </div>
                      `;
                    })
                    .join('')
                : '<div class="muted" style="text-align:center;padding:20px">Chưa có môn thi đua nào có Target.</div>'
            }
          </div>
          <div style="text-align:center;font-weight:800;font-size:13px;color:#0F3073;margin-top:12px">${esc(storeUpper)}</div>
        </div>
        <div class="modal-foot">
          <button type="button" class="btn btn-primary btn-sm" id="hub-nv-export-sk-2">${ico('download')} Tải ảnh Sức khỏe PNG</button>
          <button type="button" class="btn btn-ghost" id="hub-nv-modal-close-2">Đóng</button>
        </div>
      </div>
    `;

    const close = () => modal.classList.add('hidden');
    modal.querySelector('#hub-nv-modal-bg')?.addEventListener('click', close);
    modal.querySelector('#hub-nv-modal-close')?.addEventListener('click', close);
    modal.querySelector('#hub-nv-modal-close-2')?.addEventListener('click', close);
    modal.querySelector('#hub-nv-export-sk')?.addEventListener('click', () => handleExportEmployeeHealthImage(nv.maNV));
    modal.querySelector('#hub-nv-export-sk-2')?.addEventListener('click', () => handleExportEmployeeHealthImage(nv.maNV));

    if (!isReadonly) {
      modal.querySelectorAll('[data-score-mon]').forEach((rowEl) => {
        rowEl.addEventListener('click', async () => {
          const khoa = rowEl.dataset.scoreMon;
          const ten = rowEl.dataset.scoreTen;
          const tongST = C.num(rowEl.dataset.scoreSt);
          const raw = prompt(
            `Nhập kết quả môn "${ten}" cho ${nv.hoTen} (${nv.maNV}):\n• Gõ kèm dấu % (VD: 25%) để tự tính = Thực hiện ST (${C.fmtNum(tongST)}) × %\n• Hoặc gõ số lượng/doanh thu trực tiếp:`,
            String(rowEl.dataset.scoreCur || '0')
          );
          if (raw === null) return;
          const trimmed = raw.trim();
          const val = trimmed.includes('%') && tongST > 0
            ? Math.round(((tongST * C.num(trimmed)) / 100) * 10000) / 10000
            : C.num(trimmed);
          const secKey = hubState.realtime ? 'thiDuaNhanVienRealtime' : 'thiDuaNhanVien';
          const ok = await saveDaySections(
            { [secKey]: { [khoa]: { [nv.maNV]: val } } },
            { mergeNestedMaps: true, successMsg: `Đã lưu môn ${ten} cho ${nv.hoTen}.` }
          );
          if (ok) openStaffDetailModal(nv.maNV);
        });
      });
    }
  }

  async function handleExportReportImage() {
    const C = window.DMXHubCore;
    let type = hubState.realtime ? 'thi_dua_realtime' : 'thi_dua_luyke';
    let activeDot = null;
    if (hubState.activeTab === 'competition' && hubState.compSubTab === 'tracked') {
      const dsDot = Array.isArray(hubState.caiDat?.danhSachDotThiDua) ? hubState.caiDat.danhSachDotThiDua : [];
      const activeDotId = hubState.selectedDotId || hubState.caiDat?.idDotThiDuaDangChon || dsDot[0]?.id || '';
      activeDot = dsDot.find((d) => String(d.id) === String(activeDotId)) || dsDot[0] || null;
      if (activeDot) type = 'theo_doi_mon';
    } else if (hubState.activeTab === 'staff') {
      type =
        hubState.staffSubTab === 'health'
          ? 'suc_khoe_doi_ngu'
          : hubState.realtime
          ? 'xep_hang_nv_realtime'
          : 'xep_hang_nv_luyke';
    }
    toast('⏳ Đang dựng ảnh báo cáo chuẩn App iOS...');
    const blob = await C.renderReportCanvasBlob({
      type,
      storeName: hubState.activeStore?.ten_sieu_thi || 'ĐMX Hub',
      ngay: hubState.ngay,
      capNhatLuc: hubState.duLieu?.capNhatLuc || '',
      duLieu: hubState.duLieu,
      caiDat: hubState.caiDat,
      monthDays: hubState.monthDays,
      activeDot,
      sortMode: hubState.compSort,
      onlyTracked: hubState.compOnlyTracked,
      groupEnabled: hubState.compGroupEnabled,
    });
    if (!blob) return;

    const filename = `${type}_${hubState.ngay || 'homnay'}.png`;
    const file = new File([blob], filename, { type: 'image/png' });
    if (hubState.effectiveShell === 'pwa' && navigator.canShare && navigator.canShare({ files: [file] })) {
      try {
        await navigator.share({ files: [file], title: filename });
        return;
      } catch {}
    }

    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 5000);
    toast('🖼️ Đã tải ảnh báo cáo PNG!');
  }

  function openClearDataModal() {
    if (!hubState.activeStore) return;
    const ngay = hubState.ngay || new Date().toISOString().slice(0, 10);
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(ngay);
    const ngayVN = m ? `${m[3]}/${m[2]}/${m[1]}` : ngay;
    const storeName = hubState.activeStore?.ten_sieu_thi || 'Siêu thị';

    const items = [
      {
        scope: 'dt_rt',
        icon: '🗑️',
        title: 'Xóa Doanh thu Realtime',
        desc: `Chỉ xóa Doanh thu Realtime của ngày ${ngayVN}.`,
        danger: false,
      },
      {
        scope: 'dt_lk',
        icon: '🗑️',
        title: 'Xóa Doanh thu Lũy kế',
        desc: `Xóa sạch Doanh thu Lũy kế toàn bộ tháng chứa ngày ${ngayVN}.`,
        danger: false,
      },
      {
        scope: 'td_rt',
        icon: '🗑️',
        title: 'Xóa Thi đua Realtime',
        desc: `Xóa Thi đua ngành hàng & Thi đua NV Realtime của ngày ${ngayVN}.`,
        danger: false,
      },
      {
        scope: 'td_lk',
        icon: '🗑️',
        title: 'Xóa Thi đua Lũy kế',
        desc: `Xóa Thi đua ngành hàng & Thi đua NV Lũy kế toàn bộ tháng chứa ngày ${ngayVN}.`,
        danger: false,
      },
      {
        scope: 'nv',
        icon: '🗑️',
        title: 'Xóa Doanh thu & Thi đua Nhân viên',
        desc: `Xóa sạch Doanh thu, Sức khỏe 27 điểm và Thi đua Nhân viên toàn tháng chứa ngày ${ngayVN}.`,
        danger: false,
      },
      {
        scope: 'all',
        icon: '🔥',
        title: 'Xóa TẤT CẢ dữ liệu đã quét',
        desc: `Xóa sạch Doanh thu (LK & RT), Thi đua (LK & RT) và toàn bộ Nhân viên / Sức khỏe của tháng chứa ngày ${ngayVN}.`,
        danger: true,
      },
    ];

    const overlay = document.createElement('div');
    overlay.className = 'hub-modal-backdrop';
    overlay.innerHTML = `
      <div class="hub-modal-card hub-clear-modal" role="dialog" aria-modal="true">
        <div class="hub-modal-head">
          <div>
            <h3 style="margin:0">🗑️ Xóa dữ liệu — ${esc(storeName)}</h3>
            <p class="muted" style="margin:4px 0 0;font-size:.82rem">Ngày ${esc(ngayVN)} • Xóa xong tự đồng bộ 2 chiều sang App iOS &amp; Bot LINE</p>
          </div>
          <button type="button" class="icon-btn" id="btn-close-clear-modal" aria-label="Đóng">&times;</button>
        </div>
        <div class="hub-clear-list">
          ${items
            .map(
              (it) => `
            <button type="button" class="hub-clear-opt${it.danger ? ' is-all' : ''}" data-clear-scope="${it.scope}">
              <span class="hub-clear-opt-title">${it.icon} ${esc(it.title)}</span>
              <span class="hub-clear-opt-desc">${esc(it.desc)}</span>
            </button>`
            )
            .join('')}
        </div>
      </div>
    `;
    document.body.appendChild(overlay);

    const closeModal = () => overlay.remove();
    overlay.querySelector('#btn-close-clear-modal')?.addEventListener('click', closeModal);
    overlay.addEventListener('click', (e) => {
      if (e.target === overlay) closeModal();
    });

    overlay.querySelectorAll('[data-clear-scope]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const scope = btn.dataset.clearScope;
        const item = items.find((x) => x.scope === scope);
        if (!item) return;
        if (!confirm(`Xác nhận: ${item.title}?\n\n${item.desc}`)) return;

        btn.disabled = true;
        try {
          const res = await window.apiFetch('/api/hub/day', {
            method: 'DELETE',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              store_id: hubState.activeStore.id,
              ngay,
              scope,
            }),
          });
          clearOfflineSnapshots();
          if (res?.dataset) {
            hubState.duLieu = res.dataset.du_lieu || {};
            hubState.monthDays = res.dataset.month_days || {};
            hubState.dataVersion = Number(res.dataset.data_version || 0);
            hubState.availableDates = res.dataset.available_dates || [];
          }
          if (scope === 'td_lk' || scope === 'all') {
            if (hubState.caiDat) hubState.caiDat.monThiDuaTheoDoiLuyKe = [];
          }
          closeModal();
          toast(`✅ Đã ${item.title.toLowerCase()} và đồng bộ lên hệ thống!`);
          renderHubWorkspace();
        } catch (err) {
          btn.disabled = false;
          toast(err.message || 'Không thể xóa dữ liệu.');
        }
      });
    });
  }

  function shiftDate(ymd, deltaDays) {
    const d = /^\d{4}-\d{2}-\d{2}$/.test(ymd) ? new Date(`${ymd}T00:00:00Z`) : new Date();
    d.setUTCDate(d.getUTCDate() + deltaDays);
    return d.toISOString().slice(0, 10);
  }

  function openGroupConfigModal() {
    const C = window.DMXHubCore;
    const isReadonly = hubState.mode === 'staff_personal';
    const COLOR_OPTIONS = [
      { id: 'xanh_duong', label: 'Xanh dương', hex: '#1d4ed8' },
      { id: 'vang_cam', label: 'Vàng cam', hex: '#b45309' },
      { id: 'xanh_la', label: 'Xanh lá', hex: '#0f5132' },
      { id: 'tim', label: 'Tím', hex: '#6d28d9' },
      { id: 'do_san_ho', label: 'Đỏ san hô', hex: '#be123c' },
      { id: 'xanh_ngoc', label: 'Xanh ngọc', hex: '#0f766e' },
      { id: 'xam', label: 'Xám', hex: '#475569' },
    ];

    const td = C.computeCompetitionBoard(hubState.duLieu, hubState.caiDat, hubState.ngay, {
      realtime: hubState.realtime,
      sortMode: 'name_az',
      onlyTracked: false,
    });

    let enabled = hubState.compGroupEnabled;
    let groups = (td.groupsDef || []).map((g) => ({
      id: String(g.id),
      ten: String(g.ten || g.tenNhom || 'Nhóm mới'),
      maMau: String(g.maMau || g.mauSac || 'xanh_duong'),
    }));
    const assignMap = {};
    for (const r of td.rows || []) {
      const sk = (r.subjectKey || C.normalizeSubjectKey(r.tenNganhHangGoc) || r.key).toUpperCase();
      assignMap[sk] = r.groupId || '';
    }

    const oldModal = document.getElementById('hub-group-config-modal');
    if (oldModal) oldModal.remove();

    const overlay = document.createElement('div');
    overlay.id = 'hub-group-config-modal';
    overlay.className = 'hub-modal-backdrop';

    const renderModalBody = () => {
      const groupOpts = (selectedId) =>
        `<option value="">— Chưa phân nhóm —</option>` +
        groups
          .map((g) => `<option value="${esc(g.id)}"${g.id === selectedId ? ' selected' : ''}>${esc(g.ten)}</option>`)
          .join('');

      overlay.innerHTML = `
        <div class="hub-modal-box hub-group-modal-box">
          <div class="modal-head">
            <div>
              <h3>Chia nhóm môn thi đua &amp; Màu sắc</h3>
              <span class="muted">Đồng bộ trực tiếp 2 chiều giữa Web 275 và App iOS</span>
            </div>
            <button type="button" class="icon-btn" id="btn-close-group-modal" aria-label="Đóng">&times;</button>
          </div>

          <div class="hub-group-modal-body">
            <label class="hub-group-toggle-row">
              <input type="checkbox" id="chk-group-enabled"${enabled ? ' checked' : ''} />
              <strong>Bật hiển thị bảng thi đua theo nhóm ngành hàng</strong>
            </label>

            <div class="hub-group-section-head">
              <strong>1. Danh sách Nhóm &amp; Màu (${groups.length})</strong>
              ${
                !isReadonly
                  ? `<button type="button" class="btn btn-ghost btn-sm" id="btn-group-add" style="flex-shrink:0;white-space:nowrap">+ Thêm nhóm</button>`
                  : ''
              }
            </div>

            <div class="hub-group-def-list">
              ${groups
                .map(
                  (g, gi) => `
                    <div class="hub-group-def-item" data-gi="${gi}">
                      <div class="hub-group-def-top">
                        <input type="text" class="hub-input-sm hub-group-name-inp" data-gi="${gi}" value="${esc(g.ten)}" placeholder="Tên nhóm..." ${isReadonly ? 'disabled' : ''} />
                        ${
                          !isReadonly && groups.length > 1
                            ? `<button type="button" class="btn btn-danger-outline btn-xs hub-group-del-btn" data-gi="${gi}" title="Xóa nhóm">Xóa</button>`
                            : ''
                        }
                      </div>
                      <div class="hub-color-swatches">
                        ${COLOR_OPTIONS.map(
                          (c) => `
                            <button type="button" class="hub-color-dot${g.maMau === c.id ? ' active' : ''}" data-gi="${gi}" data-color="${c.id}" title="${c.label}" style="background:${c.hex}" ${isReadonly ? 'disabled' : ''}></button>
                          `
                        ).join('')}
                      </div>
                    </div>
                  `
                )
                .join('')}
            </div>

            <div class="hub-group-section-head" style="margin-top:12px">
              <strong>2. Phân bổ từng môn vào nhóm (${(td.rows || []).length} môn)</strong>
            </div>

            <div class="hub-group-assign-list">
              ${(td.rows || [])
                .map((r) => {
                  const sk = (r.subjectKey || C.normalizeSubjectKey(r.tenNganhHangGoc) || r.key).toUpperCase();
                  return `
                    <div class="hub-group-assign-row">
                      <span class="hub-group-subj-lbl">${r.isStarred ? '★ ' : ''}${esc(r.tenNganhHang)}</span>
                      <select class="hub-select hub-group-assign-sel" data-sk="${esc(sk)}" ${isReadonly ? 'disabled' : ''}>
                        ${groupOpts(assignMap[sk] || '')}
                      </select>
                    </div>
                  `;
                })
                .join('')}
            </div>
          </div>

          <div class="hub-modal-footer">
            <button type="button" class="btn btn-ghost btn-sm" id="btn-cancel-group-modal">Hủy</button>
            ${
              !isReadonly
                ? `<button type="button" class="btn btn-primary btn-sm" id="btn-save-group-modal">Lưu chia nhóm</button>`
                : `<button type="button" class="btn btn-primary btn-sm" id="btn-apply-group-toggle">Áp dụng chế độ xem</button>`
            }
          </div>
        </div>
      `;

      overlay.querySelector('#btn-close-group-modal')?.addEventListener('click', () => overlay.remove());
      overlay.querySelector('#btn-cancel-group-modal')?.addEventListener('click', () => overlay.remove());
      overlay.querySelector('#chk-group-enabled')?.addEventListener('change', (e) => {
        enabled = Boolean(e.target.checked);
      });
      overlay.querySelectorAll('.hub-group-name-inp').forEach((inp) => {
        inp.addEventListener('input', (e) => {
          const i = Number(inp.dataset.gi);
          if (groups[i]) groups[i].ten = e.target.value;
        });
      });
      overlay.querySelectorAll('.hub-color-dot').forEach((dot) => {
        dot.addEventListener('click', () => {
          const i = Number(dot.dataset.gi);
          if (groups[i]) {
            groups[i].maMau = dot.dataset.color;
            renderModalBody();
          }
        });
      });
      overlay.querySelectorAll('.hub-group-del-btn').forEach((btn) => {
        btn.addEventListener('click', () => {
          const i = Number(btn.dataset.gi);
          if (!groups[i]) return;
          const delId = groups[i].id;
          groups.splice(i, 1);
          for (const k of Object.keys(assignMap)) {
            if (assignMap[k] === delId) assignMap[k] = '';
          }
          renderModalBody();
        });
      });
      overlay.querySelector('#btn-group-add')?.addEventListener('click', () => {
        const nextColor = COLOR_OPTIONS[groups.length % COLOR_OPTIONS.length].id;
        groups.push({ id: `nhom_${Date.now()}`, ten: `NHÓM MỚI ${groups.length + 1}`, maMau: nextColor });
        renderModalBody();
      });
      overlay.querySelectorAll('.hub-group-assign-sel').forEach((sel) => {
        sel.addEventListener('change', (e) => {
          assignMap[sel.dataset.sk] = e.target.value || '';
        });
      });
      overlay.querySelector('#btn-apply-group-toggle')?.addEventListener('click', () => {
        hubState.compGroupEnabled = enabled;
        overlay.remove();
        renderHubWorkspace();
      });
      overlay.querySelector('#btn-save-group-modal')?.addEventListener('click', async () => {
        const cleanGroups = groups
          .map((g) => ({ id: g.id, ten: String(g.ten || '').trim() || 'Nhóm thi đua', maMau: g.maMau || 'xanh_duong' }))
          .filter((g) => g.id);
        const cleanPhanNhom = {};
        for (const [k, gid] of Object.entries(assignMap)) {
          if (gid && cleanGroups.some((g) => g.id === gid)) {
            cleanPhanNhom[k] = gid;
          }
        }
        hubState.compGroupEnabled = enabled;
        overlay.remove();
        await saveDaySections(null, {
          caiDatPatch: {
            nhomMonThiDua: cleanGroups,
            phanNhomMonThiDua: cleanPhanNhom,
            batHienThiTheoNhomThiDua: enabled,
          },
          successMsg: `Đã lưu ${cleanGroups.length} nhóm thi đua & đồng bộ App!`,
        });
      });
    };

    overlay.addEventListener('click', (e) => {
      if (e.target === overlay) overlay.remove();
    });
    renderModalBody();
    document.body.appendChild(overlay);
  }

  function bindHubEvents(root) {
    const C = window.DMXHubCore;

    root.querySelectorAll('[data-hub-tab]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const t = btn.dataset.hubTab;
        window.location.hash = `#hub-${t}`;
      });
    });

    root.querySelector('#hub-store-select')?.addEventListener('change', async (e) => {
      const sid = e.target.value;
      await window.apiFetch('/api/hub/stores', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: 'select', store_id: sid }),
      }).catch(() => {});
      await loadHubBootstrap({ storeId: sid, ngay: hubState.ngay });
    });

    root.querySelector('#btn-hub-rename-store')?.addEventListener('click', async () => {
      const st = hubState.activeStore;
      if (!st) return;
      const tenMoi = prompt('Nhập Tên hiển thị mới cho siêu thị:', st.ten_sieu_thi || '');
      if (!tenMoi || !tenMoi.trim()) return;
      const maMoi = prompt('Nhập Mã siêu thị (giữ nguyên nếu không đổi):', st.ma_sieu_thi || '');
      if (!maMoi || !maMoi.trim()) return;
      try {
        await window.apiFetch('/api/hub/stores', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            action: 'rename',
            store_id: st.id,
            ma_sieu_thi: maMoi.trim(),
            ten_sieu_thi: tenMoi.trim(),
          }),
        });
        toast('Đã đổi tên siêu thị!');
        await loadHubBootstrap({ storeId: st.id, ngay: hubState.ngay });
      } catch (err) {
        toast(err.message);
      }
    });

    root.querySelector('#btn-hub-add-store')?.addEventListener('click', async () => {
      const ma = prompt('Nhập Mã siêu thị mới (VD: 275QT, 512ST):');
      if (!ma || !ma.trim()) return;
      const ten = prompt('Nhập Tên hiển thị của siêu thị:', `ĐMX ${ma.trim().toUpperCase()}`);
      if (!ten || !ten.trim()) return;
      try {
        const res = await window.apiFetch('/api/hub/stores', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ action: 'create', ma_sieu_thi: ma.trim(), ten_sieu_thi: ten.trim() }),
        });
        toast('Đã thêm siêu thị mới!');
        await loadHubBootstrap({ storeId: res.store_id });
      } catch (err) {
        toast(err.message);
      }
    });

    root.querySelector('#hub-date-input')?.addEventListener('change', (e) => {
      if (e.target.value) loadHubBootstrap({ storeId: hubState.activeStore?.id, ngay: e.target.value });
    });
    root.querySelector('#btn-hub-prev-day')?.addEventListener('click', () => {
      loadHubBootstrap({ storeId: hubState.activeStore?.id, ngay: shiftDate(hubState.ngay, -1) });
    });
    root.querySelector('#btn-hub-next-day')?.addEventListener('click', () => {
      loadHubBootstrap({ storeId: hubState.activeStore?.id, ngay: shiftDate(hubState.ngay, 1) });
    });

    root.querySelectorAll('[data-hub-rt]').forEach((btn) => {
      btn.addEventListener('click', () => {
        hubState.realtime = btn.dataset.hubRt === '1';
        if (hubState.activeTab === 'competition') {
          hubState.compSubTab = 'store';
        }
        renderHubWorkspace();
      });
    });

    // Dropdown "Thao tác" trên Hub context bar
    const actionBtn = root.querySelector('#btn-hub-actions-toggle');
    const actionDrop = root.querySelector('#hub-action-dropdown');
    const closeActionMenu = () => {
      hubState.actionMenuOpen = false;
      actionDrop?.classList.add('hidden');
      actionBtn?.setAttribute('aria-expanded', 'false');
    };
    actionBtn?.addEventListener('click', (e) => {
      e.stopPropagation();
      hubState.actionMenuOpen = !hubState.actionMenuOpen;
      actionDrop?.classList.toggle('hidden', !hubState.actionMenuOpen);
      actionBtn.setAttribute('aria-expanded', hubState.actionMenuOpen ? 'true' : 'false');
    });
    if (actionDrop) {
      const onOutside = (e) => {
        if (!root.contains(actionDrop)) {
          document.removeEventListener('click', onOutside);
          return;
        }
        if (hubState.actionMenuOpen && !e.target.closest('#hub-action-menu')) {
          closeActionMenu();
        }
      };
      document.addEventListener('click', onOutside);
    }

    root.querySelector('#btn-hub-refresh')?.addEventListener('click', () => {
      closeActionMenu();
      clearOfflineSnapshots();
      loadHubBootstrap({ storeId: hubState.activeStore?.id, ngay: hubState.ngay, forceSync: true });
    });
    root.querySelector('#btn-hub-clear-data')?.addEventListener('click', () => {
      closeActionMenu();
      openClearDataModal();
    });
    root.querySelector('#btn-hub-export-png')?.addEventListener('click', () => {
      closeActionMenu();
      handleExportReportImage();
    });
    root.querySelector('#btn-hub-export-xlsx')?.addEventListener('click', () => {
      closeActionMenu();
      try {
        C.exportHubWorkbookXlsx({
          storeName: hubState.activeStore?.ten_sieu_thi || 'DMX',
          ngay: hubState.ngay,
          duLieu: hubState.duLieu,
          caiDat: hubState.caiDat,
        });
        toast('Đã xuất file báo cáo Excel (.xlsx)!');
      } catch (err) {
        toast(err.message);
      }
    });

    // Overview events (gồm 3 tab gộp Báo cáo Ca / Thư ký Điều hành / Bản tin Sáng)
    root.querySelectorAll('[data-ov-doc-tab]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const nextTab = btn.dataset.ovDocTab || 'shift';
        hubState.overviewDocTab = nextTab;
        if (nextTab === 'morning') {
          hubState.aiCardSubTab = 'morning';
          hubState.morningBriefingNotice = null;
          if (hubState.morningBriefing?.ngay) markMorningBriefingSeen(hubState.morningBriefing.ngay);
          if (!hubState.morningBriefing && !hubState.morningBriefingLoading) {
            loadMorningBriefing({ force: false, silent: false, auto: true });
          }
        } else if (nextTab === 'secretary') {
          hubState.aiCardSubTab = 'secretary';
          if (hubState.aiNewReportNotice) {
            markSecretaryAiSeen(
              hubState.aiNewReportNotice.storeId || hubState.activeStore?.id,
              hubState.aiNewReportNotice.ngay || hubState.ngay,
              hubState.aiNewReportNotice.fingerprint || hubState.aiBriefingMeta?.fingerprint
            );
            hubState.aiNewReportNotice = null;
          }
        }
        renderHubWorkspace();
      });
    });
    root.querySelectorAll('[data-shift-type]').forEach((btn) => {
      btn.addEventListener('click', () => {
        hubState.shiftReportType = btn.dataset.shiftType;
        renderHubWorkspace();
      });
    });
    root.querySelector('#btn-hub-copy-shift')?.addEventListener('click', async () => {
      const txt = root.querySelector('#hub-shift-report-box')?.value || '';
      await navigator.clipboard.writeText(txt).catch(() => {});
      toast('Đã copy nội dung Báo cáo Ca!');
    });
    root.querySelectorAll('[data-ai-subtab]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const nextTab = btn.dataset.aiSubtab === 'morning' ? 'morning' : 'secretary';
        hubState.aiCardSubTab = nextTab;
        hubState.overviewDocTab = nextTab;
        if (nextTab === 'morning') {
          hubState.morningBriefingNotice = null;
          if (hubState.morningBriefing?.ngay) markMorningBriefingSeen(hubState.morningBriefing.ngay);
          if (!hubState.morningBriefing && !hubState.morningBriefingLoading) {
            loadMorningBriefing({ force: false, silent: false, auto: true });
          }
        }
        renderHubWorkspace();
      });
    });
    root.querySelector('#btn-hub-refresh-morning')?.addEventListener('click', () => {
      loadMorningBriefing({ force: true, silent: false });
    });
    root.querySelector('#btn-hub-copy-morning')?.addEventListener('click', async () => {
      const txt = hubState.morningBriefing?.noi_dung || '';
      if (!txt) return;
      await navigator.clipboard.writeText(txt).catch(() => {});
      toast('Đã copy Bản tin Sáng 07:30!');
    });
    root.querySelectorAll('[data-open-ov-notice]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const targetKind = btn.dataset.openOvNotice === 'morning' ? 'morning' : 'secretary';
        if (targetKind === 'morning') {
          const ngaySeen = hubState.morningBriefingNotice?.ngay || hubState.morningBriefing?.ngay;
          if (ngaySeen) markMorningBriefingSeen(ngaySeen);
          hubState.morningBriefingNotice = null;
          hubState.aiCardSubTab = 'morning';
          hubState.overviewDocTab = 'morning';
        } else {
          if (hubState.aiNewReportNotice) {
            markSecretaryAiSeen(
              hubState.aiNewReportNotice.storeId || hubState.activeStore?.id,
              hubState.aiNewReportNotice.ngay || hubState.ngay,
              hubState.aiNewReportNotice.fingerprint || hubState.aiBriefingMeta?.fingerprint
            );
          }
          hubState.aiNewReportNotice = null;
          hubState.aiCardSubTab = 'secretary';
          hubState.overviewDocTab = 'secretary';
        }
        renderHubWorkspace();
        setTimeout(() => {
          const target = document.getElementById('hub-ai-secretary-card') || document.getElementById('hub-morning-staff-card');
          target?.scrollIntoView({ behavior: 'smooth', block: 'start' });
        }, 60);
      });
    });
    root.querySelector('#btn-hub-ov-notice-close')?.addEventListener('click', () => {
      if (hubState.aiNewReportNotice) {
        markSecretaryAiSeen(
          hubState.aiNewReportNotice.storeId || hubState.activeStore?.id,
          hubState.aiNewReportNotice.ngay || hubState.ngay,
          hubState.aiNewReportNotice.fingerprint || hubState.aiBriefingMeta?.fingerprint
        );
        hubState.aiNewReportNotice = null;
      }
      const ngaySeen = hubState.morningBriefingNotice?.ngay || hubState.morningBriefing?.ngay;
      if (ngaySeen) markMorningBriefingSeen(ngaySeen);
      hubState.morningBriefingNotice = null;
      renderHubWorkspace();
    });
    root.querySelector('#btn-hub-run-ai-briefing')?.addEventListener('click', () => {
      runSecretaryAiBriefing({ force: true, silentAuto: false });
    });
    root.querySelector('#btn-hub-copy-ai-briefing')?.addEventListener('click', async () => {
      if (!hubState.aiBriefingText) return;
      await navigator.clipboard.writeText(hubState.aiBriefingText).catch(() => {});
      toast('Đã copy Báo cáo Thư ký Điều hành!');
    });

    // OCR & Manual input events
    root.querySelector('#btn-hub-pick-ocr')?.addEventListener('click', () => root.querySelector('#hub-ocr-files')?.click());
    root.querySelector('#btn-hub-open-camera')?.addEventListener('click', () => root.querySelector('#hub-ocr-camera')?.click());
    root.querySelector('#hub-ocr-files')?.addEventListener('change', (e) => {
      processOcrFiles(e.target.files);
      e.target.value = '';
    });
    root.querySelector('#hub-ocr-camera')?.addEventListener('change', (e) => {
      processOcrFiles(e.target.files);
      e.target.value = '';
    });
    root.querySelector('#btn-vps-scan-view-ov')?.addEventListener('click', () => {
      hubState.activeTab = 'overview';
      window.location.hash = '#hub-overview';
      renderHubWorkspace();
    });
    root.querySelector('#btn-vps-scan-dismiss')?.addEventListener('click', () => {
      hubState.vpsScanJob = null;
      hubState.ocrQueue = [];
      renderHubWorkspace();
    });

    const dz = root.querySelector('#hub-ocr-dropzone');
    if (dz) {
      dz.addEventListener('dragover', (e) => {
        e.preventDefault();
        dz.classList.add('dragover');
      });
      dz.addEventListener('dragleave', () => dz.classList.remove('dragover'));
      dz.addEventListener('drop', (e) => {
        e.preventDefault();
        dz.classList.remove('dragover');
        if (e.dataTransfer?.files?.length) processOcrFiles(e.dataTransfer.files);
      });
    }

    root.querySelector('#hub-manual-rev-form')?.addEventListener('submit', async (e) => {
      e.preventDefault();
      const secKey = hubState.realtime ? 'doanhThuRealtime' : 'doanhThu';
      const prev = hubState.duLieu?.[secKey] || {};
      await saveDaySections({
        [secKey]: {
          ...prev,
          doanhThuQuyDoi: C.num(el('inp-dt-qd')?.value),
          targetQuyDoi: C.num(el('inp-tg-qd')?.value),
          duKienQuyDoi: C.num(el('inp-dk-qd')?.value),
          doanhThuThuc: C.num(el('inp-dt-thuc')?.value),
          phanTramTraGop: C.num(el('inp-tra-gop')?.value),
          soBill: C.num(el('inp-so-bill')?.value),
          luotKhach: C.num(el('inp-luot-khach')?.value),
        },
      });
    });

    root.querySelector('#btn-hub-apply-tsv')?.addEventListener('click', async () => {
      const raw = el('hub-tsv-input')?.value || '';
      const type = el('hub-tsv-type')?.value || 'thi_dua';
      const parsed = C.parsePastedTsv(raw, type);
      if (!parsed.length) {
        toast('Không tìm thấy dòng số liệu hợp lệ để nạp.');
        return;
      }
      if (type === 'nhan_vien') {
        const key = hubState.realtime ? 'doanhThuNhanVienRealtime' : 'doanhThuNhanVien';
        await saveDaySections({ [key]: parsed }, { successMsg: `Đã nạp ${parsed.length} nhân viên từ bảng dán!` });
      } else {
        const key = hubState.realtime ? 'danhSachThiDuaRealtime' : 'danhSachThiDua';
        await saveDaySections({ [key]: parsed }, { successMsg: `Đã nạp ${parsed.length} môn thi đua từ bảng dán!` });
      }
    });

    // Competition sub-tabs & inline editing
    root.querySelectorAll('[data-comp-sub]').forEach((btn) => {
      btn.addEventListener('click', () => {
        hubState.compSubTab = btn.dataset.compSub;
        renderHubWorkspace();
      });
    });
    root.querySelector('#btn-hub-toggle-progress')?.addEventListener('click', () => {
      hubState.compShowProgress = !hubState.compShowProgress;
      try { localStorage.setItem('dmx275_comp_progress', hubState.compShowProgress ? '1' : '0'); } catch {}
      renderHubWorkspace();
    });
    root.querySelector('#btn-hub-toggle-tracked')?.addEventListener('click', () => {
      hubState.compOnlyTracked = !hubState.compOnlyTracked;
      renderHubWorkspace();
    });
    root.querySelector('#hub-comp-scope')?.addEventListener('change', (e) => {
      const val = e.target.value;
      if (val === 'vtb') {
        hubState.compSubTab = 'vtb';
      } else {
        hubState.compOnlyTracked = val === 'tracked';
      }
      renderHubWorkspace();
    });
    root.querySelector('#hub-ocr-model-select')?.addEventListener('change', async (e) => {
      const m = e.target.value || 'auto';
      hubState.ocrModel = m;
      if (m !== 'auto') {
        await saveDaySections(null, {
          caiDatPatch: { geminiModel: m },
          successMsg: `Đã chọn model ưu tiên: ${m}`,
        });
      }
    });

    root.querySelector('#hub-dot-select')?.addEventListener('change', (e) => {
      hubState.selectedDotId = e.target.value;
      renderHubWorkspace();
    });
    root.querySelector('#btn-tracked-export-png')?.addEventListener('click', handleExportReportImage);

    root.querySelectorAll('[data-edit-tracked-idx]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const monIdx = Number(btn.dataset.editTrackedIdx);
        const dsDot = Array.isArray(hubState.caiDat?.danhSachDotThiDua)
          ? hubState.caiDat.danhSachDotThiDua.map((d) => ({
              ...d,
              danhSachMon: Array.isArray(d.danhSachMon) ? d.danhSachMon.map((m) => ({ ...m })) : [],
            }))
          : [];
        const activeDotId = hubState.selectedDotId || hubState.caiDat?.idDotThiDuaDangChon || dsDot[0]?.id || '';
        const dot = dsDot.find((d) => String(d.id) === String(activeDotId)) || dsDot[0];
        if (!dot || !dot.danhSachMon[monIdx]) return;
        const mon = dot.danhSachMon[monIdx];
        const next = prompt(`Nhập Target riêng cho môn "${mon.tenMon}" (${mon.loaiChiTieu || 'DT'}):`, String(mon.targetRieng ?? 0));
        if (next === null) return;
        mon.targetRieng = Math.max(0, C.num(next));
        await saveDaySections(null, {
          caiDatPatch: { danhSachDotThiDua: dsDot },
          successMsg: `Đã cập nhật Target môn ${mon.tenMon}: ${C.fmtNum(mon.targetRieng)}`,
        });
      });
    });

    root.querySelector('#btn-tracked-add-mon')?.addEventListener('click', async () => {
      const dsDot = Array.isArray(hubState.caiDat?.danhSachDotThiDua)
        ? hubState.caiDat.danhSachDotThiDua.map((d) => ({
            ...d,
            danhSachMon: Array.isArray(d.danhSachMon) ? d.danhSachMon.map((m) => ({ ...m })) : [],
          }))
        : [];
      const activeDotId = hubState.selectedDotId || hubState.caiDat?.idDotThiDuaDangChon || dsDot[0]?.id || '';
      const dot = dsDot.find((d) => String(d.id) === String(activeDotId)) || dsDot[0];
      if (!dot) return;
      const tenMon = prompt('Tên môn thi đua cần theo dõi (VD: CE Samsung, Tủ lạnh...):');
      if (!tenMon || !tenMon.trim()) return;
      const targetStr = prompt(`Nhập Target riêng cho môn "${tenMon.trim()}":`, '10');
      if (targetStr === null) return;
      const loaiRaw = (prompt('Loại chỉ tiêu (nhập DT hoặc SL):', 'DT') || 'DT').trim().toUpperCase();
      const loaiChiTieu = loaiRaw === 'SL' ? 'SL' : 'DT';
      const khoaMon = (C.normalizeSubjectKey(tenMon) || C.normalizeKey(tenMon)).toUpperCase();
      const exist = dot.danhSachMon.find((m) => (C.normalizeSubjectKey(m.khoaMon || m.tenMon) || '').toUpperCase() === khoaMon);
      if (exist) {
        exist.targetRieng = Math.max(0, C.num(targetStr));
        exist.loaiChiTieu = loaiChiTieu;
      } else {
        dot.danhSachMon.push({ khoaMon, tenMon: tenMon.trim(), loaiChiTieu, targetRieng: Math.max(0, C.num(targetStr)) });
      }
      await saveDaySections(null, {
        caiDatPatch: { danhSachDotThiDua: dsDot },
        successMsg: `Đã lưu môn "${tenMon.trim()}" vào đợt theo dõi!`,
      });
    });

    root.querySelector('#btn-tracked-new-dot')?.addEventListener('click', async () => {
      const tenDot = prompt('Tên đợt theo dõi môn thi đua (VD: MỤC TIÊU TUẦN 3):', 'MỤC TIÊU MÔN THI ĐUA QUAN TÂM');
      if (!tenDot || !tenDot.trim()) return;
      const today = hubState.ngay || new Date().toISOString().slice(0, 10);
      const bd = prompt('Ngày bắt đầu (YYYY-MM-DD):', today);
      if (!bd || !/^\d{4}-\d{2}-\d{2}$/.test(bd.trim())) return;
      const kt = prompt('Ngày kết thúc (YYYY-MM-DD):', today);
      if (!kt || !/^\d{4}-\d{2}-\d{2}$/.test(kt.trim())) return;
      const dsDot = Array.isArray(hubState.caiDat?.danhSachDotThiDua) ? [...hubState.caiDat.danhSachDotThiDua] : [];
      const newId = (typeof crypto !== 'undefined' && crypto.randomUUID ? crypto.randomUUID() : `dot-${Date.now()}`);
      dsDot.unshift({
        id: newId,
        tenDot: tenDot.trim(),
        ngayBatDau: bd.trim(),
        ngayKetThuc: kt.trim(),
        danhSachMon: [],
        ngayTao: new Date().toISOString(),
      });
      hubState.selectedDotId = newId;
      await saveDaySections(null, {
        caiDatPatch: { danhSachDotThiDua: dsDot, idDotThiDuaDangChon: newId },
        successMsg: `Đã tạo đợt theo dõi "${tenDot.trim()}"!`,
      });
    });
    root.querySelector('#hub-comp-sort')?.addEventListener('change', (e) => {
      hubState.compSort = e.target.value;
      renderHubWorkspace();
    });
    root.querySelectorAll('[data-comp-filter]').forEach((btn) => {
      btn.addEventListener('click', () => {
        hubState.compFilter = btn.dataset.compFilter || 'all';
        renderHubWorkspace();
      });
    });
    root.querySelector('#btn-hub-goto-key-settings')?.addEventListener('click', () => {
      hubState.activeTab = 'automation';
      renderHubWorkspace();
    });

    root.querySelector('#btn-hub-config-groups')?.addEventListener('click', () => {
      openGroupConfigModal();
    });

    root.querySelector('#btn-app-toggle-group')?.addEventListener('click', () => {
      hubState.compGroupEnabled = !hubState.compGroupEnabled;
      renderHubWorkspace();
    });

    root.querySelectorAll('[data-toggle-star]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const rawName = btn.dataset.toggleStar;
        const k = C.normalizeKey(rawName);
        const sk = C.normalizeSubjectKey(rawName) || k;
        const cur = Array.isArray(hubState.caiDat?.monThiDuaDanhDauSao) ? [...hubState.caiDat.monThiDuaDanhDauSao] : [];
        const matchedIndices = [];
        cur.forEach((x, idx) => {
          const xk = C.normalizeKey(x);
          const xsk = C.normalizeSubjectKey(x);
          if (xk === k || xsk === sk || xk === sk || xsk === k) matchedIndices.push(idx);
        });
        if (matchedIndices.length > 0) {
          for (let i = matchedIndices.length - 1; i >= 0; i--) cur.splice(matchedIndices[i], 1);
        } else {
          cur.push(sk.toUpperCase());
        }
        await saveDaySections(null, { caiDatPatch: { monThiDuaDanhDauSao: cur }, successMsg: 'Đã cập nhật môn trọng điểm ⭐' });
      });
    });

    root.querySelectorAll('[data-inspect-subject-idx]').forEach((node) => {
      node.addEventListener('click', (e) => {
        if (e.target.closest('button')) return;
        openSubjectDetailModal(Number(node.dataset.inspectSubjectIdx));
      });
    });

    root.querySelectorAll('[data-edit-td-idx]').forEach((cell) => {
      cell.addEventListener('click', async () => {
        const idx = Number(cell.dataset.editTdIdx);
        const field = cell.dataset.editTdField;
        const secKey = hubState.realtime ? 'danhSachThiDuaRealtime' : 'danhSachThiDua';
        const list = Array.isArray(hubState.duLieu?.[secKey]) ? [...hubState.duLieu[secKey]] : [];
        if (!list[idx]) return;
        const next = prompt(
          `Sửa ${field === 'target' ? 'Target' : 'Thực hiện'} môn "${list[idx].tenNganhHang}":`,
          String(list[idx][field] ?? 0)
        );
        if (next === null) return;
        list[idx] = { ...list[idx], [field]: C.num(next) };
        if (field === 'target') list[idx].targetGoc = C.num(next);
        await saveDaySections({ [secKey]: list });
      });
    });

    root.querySelector('#btn-hub-add-subject')?.addEventListener('click', async () => {
      const ten = prompt('Tên chương trình / ngành hàng thi đua mới:');
      if (!ten || !ten.trim()) return;
      const th = C.num(prompt('Số thực hiện hiện tại:', '0') || '0');
      const tg = C.num(prompt('Target mục tiêu:', '100') || '0');
      const secKey = hubState.realtime ? 'danhSachThiDuaRealtime' : 'danhSachThiDua';
      const list = Array.isArray(hubState.duLieu?.[secKey]) ? [...hubState.duLieu[secKey]] : [];
      list.push({ id: `manual-${Date.now()}`, tenNganhHangGoc: ten.trim(), tenNganhHang: ten.trim(), loaiChiTieu: 'DT', thucHien: th, target: tg, targetGoc: tg });
      await saveDaySections({ [secKey]: list });
    });

    root.querySelector('#btn-hub-filter-words')?.addEventListener('click', async () => {
      const cur = Array.isArray(hubState.caiDat?.danhSachCumTuLocBo) ? hubState.caiDat.danhSachCumTuLocBo.join(', ') : '';
      const next = prompt('Nhập các cụm từ muốn lọc bỏ khỏi tên môn thi đua (cách nhau bằng dấu phẩy):', cur);
      if (next === null) return;
      const arr = next.split(',').map((x) => x.trim()).filter(Boolean);
      await saveDaySections(null, { caiDatPatch: { danhSachCumTuLocBo: arr } });
    });

    // VTB Province full App-parity events & Inventory Excel reader
    if (hubState.compSubTab === 'vtb' && hubState.canViewProvinceVtb && window.DMXProvinceVTB) {
      window.DMXProvinceVTB.bindEvents(root, () => renderHubWorkspace());
    }

    root.querySelector('#btn-hub-pick-inv')?.addEventListener('click', () => root.querySelector('#hub-inv-file')?.click());
    root.querySelector('#hub-inv-file')?.addEventListener('change', async (e) => {
      const file = e.target.files?.[0];
      if (!file || !window.XLSX) return;
      const buf = await file.arrayBuffer();
      const wb = window.XLSX.read(buf, { type: 'array' });
      const sheet = wb.Sheets[wb.SheetNames[0]];
      const aoa = window.XLSX.utils.sheet_to_json(sheet, { header: 1, defval: '' });
      hubState.inventoryRows = aoa
        .filter((r) => Array.isArray(r) && r.some((c) => String(c).trim()))
        .map((r) => ({
          cells: r.slice(0, 8).map((c) => String(c ?? '')),
          search: r.join(' ').toLowerCase(),
        }));
      renderHubWorkspace();
      toast(`📦 Đã nạp ${hubState.inventoryRows.length} dòng dữ liệu tồn kho!`);
    });
    root.querySelector('#hub-inv-search')?.addEventListener('input', (e) => {
      hubState.inventoryQuery = e.target.value;
      renderHubWorkspace();
      const inp = el('hub-inv-search');
      if (inp) {
        inp.focus();
        inp.setSelectionRange(inp.value.length, inp.value.length);
      }
    });

    // Staff sub-tabs, inline editing & detail modal
    root.querySelectorAll('[data-staff-sub]').forEach((btn) => {
      btn.addEventListener('click', () => {
        hubState.staffSubTab = btn.dataset.staffSub;
        renderHubWorkspace();
      });
    });
    root.querySelector('#hub-staff-sort')?.addEventListener('change', (e) => {
      hubState.staffSort = e.target.value;
      renderHubWorkspace();
    });
    root.querySelector('#btn-hub-staff-compact')?.addEventListener('click', () => {
      hubState.staffCompactMode = !hubState.staffCompactMode;
      renderHubWorkspace();
    });

    root.querySelectorAll('[data-export-nv-sk]').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        handleExportEmployeeHealthImage(btn.dataset.exportNvSk);
      });
    });

    root.querySelectorAll('[data-export-personal-sk]').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const idxSt = Number(btn.dataset.exportPersonalSk);
        const st = hubState.personalData?.stores?.[idxSt];
        if (st) handleExportEmployeeHealthImage(st.ma_nv, st);
      });
    });

    root.querySelectorAll('[data-personal-ai-vibe]').forEach((sel) => {
      sel.addEventListener('change', () => {
        const vibe = sel.value || '';
        hubState.personalAiVibe = vibe;
        fetchPersonalLiveAiCheer({ vibe, isReroll: true });
      });
    });

    root.querySelectorAll('[data-reroll-personal-ai]').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        fetchPersonalLiveAiCheer({ vibe: hubState.personalAiVibe || '', isReroll: true });
      });
    });

    root.querySelectorAll('[data-inspect-nv]').forEach((node) => {
      node.addEventListener('click', () => openStaffDetailModal(node.dataset.inspectNv));
    });

    root.querySelectorAll('[data-edit-nv]').forEach((cell) => {
      cell.addEventListener('click', async () => {
        const ma = cell.dataset.editNv;
        const field = cell.dataset.nvField;
        const secKey = hubState.realtime ? 'doanhThuNhanVienRealtime' : 'doanhThuNhanVien';
        const list = Array.isArray(hubState.duLieu?.[secKey]) ? [...hubState.duLieu[secKey]] : [];
        let idx = list.findIndex((x) => C.normalizeMaNV(x.maNV) === C.normalizeMaNV(ma));
        const rosterNV = (hubState.caiDat?.danhSachNhanVien || []).find((x) => C.normalizeMaNV(x.maNV) === C.normalizeMaNV(ma));
        const curVal = idx >= 0 ? list[idx][field] : 0;
        const label = field === 'doanhThuQD' ? 'Doanh thu QĐ (tr)' : field === 'soLuong' ? 'Số lượng đơn' : 'Giờ công tại ST';
        const next = prompt(`Nhập ${label} cho ${rosterNV?.hoTen || ma}:`, String(curVal ?? 0));
        if (next === null) return;
        if (idx >= 0) {
          list[idx] = { ...list[idx], [field]: C.num(next) };
        } else {
          list.push({ maNV: ma, hoTen: rosterNV?.hoTen || ma, doanhThuQD: 0, soLuong: 0, [field]: C.num(next) });
        }
        await saveDaySections({ [secKey]: list });
      });
    });

    root.querySelector('#btn-hub-goto-roster')?.addEventListener('click', () => {
      hubState.staffSubTab = 'roster';
      renderHubWorkspace();
    });
    root.querySelector('#btn-settings-open-roster')?.addEventListener('click', () => {
      hubState.activeTab = 'staff';
      hubState.staffSubTab = 'roster';
      renderHubWorkspace();
    });
    root.querySelector('#btn-roster-bot-perms')?.addEventListener('click', () => openStaffBotPermissionsModal());
    root.querySelector('#btn-roster-add-nv')?.addEventListener('click', () => openStaffRosterFormModal(''));
    root.querySelector('#btn-roster-quick-paste')?.addEventListener('click', () => openStaffQuickPasteModal());
    root.querySelector('#btn-roster-save-sync')?.addEventListener('click', async () => {
      const roster = C.normalizeAndSortStaffRoster(hubState.caiDat?.danhSachNhanVien || []);
      const cmds = C.resolveEnabledStaffBotCommands(hubState.caiDat);
      await saveAdminRosterAndBotPerms({
        nextRoster: roster,
        nextBotCmds: cmds,
        successMsg: `✅ Đã lưu & đồng bộ ${roster.length} nhân viên và ${cmds.length}/${C.STAFF_BOT_COMMANDS.length} lệnh Bot!`,
      });
    });
    root.querySelector('#btn-roster-copy-all')?.addEventListener('click', async () => {
      const roster = C.normalizeAndSortStaffRoster(hubState.caiDat?.danhSachNhanVien || []);
      if (!roster.length) {
        toast('Danh sách nhân viên đang trống.');
        return;
      }
      const txt = roster
        .map((nv) => (nv.taiKhoanLine ? `${nv.maNV} | ${nv.hoTen} | ${nv.taiKhoanLine}` : `${nv.maNV} | ${nv.hoTen}`))
        .join('\n');
      try {
        await navigator.clipboard.writeText(txt);
        toast(`📋 Đã sao chép ${roster.length} nhân viên vào Clipboard!`);
      } catch {
        prompt('Sao chép danh sách nhân viên bên dưới:', txt);
      }
    });
    root.querySelector('#btn-roster-load-sample')?.addEventListener('click', async () => {
      const curLen = Array.isArray(hubState.caiDat?.danhSachNhanVien) ? hubState.caiDat.danhSachNhanVien.length : 0;
      const msg = curLen
        ? `Thay danh sách ${curLen} nhân viên hiện tại bằng ${C.SAMPLE_STAFF_ROSTER.length} nhân viên mẫu mặc định của siêu thị?`
        : `Nạp ${C.SAMPLE_STAFF_ROSTER.length} nhân viên mẫu mặc định của siêu thị?`;
      if (!confirm(msg)) return;
      await saveAdminRosterAndBotPerms({
        nextRoster: C.SAMPLE_STAFF_ROSTER,
        successMsg: `👥 Đã nạp ${C.SAMPLE_STAFF_ROSTER.length} nhân viên mẫu siêu thị!`,
      });
    });
    const rosterSearchInp = root.querySelector('#hub-roster-search');
    if (rosterSearchInp) {
      rosterSearchInp.addEventListener('input', (e) => {
        hubState.rosterSearch = e.target.value;
        const pos = e.target.selectionStart || hubState.rosterSearch.length;
        renderHubWorkspace();
        const nextInp = el('hub-roster-search');
        if (nextInp) {
          nextInp.focus();
          nextInp.setSelectionRange?.(pos, pos);
        }
      });
    }
    root.querySelectorAll('[data-roster-edit]').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        openStaffRosterFormModal(btn.dataset.rosterEdit);
      });
    });
    root.querySelectorAll('[data-roster-del]').forEach((btn) => {
      btn.addEventListener('click', async (e) => {
        e.stopPropagation();
        const targetMa = C.normalizeMaNV(btn.dataset.rosterDel);
        const roster = C.normalizeAndSortStaffRoster(hubState.caiDat?.danhSachNhanVien || []);
        const hit = roster.find((x) => C.normalizeMaNV(x.maNV) === targetMa);
        if (!hit) return;
        if (!confirm(`Xóa nhân viên "${hit.hoTen}" (Mã số: ${hit.maNV}) khỏi danh sách quản lý?`)) return;
        await saveAdminRosterAndBotPerms({
          nextRoster: roster.filter((x) => C.normalizeMaNV(x.maNV) !== targetMa),
          successMsg: `🗑️ Đã xóa nhân viên ${hit.hoTen} (${hit.maNV}).`,
        });
      });
    });
    root.querySelectorAll('[data-roster-row]').forEach((row) => {
      row.addEventListener('click', () => openStaffRosterFormModal(row.dataset.rosterRow));
      row.addEventListener('keydown', (e) => {
        if (e.key === 'Enter' || e.key === ' ') {
          e.preventDefault();
          openStaffRosterFormModal(row.dataset.rosterRow);
        }
      });
    });

    root.querySelector('#btn-hub-add-nv-row')?.addEventListener('click', async () => {
      const ma = C.normalizeMaNV(prompt('Nhập Mã nhân viên (MSNV, VD: 24939):') || '');
      if (!ma) return;
      const ten = (prompt('Nhập Họ tên nhân viên:', '') || ma).trim();
      const dt = C.num(prompt('Doanh thu Quy đổi (tr):', '0') || '0');
      const sl = C.num(prompt('Số lượng đơn:', '0') || '0');
      const secKey = hubState.realtime ? 'doanhThuNhanVienRealtime' : 'doanhThuNhanVien';
      const list = Array.isArray(hubState.duLieu?.[secKey]) ? [...hubState.duLieu[secKey]] : [];
      const idx = list.findIndex((x) => C.normalizeMaNV(x.maNV) === ma);
      if (idx >= 0) list[idx] = { ...list[idx], hoTen: ten, doanhThuQD: dt, soLuong: sl };
      else list.push({ maNV: ma, hoTen: ten, doanhThuQD: dt, soLuong: sl });
      await saveDaySections({ [secKey]: list });
    });

    // Event creation & selection
    root.querySelector('#hub-event-select')?.addEventListener('change', async (e) => {
      await saveDaySections(null, { caiDatPatch: { idEventNhanVienDangChon: e.target.value } });
    });
    root.querySelector('#btn-hub-create-event')?.addEventListener('click', async () => {
      const tenEvent = prompt('Tên đợt Event thi đua nhân viên:', 'Event Cuối Tuần Bùng Nổ');
      if (!tenEvent || !tenEvent.trim()) return;
      const bd = prompt('Ngày bắt đầu (YYYY-MM-DD):', hubState.ngay) || hubState.ngay;
      const kt = prompt('Ngày kết thúc (YYYY-MM-DD):', shiftDate(hubState.ngay, 3)) || hubState.ngay;
      const tgNV = C.num(prompt('Target Doanh thu QĐ mỗi nhân viên (tr):', '30') || '30');
      const list = Array.isArray(hubState.caiDat?.danhSachEventNhanVien) ? [...hubState.caiDat.danhSachEventNhanVien] : [];
      const newEv = {
        id: `ev-${Date.now()}`,
        tenEvent: tenEvent.trim(),
        ngayBatDau: bd.trim(),
        ngayKetThuc: kt.trim(),
        targetDoanhThuNV: tgNV,
        targetTongEvent: 0,
        targetTheoNhanVien: {},
        ngayTao: new Date().toISOString(),
      };
      list.unshift(newEv);
      await saveDaySections(null, {
        caiDatPatch: { danhSachEventNhanVien: list, idEventNhanVienDangChon: newEv.id },
        successMsg: `Đã tạo Event "${newEv.tenEvent}"!`,
      });
    });
    root.querySelector('#btn-hub-del-event')?.addEventListener('click', async () => {
      if (!confirm('Xóa đợt Event đang chọn?')) return;
      const list = (hubState.caiDat?.danhSachEventNhanVien || []).filter(
        (e) => e.id !== (hubState.caiDat?.idEventNhanVienDangChon || hubState.caiDat?.danhSachEventNhanVien?.[0]?.id)
      );
      await saveDaySections(null, {
        caiDatPatch: { danhSachEventNhanVien: list, idEventNhanVienDangChon: list[0]?.id || '' },
        successMsg: 'Đã xóa đợt Event.',
      });
    });

    // Personal preview for manager
    root.querySelector('#hub-preview-nv-select')?.addEventListener('change', (e) => {
      const ma = e.target.value || '';
      if (ma) loadPersonalPreviewForManager(ma);
    });
    root.querySelector('#btn-hub-preview-nv')?.addEventListener('click', () => {
      const ma = el('hub-preview-nv-select')?.value || '';
      if (ma) loadPersonalPreviewForManager(ma);
    });

    // Automation & Store Settings events
    root.querySelector('#hub-store-settings-form')?.addEventListener('submit', async (e) => {
      e.preventDefault();
      const ptLK = Math.max(50, Math.min(200, C.num(el('set-pt-lk')?.value) || 100));
      const ptRT = Math.max(50, Math.min(200, C.num(el('set-pt-rt')?.value) || 100));
      const gKey = (el('set-gemini-key1')?.value || '').trim();
      const gKey2 = (el('set-gemini-key2')?.value || '').trim();
      const gKey3 = (el('set-gemini-key3')?.value || '').trim();
      const allowBoard = Boolean(el('set-allow-staff-board')?.checked);
      const allowGroupSk = Boolean(el('set-allow-group-sk')?.checked);

      await window.apiFetch('/api/hub/stores', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: 'set_policy', allow_staff_board_view: allowBoard }),
      });
      hubState.policies.allow_staff_board_view = allowBoard;

      await saveDaySections(null, {
        caiDatPatch: {
          phanTramTargetLuyKe: ptLK,
          phanTramTargetRealtime: ptRT,
          choPhepBaoSucKhoeTrongNhom: allowGroupSk,
          geminiApiKey: gKey ? gKey : '__KEEP__',
          geminiApiKey2: gKey2 ? gKey2 : '__KEEP__',
          geminiApiKey3: gKey3 ? gKey3 : '__KEEP__',
        },
        successMsg: 'Đã lưu cấu hình Siêu thị, Gemini Key & Phân quyền xem bảng!',
      });
    });

    root.querySelector('#btn-hub-delete-store')?.addEventListener('click', async () => {
      if (!hubState.activeStore) return;
      if (!confirm(`Xóa vĩnh viễn siêu thị "${hubState.activeStore.ten_sieu_thi}" và dữ liệu của siêu thị này?`)) return;
      const res = await window.apiFetch('/api/hub/stores', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: 'delete', store_id: hubState.activeStore.id }),
      });
      await loadHubBootstrap({ storeId: res.active_store_id });
    });

    root.querySelector('#btn-hub-toggle-line-bot')?.addEventListener('click', () => {
      hubState.lineBotPanelOpen = !hubState.lineBotPanelOpen;
      renderHubWorkspace();
    });

    root.querySelector('#btn-hub-line-refresh')?.addEventListener('click', () => {
      loadAutomationConfigs();
    });

    root.querySelector('#btn-hub-copy-lienket')?.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText('/lienket');
        toast('Đã sao chép lệnh /lienket — hãy dán vào chat riêng với Bot OA trên LINE!');
      } catch {
        toast('Hãy nhắn /lienket vào chat riêng với Bot OA trên LINE.');
      }
    });

    root.querySelector('#btn-hub-line-link-submit')?.addEventListener('click', async () => {
      const code = String(el('hub-line-link-code')?.value || '').replace(/\D/g, '');
      if (code.length !== 6) {
        toast('Vui lòng nhập đủ 6 chữ số mã liên kết Bot OA trả về.');
        return;
      }
      try {
        const res = await window.apiFetch('/api/hub/line', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ action: 'link_account', store_id: hubState.activeStore?.id, ma: code }),
        });
        toast(res.thong_bao || '✅ Đã liên kết tài khoản LINE thành công!');
        await loadAutomationConfigs();
      } catch (err) {
        toast(err.message);
      }
    });

    root.querySelector('#btn-hub-line-unlink')?.addEventListener('click', async () => {
      if (!confirm('Hủy liên kết tài khoản LINE cá nhân của siêu thị này?')) return;
      try {
        await window.apiFetch('/api/hub/line', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ action: 'unlink_account', store_id: hubState.activeStore?.id }),
        });
        toast('Đã hủy liên kết tài khoản LINE cá nhân.');
        await loadAutomationConfigs();
      } catch (err) {
        toast(err.message);
      }
    });

    root.querySelector('#btn-hub-line-otp')?.addEventListener('click', async () => {
      try {
        const res = await window.apiFetch('/api/hub/line', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ action: 'group_code', store_id: hubState.activeStore?.id }),
        });
        hubState.lineGroupOtp = { otp: res.otp || res.ma || '', ts: Date.now() };
        renderHubWorkspace();
        toast(`🔑 Đã tạo mã gắn nhóm ${hubState.lineGroupOtp.otp} (hiệu lực 10 phút).`);
      } catch (err) {
        toast(err.message);
      }
    });

    root.querySelector('#btn-hub-copy-gannhom')?.addEventListener('click', async (e) => {
      const cmd = e.currentTarget?.dataset?.cmd || '';
      if (!cmd) return;
      try {
        await navigator.clipboard.writeText(cmd);
        toast(`Đã sao chép "${cmd}" — dán vào nhóm LINE để gắn đồng bộ Bot OA & Bot VPS!`);
      } catch {
        toast(`Hãy gõ "${cmd}" trong nhóm LINE siêu thị.`);
      }
    });

    root.querySelectorAll('[data-del-line-group]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const gName = btn.dataset.groupName || 'nhóm này';
        if (!confirm(`Gỡ liên kết nhóm "${gName}" và xóa các lịch gửi thuộc nhóm này?`)) return;
        try {
          await window.apiFetch('/api/hub/line', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              action: 'delete_group',
              store_id: hubState.activeStore?.id,
              line_group_id: btn.dataset.delLineGroup,
            }),
          });
          toast(`Đã gỡ nhóm "${gName}".`);
          await loadAutomationConfigs();
        } catch (err) {
          toast(err.message);
        }
      });
    });

    root.querySelector('#line-sched-kind')?.addEventListener('change', (e) => {
      hubState.lineSchedKind = e.target.value;
      hubState.lineSchedTime = el('line-sched-time')?.value || hubState.lineSchedTime || '08:30';
      renderHubWorkspace();
    });

    root.querySelector('#btn-hub-add-line-sched')?.addEventListener('click', async () => {
      try {
        const kind = el('line-sched-kind')?.value || hubState.lineSchedKind || 'anh';
        const dows = Array.from(root.querySelectorAll('input[name="line-sched-dow"]:checked'))
          .map((x) => Number(x.value))
          .filter((n) => n >= 1 && n <= 7);
        if (!dows.length) {
          toast('Vui lòng chọn ít nhất 1 thứ trong tuần (T2–CN).');
          return;
        }
        let kieuGui = 'anh';
        let cacNoiDung = [];
        if (kind === 'anh') {
          cacNoiDung = Array.from(root.querySelectorAll('input[name="line-sched-report"]:checked')).map((x) => x.value);
          if (!cacNoiDung.length) {
            toast('Vui lòng tick chọn ít nhất 1 loại ảnh báo cáo.');
            return;
          }
        } else if (kind === 'text_tongquan') {
          kieuGui = 'text';
          cacNoiDung = [TONG_QUAN_DAU_CA_TOKEN];
        } else {
          kieuGui = 'text';
          const txt = String(el('line-sched-text')?.value || '').trim();
          if (!txt) {
            toast('Vui lòng nhập nội dung văn bản cần hẹn giờ gửi.');
            return;
          }
          cacNoiDung = [txt];
        }

        await window.apiFetch('/api/hub/line', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            action: 'save_schedule',
            store_id: hubState.activeStore?.id,
            line_group_id: el('line-sched-group')?.value,
            gio: el('line-sched-time')?.value || '08:30',
            cac_thu: dows,
            cac_noi_dung: cacNoiDung,
            kieu_gui: kieuGui,
          }),
        });
        toast('✅ Đã lưu lịch gửi báo cáo tự động LINE!');
        await loadAutomationConfigs();
      } catch (err) {
        toast(err.message);
      }
    });

    root.querySelectorAll('[data-del-line-sched]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        try {
          await window.apiFetch(`/api/hub/line?id=${encodeURIComponent(btn.dataset.delLineSched)}&store_id=${encodeURIComponent(hubState.activeStore?.id || '')}`, {
            method: 'DELETE',
          });
          toast('Đã xóa lịch gửi LINE.');
          await loadAutomationConfigs();
        } catch (err) {
          toast(err.message);
        }
      });
    });

    const saveReminderForGroup = async (gid) => {
      const chk = root.querySelector(`[data-line-remind="${CSS.escape(gid)}"]`);
      const sel = root.querySelector(`[data-line-remind-mins="${CSS.escape(gid)}"]`);
      try {
        await window.apiFetch('/api/hub/line', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            action: 'reminder',
            store_id: hubState.activeStore?.id,
            line_group_id: gid,
            bat_nhac_phan_hoi: Boolean(chk?.checked),
            so_phut_cho: Number(sel?.value || 30),
          }),
        });
        toast('Đã cập nhật nhắc @tag LINE!');
      } catch (err) {
        toast(err.message);
      }
    };

    root.querySelectorAll('[data-line-remind]').forEach((chk) => {
      chk.addEventListener('change', () => saveReminderForGroup(chk.dataset.lineRemind));
    });
    root.querySelectorAll('[data-line-remind-mins]').forEach((sel) => {
      sel.addEventListener('change', () => saveReminderForGroup(sel.dataset.lineRemindMins));
    });

    root.querySelector('#btn-hub-add-fb')?.addEventListener('click', async () => {
      const pageId = prompt('Nhập Facebook Page ID (VD: 102938475612345):');
      if (!pageId || !pageId.trim()) return;
      const tenPage = prompt('Tên Fanpage hiển thị:', `Fanpage ${hubState.activeStore?.ten_sieu_thi || 'ĐMX'}`) || '';
      const hotline = prompt('Hotline liên hệ tư vấn:', '1800 1061') || '';
      const kienThuc = prompt('Kiến thức / Chương trình khuyến mãi trọng tâm của siêu thị:', 'Hỗ trợ trả chậm 0%, giao lắp miễn phí trong ngày.') || '';
      try {
        await window.apiFetch('/api/hub/fb-messenger', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            page_id: pageId.trim(),
            ten_fanpage: tenPage.trim(),
            hotline: hotline.trim(),
            kien_thuc: kienThuc.trim(),
            bat_ai: true,
          }),
        });
        toast('Đã lưu cấu hình AI Fanpage Messenger!');
        await loadAutomationConfigs();
      } catch (err) {
        toast(err.message);
      }
    });

    root.querySelectorAll('[data-del-fb]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        if (!confirm('Xóa cấu hình Fanpage này?')) return;
        await window.apiFetch(`/api/hub/fb-messenger?page_id=${encodeURIComponent(btn.dataset.delFb)}`, { method: 'DELETE' });
        await loadAutomationConfigs();
      });
    });
  }

  /* ==================== 11. KHỞI TẠO SỰ KIỆN TOÀN CỤC & D1 MERGE ADMIN ==================== */

  async function refreshD1MergeStatusCard() {
    const box = el('admin-d1-merge-status');
    if (!box || window.state?.user?.role !== 'admin') return;
    try {
      const st = await window.apiFetch('/api/admin/d1-merge');
      const c = st.counts || {};
      const daDongBo = Number(c.dmx_daily_rows || 0) > 0 && Number(c.dmx_stores || 0) > 0;
      const btnExport = el('btn-admin-export-d1');
      const btnMerge = el('btn-admin-merge-d1');
      if (btnExport) btnExport.classList.toggle('hidden', daDongBo);
      if (btnMerge) btnMerge.classList.toggle('hidden', daDongBo);
      box.innerHTML = `
        <div class="storage-stats" style="margin-top:8px">
          <div class="stat-box"><span class="stat-label">Chế độ D1</span><strong style="${daDongBo ? 'color:var(--success)' : ''}">${daDongBo ? '✅ Đã đồng bộ' : '1 D1 Hợp Nhất'}</strong></div>
          <div class="stat-box"><span class="stat-label">Chế độ R2</span><strong style="color:var(--success)">2 Bucket Riêng</strong></div>
          <div class="stat-box"><span class="stat-label">Siêu thị / Ngày số</span><strong>${c.dmx_stores || 0} ST / ${c.dmx_daily_rows || 0}</strong></div>
          <div class="stat-box"><span class="stat-label">User / Bài / Check-in</span><strong>${c.web_users || 0} / ${c.web_posts || 0} / ${c.web_checkins || 0}</strong></div>
        </div>
      `;
    } catch {
      box.innerHTML = '<span class="muted">Sẵn sàng đồng bộ D1 hợp nhất.</span>';
    }
  }

  function initGlobalHooks() {
    applyShellMode();

    window.addEventListener('resize', () => {
      if (hubState.shellPref === 'auto') applyShellMode('auto');
    });

    // Dán ảnh Ctrl+V toàn cục khi đang mở tab Quét ảnh OCR trên PC
    window.addEventListener('paste', (e) => {
      if (el('view-dmx-hub')?.classList.contains('hidden')) return;
      if (hubState.activeTab !== 'ocr') return;
      const items = Array.from(e.clipboardData?.items || []);
      const imgFiles = items
        .filter((it) => it.type.startsWith('image/'))
        .map((it) => it.getAsFile())
        .filter(Boolean);
      if (imgFiles.length > 0) {
        e.preventDefault();
        processOcrFiles(imgFiles);
      }
    });

    el('topbar-shell-switch')?.addEventListener('click', cycleShellPref);
    document.querySelectorAll('[data-shell-choice]').forEach((btn) => {
      btn.addEventListener('click', () => applyShellMode(btn.dataset.shellChoice));
    });

    const VALID_EXPORT_LAYOUTS = new Set(['doc', 'luoi_2x2', 'cot_tien_do']);
    const EXPORT_LAYOUT_LABELS = {
      doc: 'Kiểu 1: Ảnh dọc',
      luoi_2x2: 'Kiểu 2: Lưới 2×2',
      cot_tien_do: 'Kiểu 3: Thanh tiến độ',
    };
    const syncExportLayoutBtns = () => {
      const fromCloud = hubState.caiDat?.kieuBoCucXuatAnh;
      const fromLocal = localStorage.getItem('dmx275_export_layout') || '';
      const val = VALID_EXPORT_LAYOUTS.has(fromCloud)
        ? fromCloud
        : VALID_EXPORT_LAYOUTS.has(fromLocal)
          ? fromLocal
          : 'luoi_2x2';
      document.querySelectorAll('[data-export-layout]').forEach((b) => {
        const isAct = b.dataset.exportLayout === val;
        b.classList.toggle('btn-primary', isAct);
        b.classList.toggle('btn-ghost', !isAct);
      });
    };
    window._dmxSyncExportLayoutBtns = syncExportLayoutBtns;
    syncExportLayoutBtns();

    document.querySelectorAll('[data-export-layout]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const raw = btn.dataset.exportLayout;
        const choice = VALID_EXPORT_LAYOUTS.has(raw) ? raw : 'luoi_2x2';
        try {
          localStorage.setItem('dmx275_export_layout', choice);
        } catch {}
        hubState.caiDat = { ...(hubState.caiDat || {}), kieuBoCucXuatAnh: choice };
        syncExportLayoutBtns();
        const lbl = EXPORT_LAYOUT_LABELS[choice] || choice;
        if (window.state?.user?.role === 'admin' || window.state?.user?.role === 'manager') {
          await saveDaySections(null, {
            caiDatPatch: { kieuBoCucXuatAnh: choice },
            successMsg: `Đã chọn ${lbl}!`,
          });
        } else {
          window.showToast?.(`Đã chọn ${lbl}`);
        }
      });
    });

    el('btn-admin-export-d1')?.addEventListener('click', async () => {
      try {
        const res = await window.apiFetch('/api/admin/d1-merge', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ mode: 'export_backup' }),
        });
        const blob = new Blob([JSON.stringify(res, null, 2)], { type: 'application/json' });
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = `dmx275-d1-backup-${new Date().toISOString().slice(0, 10)}.json`;
        a.click();
        setTimeout(() => URL.revokeObjectURL(url), 4000);
        toast('💾 Đã tải bản sao lưu toàn bộ bảng D1 (.json)!');
      } catch (err) {
        toast(err.message);
      }
    });

    el('btn-admin-merge-d1')?.addEventListener('click', async () => {
      if (!confirm('Đẩy và gộp toàn bộ 13 bảng dữ liệu Web 275 hiện tại vào chung Database D1 trung tâm (dmx-v2-db) của Worker? (Hai kho ảnh R2 vẫn giữ tách biệt 100% an toàn)')) {
        return;
      }
      const btn = el('btn-admin-merge-d1');
      if (btn) btn.disabled = true;
      try {
        const res = await window.apiFetch('/api/admin/d1-merge', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ mode: 'push_to_worker' }),
        });
        const totalRows = Object.values(res.imported || {}).reduce((s, v) => s + Number(v || 0), 0);
        toast(`✅ Đã gộp thành công ${totalRows} bản ghi sang dmx-v2-db (giữ nguyên 2 R2 riêng)!`);
        await refreshD1MergeStatusCard();
      } catch (err) {
        toast(err.message);
      } finally {
        if (btn) btn.disabled = false;
      }
    });

    // Theo dõi cập nhật Service Worker mới trên PWA để chống kẹt cache cũ
    if ('serviceWorker' in navigator) {
      navigator.serviceWorker.addEventListener('controllerchange', () => {
        const banner = el('pwa-update-banner');
        if (banner) banner.classList.remove('hidden');
      });
      el('btn-pwa-reload-now')?.addEventListener('click', () => window.location.reload());
    }
  }

  document.addEventListener('DOMContentLoaded', initGlobalHooks);

  window.DMXHubUI = {
    openHubTab,
    applyShellMode,
    renderPwaBottomNav,
    refreshD1MergeStatusCard,
    resetForUser() {
      hubState.initialized = false;
      hubState.activeStore = null;
      hubState.personalData = null;
      window.DMXProvinceVTB?.reset?.();
      applyShellMode();
    },
  };
})();
