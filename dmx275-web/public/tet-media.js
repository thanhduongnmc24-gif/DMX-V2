(function () {
  'use strict';

  const DEFAULT_PROVINCES = [
    { gid: '2026123006', name: 'Quảng Ngãi' },
    { gid: '2026123001', name: 'Bình Định' },
    { gid: '2026123002', name: 'Đà Nẵng' },
    { gid: '2026123003', name: 'Gia Lai' },
    { gid: '2026123004', name: 'Kon Tum' },
    { gid: '2026123005', name: 'Quảng Nam' },
    { gid: '2026123007', name: 'Thành phố Huế' },
  ];

  const tmState = {
    loaded: false,
    loading: false,
    selectedGid: '2026123006',
    provinces: DEFAULT_PROVINCES,
    provinceCache: {},
    sheetName: 'Quảng Ngãi',
    sheetUrl: '',
    dates: [],
    channels: [],
    rows: [],
    selectedDate: '',
    selectedChannel: 'ALL',
    selectedStatus: 'ALL',
    search: '',
    access: { can_manage_staff: false, can_toggle_tenant: false, tenant_enabled: false },
    fetchedAt: 0,
    // Drive browser state
    driveStack: [],
    driveImages: [],
    driveImgIndex: 0,
    // Permissions state
    permData: null,
  };

  function el(id) {
    return document.getElementById(id);
  }

  function esc(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function todayVnStr() {
    try {
      const now = new Date();
      const parts = new Intl.DateTimeFormat('en-GB', {
        timeZone: 'Asia/Ho_Chi_Minh',
        day: '2-digit',
        month: '2-digit',
        year: 'numeric',
      }).formatToParts(now);
      const d = parts.find((p) => p.type === 'day')?.value || '';
      const m = parts.find((p) => p.type === 'month')?.value || '';
      const y = parts.find((p) => p.type === 'year')?.value || '';
      return `${d}/${m}/${y}`;
    } catch {
      return '';
    }
  }

  function fmtNum(v) {
    if (v === null || v === undefined || v === '') return '—';
    return Number.isInteger(v) ? String(v) : String(v);
  }

  function renderMetricCell(actual, target, status) {
    const cls = status === 'pass' ? 'tm-pill-ok' : status === 'fail' ? 'tm-pill-bad' : 'tm-pill-empty';
    const icon = status === 'pass' ? '✓' : status === 'fail' ? '✕' : '·';
    const label = status === 'pass' ? 'Đạt' : status === 'fail' ? 'Thiếu' : 'Chưa nhập';
    return `
      <div class="tm-metric-cell">
        <span class="tm-pill ${cls}" title="${label}">
          <strong>${esc(fmtNum(actual))}</strong><span class="tm-slash">/</span><span>${esc(fmtNum(target))}</span>
          <em class="tm-ico">${icon}</em>
        </span>
      </div>
    `;
  }

  function renderOverallBadge(overall) {
    if (overall === 'pass') return '<span class="tm-badge tm-badge-ok">✅ Đạt 3/3</span>';
    if (overall === 'fail') return '<span class="tm-badge tm-badge-bad">⚠️ Chưa đạt</span>';
    return '<span class="tm-badge tm-badge-empty">⏳ Chưa nhập</span>';
  }

  function getFilteredRows() {
    const q = tmState.search.trim().toLowerCase();
    return tmState.rows.filter((r) => {
      if (tmState.selectedDate && tmState.selectedDate !== 'ALL' && r.ngay !== tmState.selectedDate) return false;
      if (tmState.selectedChannel && tmState.selectedChannel !== 'ALL' && r.kenh !== tmState.selectedChannel) return false;
      if (tmState.selectedStatus && tmState.selectedStatus !== 'ALL' && r.overall !== tmState.selectedStatus) return false;
      if (q) {
        const hay = `${r.ma_st} ${r.ten_st} ${r.kenh} ${r.ghi_chu}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }

  function renderTetMedia() {
    const root = el('tet-media-root');
    if (!root) return;

    const filtered = getFilteredRows();
    const total = filtered.length;
    let passAll = 0;
    let passRS = 0;
    let passMXH = 0;
    let passLive = 0;
    let emptyCnt = 0;
    let totalToRoi = 0;

    for (const r of filtered) {
      if (r.overall === 'pass') passAll++;
      if (r.overall === 'empty') emptyCnt++;
      if (r.roadshow_status === 'pass') passRS++;
      if (r.mxh_status === 'pass') passMXH++;
      if (r.livestream_status === 'pass') passLive++;
      if (typeof r.to_roi === 'number' && Number.isFinite(r.to_roi) && r.to_roi > 0) totalToRoi += r.to_roi;
    }

    const fmtToRoi = (v) => {
      if (v === null || v === undefined || v === '') return '—';
      const n = Number(v);
      return Number.isFinite(n) ? n.toLocaleString('vi-VN') : String(v);
    };

    const canManage = Boolean(tmState.access?.can_manage_staff || tmState.access?.can_toggle_tenant);
    const updatedStr = tmState.fetchedAt
      ? new Date(tmState.fetchedAt).toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit', second: '2-digit' })
      : '';

    const provinceOptions = (tmState.provinces || DEFAULT_PROVINCES)
      .map((p) => `<option value="${esc(p.gid)}" ${tmState.selectedGid === p.gid ? 'selected' : ''}>📍 ${esc(p.name)}</option>`)
      .join('');

    const dateOptions = [
      ...tmState.dates.map((d) => `<option value="${esc(d)}" ${tmState.selectedDate === d ? 'selected' : ''}>${esc(d)}</option>`),
      `<option value="ALL" ${tmState.selectedDate === 'ALL' ? 'selected' : ''}>Tất cả (${tmState.dates.length})</option>`,
    ].join('');

    const channelOptions = [
      `<option value="ALL" ${tmState.selectedChannel === 'ALL' ? 'selected' : ''}>Tất cả kênh</option>`,
      ...tmState.channels.map((c) => `<option value="${esc(c)}" ${tmState.selectedChannel === c ? 'selected' : ''}>${esc(c)}</option>`),
    ].join('');

    const mobileCardsHtml = filtered.length
      ? filtered
          .map((r, idx) => {
            const standeeOk = /hoàn tất/i.test(r.standee);
            const phuonOk = /hoàn tất/i.test(r.phuon);
            const statusText = [
              r.standee ? `Standee ${standeeOk ? '✓' : r.standee}` : '',
              r.phuon ? `Phướn ${phuonOk ? '✓' : r.phuon}` : '',
            ]
              .filter(Boolean)
              .join(' · ');

            const folderBtnHtml = r.folder_id
              ? `<button type="button" class="tm-m-proof-btn tm-folder-btn" data-folder-id="${esc(r.folder_id)}" data-folder-name="${esc(r.ten_st || r.folder_label)}">📁 Xem ảnh</button>`
              : r.folder_url
              ? `<a class="tm-m-proof-btn" href="${esc(r.folder_url)}" target="_blank" rel="noopener noreferrer">📁 Drive</a>`
              : '';
            const paidBtnHtml = r.folder_paid_id
              ? `<button type="button" class="tm-m-paid-btn tm-folder-btn" data-folder-id="${esc(r.folder_paid_id)}" data-folder-name="${esc((r.ten_st || '') + ' — MXH có phí')}">💰 Có phí</button>`
              : '';

            const renderMobVal = (actual, target, st) => {
              const cls = st === 'pass' ? 'is-ok' : st === 'fail' ? 'is-bad' : 'is-empty';
              const mark = st === 'pass' ? '✓' : st === 'fail' ? '✕' : '';
              return `<div class="tm-m-mval ${cls}"><strong>${esc(fmtNum(actual))}</strong><span>/${esc(fmtNum(target))}</span>${mark ? `<em>${mark}</em>` : ''}</div>`;
            };

            const toRoiCls = r.to_roi === null || r.to_roi === undefined ? 'is-empty' : r.to_roi > 0 ? 'is-ok' : '';

            return `
              <div class="tm-m-card tm-row-${esc(r.overall)}">
                <div class="tm-m-head">
                  <div class="tm-m-title-wrap">
                    <div class="tm-m-top-meta">
                      <span class="tm-m-idx">#${idx + 1}</span>
                      <span class="tm-kenh-pill">${esc(r.kenh || '—')}</span>
                      <span class="tm-store-code">Mã ${esc(r.ma_st)}</span>
                      ${tmState.selectedDate === 'ALL' ? `<span class="tm-store-code">· ${esc(r.ngay)}</span>` : ''}
                    </div>
                    <div class="tm-m-name">${esc(r.ten_st)}</div>
                  </div>
                  ${renderOverallBadge(r.overall)}
                </div>

                <div class="tm-m-metrics">
                  <div class="tm-m-metric">
                    <span class="tm-m-mlbl">Roadshow</span>
                    ${renderMobVal(r.roadshow, r.target_roadshow, r.roadshow_status)}
                  </div>
                  <div class="tm-m-metric">
                    <span class="tm-m-mlbl">MXH</span>
                    ${renderMobVal(r.mxh, r.target_mxh, r.mxh_status)}
                  </div>
                  <div class="tm-m-metric">
                    <span class="tm-m-mlbl">Livestream</span>
                    ${renderMobVal(r.livestream, r.target_livestream, r.livestream_status)}
                  </div>
                  <div class="tm-m-metric">
                    <span class="tm-m-mlbl">Tờ rơi</span>
                    <div class="tm-m-mval ${toRoiCls}"><strong>${esc(fmtToRoi(r.to_roi))}</strong></div>
                  </div>
                </div>

                <div class="tm-m-foot">
                  <div class="tm-m-foot-meta">
                    ${statusText ? `<span class="tm-m-posm ${(!r.standee || standeeOk) && (!r.phuon || phuonOk) ? 'is-ok' : ''}">${esc(statusText)}</span>` : ''}
                    ${r.ghi_chu ? `<span class="tm-m-note">📝 ${esc(r.ghi_chu)}</span>` : ''}
                  </div>
                  <div class="tm-m-actions">${paidBtnHtml}${folderBtnHtml}</div>
                </div>
              </div>
            `;
          })
          .join('')
      : '<div class="empty-state">Không có siêu thị nào khớp bộ lọc.</div>';

    const tableRowsHtml = filtered.length
      ? filtered
          .map((r, idx) => {
            const standeeOk = /hoàn tất/i.test(r.standee);
            const phuonOk = /hoàn tất/i.test(r.phuon);
            const subTags = [
              r.standee ? `<span class="tm-mini-tag ${standeeOk ? 'is-ok' : ''}">Standee: ${esc(r.standee)}</span>` : '',
              r.phuon ? `<span class="tm-mini-tag ${phuonOk ? 'is-ok' : ''}">Phướn: ${esc(r.phuon)}</span>` : '',
              r.ghi_chu ? `<span class="tm-mini-tag is-note">📝 ${esc(r.ghi_chu)}</span>` : '',
            ]
              .filter(Boolean)
              .join('');

            const folderBtns = [];
            if (r.folder_id) {
              folderBtns.push(
                `<button type="button" class="btn btn-primary btn-sm tm-folder-btn" data-folder-id="${esc(r.folder_id)}" data-folder-name="${esc(r.ten_st || r.folder_label)}">📁 Xem ảnh</button>`
              );
            } else if (r.folder_url) {
              folderBtns.push(
                `<a class="btn btn-ghost btn-sm" href="${esc(r.folder_url)}" target="_blank" rel="noopener noreferrer">📁 Mở Drive</a>`
              );
            } else {
              folderBtns.push('<span class="muted">—</span>');
            }
            if (r.folder_paid_id) {
              folderBtns.push(
                `<button type="button" class="btn btn-ghost btn-sm tm-folder-btn" data-folder-id="${esc(r.folder_paid_id)}" data-folder-name="${esc((r.ten_st || '') + ' — MXH có phí')}" title="Mở folder MXH có phí">💰 Có phí</button>`
              );
            }

            const toRoiPillCls = r.to_roi === null || r.to_roi === undefined ? 'tm-pill-empty' : r.to_roi > 0 ? 'tm-pill-ok' : 'tm-pill-empty';

            return `
              <tr class="tm-row tm-row-${esc(r.overall)}">
                <td class="tm-c-stt">${idx + 1}</td>
                <td class="tm-c-kenh"><span class="tm-kenh-pill">${esc(r.kenh || '—')}</span></td>
                <td class="tm-c-store">
                  <div class="tm-store-name"><strong>${esc(r.ten_st)}</strong> <span class="tm-store-code">#${esc(r.ma_st)}</span></div>
                  ${tmState.selectedDate === 'ALL' ? `<div class="tm-store-date">📅 ${esc(r.ngay)}</div>` : ''}
                  ${subTags ? `<div class="tm-store-tags">${subTags}</div>` : ''}
                </td>
                <td class="tm-c-num">${renderMetricCell(r.roadshow, r.target_roadshow, r.roadshow_status)}</td>
                <td class="tm-c-num">${renderMetricCell(r.mxh, r.target_mxh, r.mxh_status)}</td>
                <td class="tm-c-num">${renderMetricCell(r.livestream, r.target_livestream, r.livestream_status)}</td>
                <td class="tm-c-num"><div class="tm-metric-cell"><span class="tm-pill ${toRoiPillCls}"><strong>${esc(fmtToRoi(r.to_roi))}</strong></span></div></td>
                <td class="tm-c-res">${renderOverallBadge(r.overall)}</td>
                <td class="tm-c-folder"><div class="tm-folder-actions">${folderBtns.join('')}</div></td>
              </tr>
            `;
          })
          .join('')
      : `<tr><td colspan="9"><div class="empty-state">Không có siêu thị nào khớp bộ lọc.</div></td></tr>`;

    const pctAll = total ? Math.round((passAll / total) * 100) : 0;

    root.innerHTML = `
      <div class="tm-shell-head">
        <div class="tm-top-row">
          <div class="tm-top-left">
            <select id="tm-province-select" class="tm-province-select" aria-label="Chọn tỉnh">${provinceOptions}</select>
          </div>
          <div class="tm-top-actions">
            <button type="button" class="tm-pill-btn tm-pill-export" id="tm-btn-export" ${tmState.loading || !filtered.length ? 'disabled' : ''}>📸 Xuất ảnh</button>
            ${canManage ? '<button type="button" class="tm-pill-btn tm-pill-perm" id="tm-btn-perms">🔐 Cấp quyền</button>' : ''}
            <button type="button" class="tm-pill-btn tm-pill-refresh" id="tm-btn-refresh" ${tmState.loading ? 'disabled' : ''} title="Làm mới">${tmState.loading ? '⏳' : '🔄'}</button>
          </div>
        </div>

        <div class="tm-summary-strip">
          <div class="tm-sum-main">
            <div class="tm-sum-pct">${pctAll}%</div>
            <div class="tm-sum-meta">
              <strong>${passAll}/${total} ST đạt 3/3</strong>
              <span>${emptyCnt} chưa nhập${updatedStr ? ` · ${esc(updatedStr)}` : ''}</span>
            </div>
          </div>
          <div class="tm-sum-pills">
            <div class="tm-sp"><span>Roadshow</span><strong>${passRS}/${total}</strong></div>
            <div class="tm-sp"><span>MXH</span><strong>${passMXH}/${total}</strong></div>
            <div class="tm-sp"><span>Live</span><strong>${passLive}/${total}</strong></div>
            <div class="tm-sp"><span>Tờ rơi</span><strong>${totalToRoi.toLocaleString('vi-VN')}</strong></div>
          </div>
        </div>

        <div class="tm-filter-bar">
          <select id="tm-date-select" aria-label="Chọn ngày">${dateOptions}</select>
          <select id="tm-channel-select" aria-label="Lọc kênh">${channelOptions}</select>
          <select id="tm-status-select" aria-label="Lọc trạng thái">
            <option value="ALL" ${tmState.selectedStatus === 'ALL' ? 'selected' : ''}>Tất cả KQ</option>
            <option value="pass" ${tmState.selectedStatus === 'pass' ? 'selected' : ''}>✅ Đạt 3/3</option>
            <option value="fail" ${tmState.selectedStatus === 'fail' ? 'selected' : ''}>⚠️ Thiếu</option>
            <option value="empty" ${tmState.selectedStatus === 'empty' ? 'selected' : ''}>⏳ Chưa nhập</option>
          </select>
          <input id="tm-search" type="search" value="${esc(tmState.search)}" placeholder="🔍 Tìm tên siêu thị, mã ST..." />
        </div>

        <div class="tm-sub-bar">
          <span>Hiển thị <strong>${total}</strong> siêu thị · <strong>${esc(tmState.sheetName)}</strong></span>
          ${tmState.sheetUrl ? `<a class="tm-sheet-anchor" href="${esc(tmState.sheetUrl)}" target="_blank" rel="noopener noreferrer">Mở Google Sheet ↗</a>` : ''}
        </div>
      </div>

      <div class="tm-mobile-list">${mobileCardsHtml}</div>

      <div class="admin-card tm-table-card tm-desktop-table">
        <div class="table-wrap">
          <table class="data-table tm-table">
            <thead>
              <tr>
                <th style="width:40px;text-align:center">#</th>
                <th style="width:66px;text-align:center">Kênh</th>
                <th>Siêu thị</th>
                <th style="width:106px;text-align:center">Roadshow</th>
                <th style="width:106px;text-align:center">MXH</th>
                <th style="width:106px;text-align:center">Livestream</th>
                <th style="width:86px;text-align:center">Tờ rơi</th>
                <th style="width:116px;text-align:center">Kết quả</th>
                <th style="width:154px;text-align:center">Folder minh chứng</th>
              </tr>
            </thead>
            <tbody>${tableRowsHtml}</tbody>
          </table>
        </div>
      </div>
    `;

    el('tm-province-select')?.addEventListener('change', (e) => {
      const nextGid = e.target.value;
      if (nextGid && nextGid !== tmState.selectedGid) {
        tmState.selectedGid = nextGid;
        tmState.selectedChannel = 'ALL';
        loadTetMediaData(false, nextGid);
      }
    });
    el('tm-date-select')?.addEventListener('change', (e) => {
      tmState.selectedDate = e.target.value;
      renderTetMedia();
    });
    el('tm-channel-select')?.addEventListener('change', (e) => {
      tmState.selectedChannel = e.target.value;
      renderTetMedia();
    });
    el('tm-status-select')?.addEventListener('change', (e) => {
      tmState.selectedStatus = e.target.value;
      renderTetMedia();
    });
    el('tm-search')?.addEventListener('input', (e) => {
      tmState.search = e.target.value;
      renderTetMedia();
      const inp = el('tm-search');
      if (inp) {
        inp.focus();
        inp.setSelectionRange(inp.value.length, inp.value.length);
      }
    });
    el('tm-btn-refresh')?.addEventListener('click', () => loadTetMediaData(true, tmState.selectedGid));
    el('tm-btn-perms')?.addEventListener('click', openTetMediaPermsModal);
    el('tm-btn-export')?.addEventListener('click', exportTetMediaPng);

    root.querySelectorAll('.tm-folder-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const fid = btn.dataset.folderId;
        const fname = btn.dataset.folderName || 'Folder minh chứng';
        if (fid) openDriveBrowser(fid, fname, true);
      });
    });
  }

  function applyProvincePayload(data) {
    tmState.selectedGid = data.selected_gid || tmState.selectedGid || '2026123006';
    if (Array.isArray(data.provinces) && data.provinces.length) {
      tmState.provinces = data.provinces;
    }
    tmState.sheetName = data.sheet_name || 'Quảng Ngãi';
    tmState.sheetUrl = data.sheet_url || '';
    tmState.dates = Array.isArray(data.dates) ? data.dates : [];
    tmState.channels = Array.isArray(data.channels) ? data.channels : [];
    tmState.rows = Array.isArray(data.rows) ? data.rows : [];
    tmState.access = data.access || tmState.access;
    tmState.fetchedAt = data.fetched_at || Date.now();
    tmState.loaded = true;

    if (!tmState.selectedDate || (tmState.selectedDate !== 'ALL' && !tmState.dates.includes(tmState.selectedDate))) {
      const today = todayVnStr();
      tmState.selectedDate = tmState.dates.includes(today) ? today : (tmState.dates[0] || 'ALL');
    }
  }

  async function loadTetMediaData(force = false, gidOverride = '') {
    const root = el('tet-media-root');
    if (!root) return;
    if (tmState.loading) return;

    const targetGid = gidOverride || tmState.selectedGid || '2026123006';
    tmState.selectedGid = targetGid;

    if (!force && tmState.provinceCache[targetGid]) {
      applyProvincePayload(tmState.provinceCache[targetGid]);
      renderTetMedia();
      return;
    }

    tmState.loading = true;
    if (!tmState.loaded) {
      root.innerHTML = '<div class="admin-card"><div class="empty-state">⏳ Đang tải dữ liệu Truyền thông Tết từ Google Sheet...</div></div>';
    } else {
      renderTetMedia();
    }

    try {
      const data = await window.apiFetch(`/api/tet-media?gid=${encodeURIComponent(targetGid)}`);
      tmState.provinceCache[targetGid] = data;
      applyProvincePayload(data);
    } catch (err) {
      root.innerHTML = `
        <div class="admin-card">
          <div class="alert alert-error">${esc(err?.message || 'Không tải được dữ liệu Truyền thông Tết.')}</div>
          <div style="margin-top:10px">
            <button type="button" class="btn btn-primary btn-sm" id="tm-btn-retry">🔄 Thử lại</button>
          </div>
        </div>
      `;
      el('tm-btn-retry')?.addEventListener('click', () => loadTetMediaData(true, targetGid));
      tmState.loading = false;
      return;
    } finally {
      tmState.loading = false;
    }

    renderTetMedia();
  }

  /* ==================== TRÌNH DUYỆT FOLDER GOOGLE DRIVE & XEM ẢNH ==================== */
  function ensureDriveModal() {
    let modal = el('tm-drive-modal');
    if (modal) return modal;
    modal = document.createElement('div');
    modal.id = 'tm-drive-modal';
    modal.className = 'modal hidden';
    modal.setAttribute('role', 'dialog');
    modal.setAttribute('aria-modal', 'true');
    modal.innerHTML = `
      <div class="modal-backdrop" id="tm-drive-backdrop"></div>
      <div class="modal-dialog modal-lg tm-drive-dialog">
        <div class="modal-head">
          <div>
            <h3 id="tm-drive-title">📁 Thư mục minh chứng</h3>
            <div id="tm-drive-breadcrumb" class="tm-drive-breadcrumb"></div>
          </div>
          <div style="display:flex;align-items:center;gap:6px">
            <a id="tm-drive-external" class="btn btn-ghost btn-sm" href="#" target="_blank" rel="noopener noreferrer">↗ Drive</a>
            <button type="button" class="icon-btn" id="tm-drive-close" aria-label="Đóng">&times;</button>
          </div>
        </div>
        <div class="modal-body tm-drive-body" id="tm-drive-body"></div>
      </div>
    `;
    document.body.appendChild(modal);
    const close = () => modal.classList.add('hidden');
    el('tm-drive-backdrop')?.addEventListener('click', close);
    el('tm-drive-close')?.addEventListener('click', close);
    return modal;
  }

  function renderDriveBreadcrumb() {
    const bc = el('tm-drive-breadcrumb');
    if (!bc) return;
    bc.innerHTML = tmState.driveStack
      .map((item, idx) => {
        const isLast = idx === tmState.driveStack.length - 1;
        if (isLast) return `<span class="tm-bc-cur">${esc(item.name)}</span>`;
        return `<button type="button" class="tm-bc-btn" data-bc-idx="${idx}">${esc(item.name)}</button><span class="tm-bc-sep">›</span>`;
      })
      .join('');
    bc.querySelectorAll('.tm-bc-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const idx = Number(btn.dataset.bcIdx);
        if (Number.isFinite(idx) && tmState.driveStack[idx]) {
          const target = tmState.driveStack[idx];
          tmState.driveStack = tmState.driveStack.slice(0, idx + 1);
          openDriveBrowser(target.id, target.name, false, true);
        }
      });
    });
  }

  async function openDriveBrowser(folderId, folderName, resetStack = false, skipPush = false) {
    const modal = ensureDriveModal();
    modal.classList.remove('hidden');

    if (resetStack) {
      tmState.driveStack = [{ id: folderId, name: folderName }];
    } else if (!skipPush) {
      tmState.driveStack.push({ id: folderId, name: folderName });
    }

    const extLink = el('tm-drive-external');
    if (extLink) extLink.href = `https://drive.google.com/drive/folders/${encodeURIComponent(folderId)}`;
    renderDriveBreadcrumb();

    const body = el('tm-drive-body');
    if (!body) return;
    body.innerHTML = '<div class="empty-state">⏳ Đang mở thư mục Google Drive...</div>';

    try {
      const data = await window.apiFetch(`/api/tet-media/drive?folder_id=${encodeURIComponent(folderId)}`);
      if (data.restricted) {
        body.innerHTML = `
          <div class="empty-state">
            <p>${esc(data.message || 'Thư mục yêu cầu đăng nhập Google Drive.')}</p>
            <a class="btn btn-primary btn-sm" href="${esc(data.drive_url)}" target="_blank" rel="noopener noreferrer">↗ Mở trên Google Drive</a>
          </div>
        `;
        return;
      }

      const folders = Array.isArray(data.folders) ? data.folders : [];
      const files = Array.isArray(data.files) ? data.files : [];
      const images = files.filter((f) => f.is_image);
      const otherFiles = files.filter((f) => !f.is_image);
      tmState.driveImages = images;

      if (!folders.length && !files.length) {
        body.innerHTML = '<div class="empty-state">📂 Thư mục này hiện chưa có thư mục con hoặc ảnh minh chứng nào.</div>';
        return;
      }

      const parts = [];
      if (tmState.driveStack.length > 1) {
        parts.push('<div class="tm-drive-back-row"><button type="button" class="btn btn-ghost btn-sm" id="tm-drive-up">← Quay lại thư mục cha</button></div>');
      }

      if (folders.length) {
        parts.push(`
          <div class="tm-drive-sec-title">📁 Thư mục con (${folders.length})</div>
          <div class="tm-drive-folders">
            ${folders
              .map((f) => {
                const imgCnt = typeof f.image_count === 'number' ? f.image_count : null;
                const subCnt = typeof f.subfolder_count === 'number' ? f.subfolder_count : 0;
                const fileCnt = typeof f.file_count === 'number' ? f.file_count : 0;
                let badgeHtml = '';
                if (imgCnt !== null) {
                  if (imgCnt > 0) {
                    badgeHtml = `<span class="tm-df-badge is-has">🖼️ ${imgCnt} ảnh</span>`;
                  } else if (subCnt > 0) {
                    badgeHtml = `<span class="tm-df-badge is-sub">📂 ${subCnt} mục</span>`;
                  } else if (fileCnt > 0) {
                    badgeHtml = `<span class="tm-df-badge is-sub">📄 ${fileCnt} tệp</span>`;
                  } else {
                    badgeHtml = '<span class="tm-df-badge is-zero">0 ảnh</span>';
                  }
                }
                return `
                  <button type="button" class="tm-drive-folder-card ${imgCnt === 0 && subCnt === 0 && fileCnt === 0 ? 'is-empty' : ''}" data-fid="${esc(f.id)}" data-fname="${esc(f.name)}">
                    <span class="tm-df-ico">📁</span>
                    <span class="tm-df-name">${esc(f.name)}</span>
                    ${badgeHtml}
                    <span class="tm-df-arrow">›</span>
                  </button>
                `;
              })
              .join('')}
          </div>
        `);
      }

      if (images.length) {
        parts.push(`
          <div class="tm-drive-sec-title">🖼️ Ảnh minh chứng (${images.length})</div>
          <div class="tm-drive-img-grid">
            ${images
              .map(
                (img, idx) => `
                <button type="button" class="tm-drive-img-card" data-img-idx="${idx}" title="${esc(img.name)}">
                  <img src="${esc(img.thumb_url)}" alt="${esc(img.name)}" loading="lazy" />
                  <span class="tm-di-name">${esc(img.name)}</span>
                </button>
              `
              )
              .join('')}
          </div>
        `);
      }

      if (otherFiles.length) {
        parts.push(`
          <div class="tm-drive-sec-title">📄 Tệp / Video khác (${otherFiles.length})</div>
          <div class="tm-drive-files">
            ${otherFiles
              .map(
                (f) => `
                <a class="tm-drive-file-row" href="${esc(f.url)}" target="_blank" rel="noopener noreferrer">
                  <span>${f.is_video ? '🎬' : '📄'} ${esc(f.name)}</span>
                  <span class="muted">Mở ↗</span>
                </a>
              `
              )
              .join('')}
          </div>
        `);
      }

      body.innerHTML = parts.join('');

      el('tm-drive-up')?.addEventListener('click', () => {
        if (tmState.driveStack.length > 1) {
          tmState.driveStack.pop();
          const parent = tmState.driveStack[tmState.driveStack.length - 1];
          openDriveBrowser(parent.id, parent.name, false, true);
        }
      });

      body.querySelectorAll('.tm-drive-folder-card').forEach((btn) => {
        btn.addEventListener('click', () => {
          openDriveBrowser(btn.dataset.fid, btn.dataset.fname || 'Thư mục con', false, false);
        });
      });

      body.querySelectorAll('.tm-drive-img-card').forEach((btn) => {
        btn.addEventListener('click', () => {
          const idx = Number(btn.dataset.imgIdx || 0);
          openDriveImageLightbox(idx);
        });
      });
    } catch (err) {
      body.innerHTML = `<div class="alert alert-error">${esc(err?.message || 'Không tải được thư mục Google Drive.')}</div>`;
    }
  }

  function openDriveImageLightbox(idx) {
    const imgs = tmState.driveImages || [];
    if (!imgs.length) return;
    tmState.driveImgIndex = Math.max(0, Math.min(imgs.length - 1, idx));

    let lb = el('tm-img-lightbox');
    if (!lb) {
      lb = document.createElement('div');
      lb.id = 'tm-img-lightbox';
      lb.className = 'tm-lightbox hidden';
      lb.innerHTML = `
        <div class="tm-lb-backdrop" id="tm-lb-backdrop"></div>
        <div class="tm-lb-stage">
          <div class="tm-lb-top">
            <span id="tm-lb-caption"></span>
            <div style="display:flex;gap:8px;align-items:center">
              <a id="tm-lb-open" class="btn btn-ghost btn-sm" href="#" target="_blank" rel="noopener noreferrer">↗ Drive</a>
              <button type="button" class="icon-btn" id="tm-lb-close" aria-label="Đóng">&times;</button>
            </div>
          </div>
          <div class="tm-lb-img-wrap">
            <button type="button" class="tm-lb-nav prev" id="tm-lb-prev" aria-label="Ảnh trước">‹</button>
            <img id="tm-lb-img" src="" alt="" />
            <button type="button" class="tm-lb-nav next" id="tm-lb-next" aria-label="Ảnh tiếp">›</button>
          </div>
        </div>
      `;
      document.body.appendChild(lb);
      const closeLb = () => lb.classList.add('hidden');
      el('tm-lb-backdrop')?.addEventListener('click', closeLb);
      el('tm-lb-close')?.addEventListener('click', closeLb);
      el('tm-lb-prev')?.addEventListener('click', () => {
        if (tmState.driveImgIndex > 0) openDriveImageLightbox(tmState.driveImgIndex - 1);
      });
      el('tm-lb-next')?.addEventListener('click', () => {
        if (tmState.driveImgIndex < tmState.driveImages.length - 1) openDriveImageLightbox(tmState.driveImgIndex + 1);
      });
    }

    const cur = imgs[tmState.driveImgIndex];
    el('tm-lb-img').src = cur.full_url;
    el('tm-lb-caption').textContent = `${tmState.driveImgIndex + 1}/${imgs.length} · ${cur.name}`;
    el('tm-lb-open').href = cur.url;
    el('tm-lb-prev').disabled = tmState.driveImgIndex <= 0;
    el('tm-lb-next').disabled = tmState.driveImgIndex >= imgs.length - 1;
    lb.classList.remove('hidden');
  }

  /* ==================== MODAL PHÂN QUYỀN NHÂN VIÊN & CỤM ==================== */
  function ensurePermsModal() {
    let modal = el('tm-perms-modal');
    if (modal) return modal;
    modal = document.createElement('div');
    modal.id = 'tm-perms-modal';
    modal.className = 'modal hidden';
    modal.setAttribute('role', 'dialog');
    modal.setAttribute('aria-modal', 'true');
    modal.innerHTML = `
      <div class="modal-backdrop" id="tm-perms-backdrop"></div>
      <div class="modal-dialog modal-sm">
        <div class="modal-head">
          <h3>👥 Phân quyền Truyền thông Tết</h3>
          <button type="button" class="icon-btn" id="tm-perms-close" aria-label="Đóng">&times;</button>
        </div>
        <div class="modal-body" id="tm-perms-body"></div>
        <div class="modal-foot">
          <button type="button" class="btn btn-ghost btn-sm" id="tm-perms-cancel">Đóng</button>
          <button type="button" class="btn btn-primary btn-sm" id="tm-perms-save">💾 Lưu phân quyền</button>
        </div>
      </div>
    `;
    document.body.appendChild(modal);
    const close = () => modal.classList.add('hidden');
    el('tm-perms-backdrop')?.addEventListener('click', close);
    el('tm-perms-close')?.addEventListener('click', close);
    el('tm-perms-cancel')?.addEventListener('click', close);
    el('tm-perms-save')?.addEventListener('click', saveTetMediaPerms);
    return modal;
  }

  async function openTetMediaPermsModal() {
    const modal = ensurePermsModal();
    modal.classList.remove('hidden');
    const body = el('tm-perms-body');
    if (!body) return;
    body.innerHTML = '<div class="empty-state">⏳ Đang tải danh sách nhân viên...</div>';

    try {
      const data = await window.apiFetch('/api/tet-media/permissions');
      tmState.permData = data;
      const staff = Array.isArray(data.staff) ? data.staff : [];
      const tenants = Array.isArray(data.tenants) ? data.tenants : [];

      const tenantsHtml = data.can_toggle_tenant
        ? `
          <div class="tm-perm-sec">
            <div class="tm-perm-staff-head">
              <strong>🏢 1. Cấp quyền cho các Siêu thị / Cụm (${tenants.filter((t) => t.enabled).length}/${tenants.length})</strong>
            </div>
            <p class="muted" style="margin:0 0 8px;font-size:0.76rem">Tick chọn cụm siêu thị để Admin cụm đó thấy tab Truyền thông Tết và tự cấp quyền cho nhân viên của mình.</p>
            <div class="tm-perm-staff-list" style="max-height:28vh;margin-bottom:12px">
              ${
                tenants.length
                  ? tenants
                      .map(
                        (t) => `
                        <label class="tm-perm-staff-item">
                          <input type="checkbox" class="tm-perm-tenant-chk" value="${esc(t.tenant_id)}" ${t.enabled ? 'checked' : ''} />
                          <div>
                            <strong>Cụm: ${esc(t.tenant_id)} ${t.tenant_id === data.tenant_id ? '(đang xem)' : ''}</strong>
                            <span class="muted">Admin: ${esc(t.admin_name)} · ${t.user_count} tài khoản</span>
                          </div>
                        </label>
                      `
                      )
                      .join('')
                  : '<div class="muted" style="font-size:0.8rem">Chưa có cụm tài khoản nào khác.</div>'
              }
            </div>
          </div>
        `
        : '';

      const staffListHtml = `
        <div class="tm-perm-sec">
          <div class="tm-perm-staff-head">
            <strong>👥 ${data.can_toggle_tenant ? '2. ' : ''}Nhân viên trong cụm "${esc(data.tenant_id)}" (${staff.filter((s) => s.allowed).length}/${staff.length})</strong>
            ${
              staff.length
                ? `<div style="display:flex;gap:6px">
                    <button type="button" class="btn btn-ghost btn-sm" id="tm-perm-all">Chọn hết</button>
                    <button type="button" class="btn btn-ghost btn-sm" id="tm-perm-none">Bỏ hết</button>
                  </div>`
                : ''
            }
          </div>
          ${
            staff.length
              ? `<div class="tm-perm-staff-list">
                  ${staff
                    .map(
                      (s) => `
                      <label class="tm-perm-staff-item">
                        <input type="checkbox" class="tm-perm-staff-chk" value="${esc(s.username)}" ${s.allowed ? 'checked' : ''} />
                        <div>
                          <strong>${esc(s.display_name)}</strong>
                          <span class="muted">@${esc(s.username)} · ${esc(s.role)}</span>
                        </div>
                      </label>
                    `
                    )
                    .join('')}
                </div>`
              : '<div class="empty-state" style="padding:12px">Chưa có tài khoản nhân viên thường nào trong cụm này.</div>'
          }
        </div>
      `;

      body.innerHTML = `${tenantsHtml}${staffListHtml}`;

      el('tm-perm-all')?.addEventListener('click', () => {
        body.querySelectorAll('.tm-perm-staff-chk').forEach((c) => { c.checked = true; });
      });
      el('tm-perm-none')?.addEventListener('click', () => {
        body.querySelectorAll('.tm-perm-staff-chk').forEach((c) => { c.checked = false; });
      });
    } catch (err) {
      body.innerHTML = `<div class="alert alert-error">${esc(err?.message || 'Không tải được danh sách phân quyền.')}</div>`;
    }
  }

  async function saveTetMediaPerms() {
    const btn = el('tm-perms-save');
    if (btn) btn.disabled = true;
    try {
      const payload = {};
      const tenantChecks = Array.from(document.querySelectorAll('.tm-perm-tenant-chk'));
      if (tenantChecks.length) {
        const flags = {};
        tenantChecks.forEach((c) => { flags[c.value] = Boolean(c.checked); });
        payload.tenant_flags = flags;
      }
      const checkedUsers = Array.from(document.querySelectorAll('.tm-perm-staff-chk:checked')).map((c) => c.value);
      payload.allowed_users = checkedUsers;

      const res = await window.apiFetch('/api/tet-media/permissions', {
        method: 'PUT',
        body: JSON.stringify(payload),
      });
      tmState.access.tenant_enabled = Boolean(res.tenant_enabled);
      el('tm-perms-modal')?.classList.add('hidden');
      if (typeof window.showToast === 'function') {
        window.showToast(`Đã lưu phân quyền Truyền thông Tết (${checkedUsers.length} nhân viên).`);
      }
    } catch (err) {
      if (typeof window.showToast === 'function') {
        window.showToast(err?.message || 'Không lưu được phân quyền.');
      }
    } finally {
      if (btn) btn.disabled = false;
    }
  }

  /* ==================== XUẤT ẢNH PNG CHUẨN PHONG CÁCH LŨY KẾ ĐMX ==================== */
  function drawRoundRect(ctx, x, y, w, h, r) {
    const rr = Math.min(r, w / 2, h / 2);
    ctx.beginPath();
    ctx.moveTo(x + rr, y);
    ctx.arcTo(x + w, y, x + w, y + h, rr);
    ctx.arcTo(x + w, y + h, x, y + h, rr);
    ctx.arcTo(x, y + h, x, y, rr);
    ctx.arcTo(x, y, x + w, y, rr);
    ctx.closePath();
  }

  function truncateCanvasText(ctx, text, maxW) {
    const s = String(text || '');
    if (ctx.measureText(s).width <= maxW) return s;
    let lo = 0;
    let hi = s.length;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (ctx.measureText(s.slice(0, mid) + '…').width <= maxW) lo = mid;
      else hi = mid - 1;
    }
    return s.slice(0, Math.max(1, lo)) + '…';
  }

  async function renderTetMediaCanvasBlob() {
    const filtered = getFilteredRows();
    const total = filtered.length;
    let passAll = 0;
    let passRS = 0;
    let passMXH = 0;
    let passLive = 0;
    let emptyCnt = 0;
    for (const r of filtered) {
      if (r.overall === 'pass') passAll++;
      if (r.overall === 'empty') emptyCnt++;
      if (r.roadshow_status === 'pass') passRS++;
      if (r.mxh_status === 'pass') passMXH++;
      if (r.livestream_status === 'pass') passLive++;
    }
    const pctAll = total ? Math.round((passAll / total) * 100) : 0;

    const W = 1120;
    const PAD = 22;
    const CW = W - PAD * 2;
    const HDR_H = 92;
    const KPI_H = 116;
    const TBL_HEAD_H = 46;
    const ROW_H = 46;
    const FOOT_H = 42;
    const H = HDR_H + 14 + KPI_H + 16 + TBL_HEAD_H + Math.max(1, total) * ROW_H + 18 + FOOT_H + 16;

    const DPR = 2;
    const canvas = document.createElement('canvas');
    canvas.width = W * DPR;
    canvas.height = H * DPR;
    const ctx = canvas.getContext('2d');
    ctx.scale(DPR, DPR);

    // Nền tổng thể
    ctx.fillStyle = '#F1F5F9';
    ctx.fillRect(0, 0, W, H);

    // 1. Header Banner ĐMX (giống hệt xuất ảnh Lũy kế)
    const gHdr = ctx.createLinearGradient(0, 0, W, 0);
    gHdr.addColorStop(0, '#083A8C');
    gHdr.addColorStop(0.65, '#0E56BD');
    gHdr.addColorStop(1, '#093988');
    ctx.fillStyle = gHdr;
    ctx.fillRect(0, 0, W, HDR_H);

    const diagX = W - 230;
    ctx.fillStyle = '#FFD400';
    ctx.beginPath();
    ctx.moveTo(diagX, 0); ctx.lineTo(diagX + 18, 0); ctx.lineTo(diagX - 8, HDR_H); ctx.lineTo(diagX - 26, HDR_H);
    ctx.closePath(); ctx.fill();
    ctx.fillStyle = 'rgba(7, 45, 107, 0.72)';
    ctx.beginPath();
    ctx.moveTo(diagX + 18, 0); ctx.lineTo(W, 0); ctx.lineTo(W, HDR_H); ctx.lineTo(diagX - 8, HDR_H);
    ctx.closePath(); ctx.fill();

    const centerX = Math.round((diagX - 26) / 2);
    ctx.textAlign = 'center';
    ctx.fillStyle = '#FFFFFF';
    ctx.font = '900 26px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText('BÁO CÁO TRUYỀN THÔNG TẾT', centerX, 41);

    const subLabel = `TỈNH ${String(tmState.sheetName || 'Quảng Ngãi').toUpperCase()}${tmState.selectedChannel !== 'ALL' ? ` · KÊNH ${tmState.selectedChannel}` : ''}`;
    ctx.fillStyle = '#E0F2FE';
    ctx.font = '700 16px system-ui, -apple-system, "Segoe UI", sans-serif';
    ctx.fillText(subLabel, centerX, 69);

    const dateText = tmState.selectedDate === 'ALL' ? `Tất cả (${tmState.dates.length} ngày)` : (tmState.selectedDate || todayVnStr());
    const nowTime = new Date().toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' });
    ctx.textAlign = 'left';
    ctx.fillStyle = '#FFFFFF';
    ctx.font = '700 14.5px system-ui, -apple-system, sans-serif';
    ctx.fillText(`📅 Ngày: ${dateText}`, diagX + 14, 34);
    ctx.fillStyle = '#E0F2FE';
    ctx.fillText(`🕒 Xuất lúc: ${nowTime}`, diagX + 14, 65);

    // 2. Hàng 4 thẻ KPI lớn chuẩn Lũy kế (Đạt 3/3 · Roadshow · MXH · Livestream)
    let y = HDR_H + 14;
    const g1 = 10;
    const w1 = (CW - g1 * 3) / 4;
    const pctRS = total ? Math.round((passRS / total) * 100) : 0;
    const pctMXH = total ? Math.round((passMXH / total) * 100) : 0;
    const pctLive = total ? Math.round((passLive / total) * 100) : 0;

    const cards = [
      {
        x: PAD,
        from: '#0B6B3A',
        to: '#168A4E',
        border: null,
        lbl: 'SIÊU THỊ ĐẠT 3/3',
        val: `${passAll}/${total}`,
        sub: `Đạt ${pctAll}%  ·  Chưa nhập: ${emptyCnt}`,
        subClr: '#FFD43B',
        white: true,
      },
      {
        x: PAD + (w1 + g1),
        from: '#0D52A1',
        to: '#1570D1',
        border: null,
        lbl: 'ROADSHOW',
        val: `${passRS}/${total}`,
        sub: `Tỷ lệ đạt: ${pctRS}%`,
        subClr: '#FFD43B',
        white: true,
      },
      {
        x: PAD + (w1 + g1) * 2,
        from: '#0369A1',
        to: '#0284C7',
        border: null,
        lbl: 'MẠNG XÃ HỘI',
        val: `${passMXH}/${total}`,
        sub: `Tỷ lệ đạt: ${pctMXH}%`,
        subClr: '#FFD43B',
        white: true,
      },
      {
        x: PAD + (w1 + g1) * 3,
        from: '#FFF9E0',
        to: '#FEF5CC',
        border: '#E8C97A',
        lbl: 'LIVESTREAM',
        val: `${passLive}/${total}`,
        sub: `Tỷ lệ đạt: ${pctLive}%`,
        subClr: '#0D52A1',
        white: false,
      },
    ];

    for (const c of cards) {
      drawRoundRect(ctx, c.x, y, w1, KPI_H, 12);
      const gr = ctx.createLinearGradient(c.x, y, c.x + w1, y + KPI_H);
      gr.addColorStop(0, c.from);
      gr.addColorStop(1, c.to);
      ctx.fillStyle = gr;
      ctx.fill();
      if (c.border) {
        ctx.strokeStyle = c.border;
        ctx.lineWidth = 1.5;
        ctx.stroke();
      }
      ctx.textAlign = 'center';
      const cx = c.x + w1 / 2;
      ctx.fillStyle = c.white ? 'rgba(255,255,255,0.92)' : '#1E293B';
      ctx.font = '800 13.5px system-ui, -apple-system, sans-serif';
      ctx.fillText(c.lbl, cx, y + 27);

      ctx.fillStyle = c.white ? '#FFFFFF' : '#0F172A';
      ctx.font = '900 35px system-ui, -apple-system, sans-serif';
      ctx.fillText(c.val, cx, y + 74);

      ctx.fillStyle = c.subClr;
      ctx.font = '700 13px system-ui, -apple-system, sans-serif';
      ctx.fillText(c.sub, cx, y + 101);
    }

    y += KPI_H + 16;

    // 3. Bảng dữ liệu siêu thị chuẩn ĐMX (tách riêng 2 cột Standee & Phướn)
    const tableH = TBL_HEAD_H + Math.max(1, total) * ROW_H;
    ctx.save();
    drawRoundRect(ctx, PAD, y, CW, tableH, 12);
    ctx.fillStyle = '#FFFFFF';
    ctx.fill();
    ctx.strokeStyle = '#CBD5E1';
    ctx.lineWidth = 1.2;
    ctx.stroke();
    ctx.clip();

    // Header bảng
    ctx.fillStyle = '#0B4EA2';
    ctx.fillRect(PAD, y, CW, TBL_HEAD_H);
    ctx.fillStyle = '#FFD400';
    ctx.fillRect(PAD, y + TBL_HEAD_H - 3, CW, 3);

    const hasStandeeCol = filtered.some((r) => String(r.standee || '').trim().length > 0);
    const cols = hasStandeeCol
      ? [
          { key: 'stt', label: 'STT', w: 42, align: 'center' },
          { key: 'kenh', label: 'KÊNH', w: 60, align: 'center' },
          { key: 'store', label: 'SIÊU THỊ', w: 274, align: 'left' },
          { key: 'standee', label: 'STANDEE', w: 84, align: 'center' },
          { key: 'phuon', label: 'PHƯỚN', w: 84, align: 'center' },
          { key: 'rs', label: 'ROADSHOW', w: 108, align: 'center' },
          { key: 'mxh', label: 'MXH', w: 96, align: 'center' },
          { key: 'live', label: 'LIVESTREAM', w: 96, align: 'center' },
          { key: 'toroi', label: 'TỜ RƠI', w: 82, align: 'center' },
          { key: 'res', label: 'KẾT QUẢ', w: CW - (42 + 60 + 274 + 84 + 84 + 108 + 96 + 96 + 82), align: 'center' },
        ]
      : [
          { key: 'stt', label: 'STT', w: 44, align: 'center' },
          { key: 'kenh', label: 'KÊNH', w: 62, align: 'center' },
          { key: 'store', label: 'SIÊU THỊ', w: 320, align: 'left' },
          { key: 'phuon', label: 'PHƯỚN', w: 90, align: 'center' },
          { key: 'rs', label: 'ROADSHOW', w: 112, align: 'center' },
          { key: 'mxh', label: 'MXH', w: 102, align: 'center' },
          { key: 'live', label: 'LIVESTREAM', w: 102, align: 'center' },
          { key: 'toroi', label: 'TỜ RƠI', w: 86, align: 'center' },
          { key: 'res', label: 'KẾT QUẢ', w: CW - (44 + 62 + 320 + 90 + 112 + 102 + 102 + 86), align: 'center' },
        ];

    let cx = PAD;
    ctx.fillStyle = '#FFFFFF';
    ctx.font = '800 13px system-ui, -apple-system, sans-serif';
    for (const col of cols) {
      ctx.textAlign = col.align === 'left' ? 'left' : 'center';
      const tx = col.align === 'left' ? cx + 10 : cx + col.w / 2;
      ctx.fillText(col.label, tx, y + 27);
      cx += col.w;
    }

    const drawMetricPill = (px, py, pw, actual, target, status) => {
      const pillW = Math.min(pw - 12, 92);
      const pillH = 26;
      const rx = px + (pw - pillW) / 2;
      const ry = py + (ROW_H - pillH) / 2;
      drawRoundRect(ctx, rx, ry, pillW, pillH, 13);
      if (status === 'pass') {
        ctx.fillStyle = '#DCFCE7';
        ctx.fill();
        ctx.strokeStyle = '#86EFAC';
        ctx.lineWidth = 1;
        ctx.stroke();
        ctx.fillStyle = '#15803D';
      } else if (status === 'fail') {
        ctx.fillStyle = '#FEE2E2';
        ctx.fill();
        ctx.strokeStyle = '#FCA5A5';
        ctx.lineWidth = 1;
        ctx.stroke();
        ctx.fillStyle = '#DC2626';
      } else {
        ctx.fillStyle = '#F1F5F9';
        ctx.fill();
        ctx.strokeStyle = '#CBD5E1';
        ctx.lineWidth = 1;
        ctx.stroke();
        ctx.fillStyle = '#64748B';
      }
      ctx.textAlign = 'center';
      ctx.font = '800 13px system-ui, -apple-system, sans-serif';
      const sym = status === 'pass' ? ' ✓' : status === 'fail' ? ' ✕' : '';
      ctx.fillText(`${fmtNum(actual)}/${fmtNum(target)}${sym}`, px + pw / 2, py + ROW_H / 2 + 5);
    };

    const drawToRoiPill = (px, py, pw, val) => {
      const hasVal = val !== null && val !== undefined && val !== '';
      const num = hasVal ? Number(val) : null;
      const txt = hasVal && Number.isFinite(num) ? num.toLocaleString('vi-VN') : '—';
      const pillW = Math.min(pw - 12, 70);
      const pillH = 26;
      const rx = px + (pw - pillW) / 2;
      const ry = py + (ROW_H - pillH) / 2;
      drawRoundRect(ctx, rx, ry, pillW, pillH, 13);
      if (hasVal && num > 0) {
        ctx.fillStyle = '#DBEAFE';
        ctx.fill();
        ctx.strokeStyle = '#93C5FD';
        ctx.lineWidth = 1;
        ctx.stroke();
        ctx.fillStyle = '#1D4ED8';
      } else {
        ctx.fillStyle = '#F1F5F9';
        ctx.fill();
        ctx.strokeStyle = '#CBD5E1';
        ctx.lineWidth = 1;
        ctx.stroke();
        ctx.fillStyle = '#64748B';
      }
      ctx.textAlign = 'center';
      ctx.font = '800 13px system-ui, -apple-system, sans-serif';
      ctx.fillText(txt, px + pw / 2, py + ROW_H / 2 + 5);
    };

    let ry = y + TBL_HEAD_H;
    if (!filtered.length) {
      ctx.fillStyle = '#64748B';
      ctx.textAlign = 'center';
      ctx.font = '600 15px system-ui, -apple-system, sans-serif';
      ctx.fillText('Không có dữ liệu siêu thị.', PAD + CW / 2, ry + 29);
    } else {
      filtered.forEach((r, idx) => {
        if (r.overall === 'pass') ctx.fillStyle = '#F0FDF4';
        else ctx.fillStyle = idx % 2 === 1 ? '#F8FAFC' : '#FFFFFF';
        ctx.fillRect(PAD, ry, CW, ROW_H);

        ctx.strokeStyle = '#E2E8F0';
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(PAD, ry + ROW_H);
        ctx.lineTo(PAD + CW, ry + ROW_H);
        ctx.stroke();

        let x = PAD;
        const drawStatusText = (px, pw, rawVal) => {
          const val = String(rawVal || '').trim();
          const ok = /hoàn tất/i.test(val);
          ctx.textAlign = 'center';
          ctx.fillStyle = ok ? '#15803D' : val ? '#B45309' : '#94A3B8';
          ctx.font = '700 12.5px system-ui, -apple-system, sans-serif';
          ctx.fillText(ok ? '✓ Hoàn tất' : (truncateCanvasText(ctx, val || '—', pw - 10)), px + pw / 2, ry + ROW_H / 2 + 4.5);
        };

        for (const col of cols) {
          if (col.key === 'stt') {
            ctx.fillStyle = '#475569';
            ctx.textAlign = 'center';
            ctx.font = '700 13.5px system-ui, -apple-system, sans-serif';
            ctx.fillText(String(idx + 1), x + col.w / 2, ry + ROW_H / 2 + 5);
          } else if (col.key === 'kenh') {
            drawRoundRect(ctx, x + 8, ry + 11, col.w - 16, 24, 12);
            ctx.fillStyle = '#E0ECFF';
            ctx.fill();
            ctx.fillStyle = '#1D4ED8';
            ctx.textAlign = 'center';
            ctx.font = '800 12.5px system-ui, -apple-system, sans-serif';
            ctx.fillText(r.kenh || '—', x + col.w / 2, ry + ROW_H / 2 + 4.5);
          } else if (col.key === 'store') {
            ctx.textAlign = 'left';
            ctx.fillStyle = '#0F172A';
            ctx.font = '700 14px system-ui, -apple-system, sans-serif';
            const storeTxt = truncateCanvasText(ctx, `${r.ten_st} (${r.ma_st})`, col.w - 16);
            ctx.fillText(storeTxt, x + 10, ry + ROW_H / 2 + 5);
          } else if (col.key === 'standee') {
            drawStatusText(x, col.w, r.standee);
          } else if (col.key === 'phuon') {
            drawStatusText(x, col.w, r.phuon);
          } else if (col.key === 'rs') {
            drawMetricPill(x, ry, col.w, r.roadshow, r.target_roadshow, r.roadshow_status);
          } else if (col.key === 'mxh') {
            drawMetricPill(x, ry, col.w, r.mxh, r.target_mxh, r.mxh_status);
          } else if (col.key === 'live') {
            drawMetricPill(x, ry, col.w, r.livestream, r.target_livestream, r.livestream_status);
          } else if (col.key === 'toroi') {
            drawToRoiPill(x, ry, col.w, r.to_roi);
          } else if (col.key === 'res') {
            const resW = col.w - 16;
            drawRoundRect(ctx, x + 8, ry + 10, resW, 26, 13);
            ctx.textAlign = 'center';
            if (r.overall === 'pass') {
              ctx.fillStyle = '#15803D';
              ctx.fill();
              ctx.fillStyle = '#FFFFFF';
              ctx.font = '800 12.5px system-ui, -apple-system, sans-serif';
              ctx.fillText('✓ ĐẠT 3/3', x + col.w / 2, ry + ROW_H / 2 + 4.5);
            } else if (r.overall === 'fail') {
              ctx.fillStyle = '#DC2626';
              ctx.fill();
              ctx.fillStyle = '#FFFFFF';
              ctx.font = '800 12.5px system-ui, -apple-system, sans-serif';
              ctx.fillText('✕ CHƯA ĐẠT', x + col.w / 2, ry + ROW_H / 2 + 4.5);
            } else {
              ctx.fillStyle = '#E2E8F0';
              ctx.fill();
              ctx.fillStyle = '#475569';
              ctx.font = '700 12px system-ui, -apple-system, sans-serif';
              ctx.fillText('CHƯA NHẬP', x + col.w / 2, ry + ROW_H / 2 + 4.5);
            }
          }
          x += col.w;
        }

        ry += ROW_H;
      });
    }
    ctx.restore();

    // 4. Footer Ribbon ĐMX
    const fy = y + tableH + 14;
    drawRoundRect(ctx, PAD, fy, CW, FOOT_H, 10);
    ctx.fillStyle = '#0B4EA2';
    ctx.fill();
    ctx.fillStyle = '#FFD400';
    ctx.textAlign = 'center';
    ctx.font = '800 14px system-ui, -apple-system, sans-serif';
    ctx.fillText(
      `ĐIỆN MÁY XANH  ·  TRUYỀN THÔNG TẾT — ${String(tmState.sheetName || 'Quảng Ngãi').toUpperCase()}  ·  NGÀY ${dateText}`,
      W / 2,
      fy + 26
    );

    return new Promise((resolve) => canvas.toBlob(resolve, 'image/png', 0.96));
  }

  async function exportTetMediaPng() {
    const btn = el('tm-btn-export');
    if (btn) {
      btn.disabled = true;
      btn.textContent = '⏳ Đang xuất...';
    }
    try {
      const blob = await renderTetMediaCanvasBlob();
      if (!blob) throw new Error('Không tạo được ảnh PNG.');
      const safeProv = String(tmState.sheetName || 'QuangNgai')
        .normalize('NFD')
        .replace(/[\u0300-\u036f]/g, '')
        .replace(/[^a-zA-Z0-9]+/g, '_');
      const safeDate = String(tmState.selectedDate || 'ALL').replace(/[^0-9A-Za-z]+/g, '-');
      const filename = `TruyenThongTet_${safeProv}_${safeDate}.png`;
      const objUrl = URL.createObjectURL(blob);

      let modal = el('tm-export-modal');
      if (!modal) {
        modal = document.createElement('div');
        modal.id = 'tm-export-modal';
        modal.className = 'modal hidden';
        modal.setAttribute('role', 'dialog');
        modal.setAttribute('aria-modal', 'true');
        modal.innerHTML = `
          <div class="modal-backdrop" id="tm-exp-backdrop"></div>
          <div class="modal-dialog modal-lg">
            <div class="modal-head">
              <h3>📸 Ảnh báo cáo Truyền thông Tết</h3>
              <button type="button" class="icon-btn" id="tm-exp-close" aria-label="Đóng">&times;</button>
            </div>
            <div class="modal-body" style="max-height:72vh;overflow:auto;text-align:center;background:var(--surface-2)">
              <img id="tm-exp-preview" src="" alt="Ảnh báo cáo" style="max-width:100%;height:auto;border-radius:10px;box-shadow:0 6px 24px rgba(0,0,0,0.22)" />
            </div>
            <div class="modal-foot" style="display:flex;gap:8px;justify-content:flex-end;flex-wrap:wrap">
              <button type="button" class="btn btn-ghost btn-sm" id="tm-exp-cancel">Đóng</button>
              <button type="button" class="btn btn-ghost btn-sm" id="tm-exp-share">📤 Chia sẻ / Lưu ảnh</button>
              <a class="btn btn-primary btn-sm" id="tm-exp-download" download="">⬇️ Tải PNG</a>
            </div>
          </div>
        `;
        document.body.appendChild(modal);
        const closeExp = () => {
          modal.classList.add('hidden');
          const img = el('tm-exp-preview');
          if (img && img.dataset.objUrl) {
            URL.revokeObjectURL(img.dataset.objUrl);
            img.dataset.objUrl = '';
          }
        };
        el('tm-exp-backdrop')?.addEventListener('click', closeExp);
        el('tm-exp-close')?.addEventListener('click', closeExp);
        el('tm-exp-cancel')?.addEventListener('click', closeExp);
      }

      const prevImg = el('tm-exp-preview');
      if (prevImg.dataset.objUrl) URL.revokeObjectURL(prevImg.dataset.objUrl);
      prevImg.src = objUrl;
      prevImg.dataset.objUrl = objUrl;

      const dlBtn = el('tm-exp-download');
      dlBtn.href = objUrl;
      dlBtn.download = filename;

      const shareBtn = el('tm-exp-share');
      const canShareFile = typeof navigator !== 'undefined' && typeof navigator.share === 'function' && typeof File === 'function';
      shareBtn.classList.toggle('hidden', !canShareFile);
      shareBtn.onclick = async () => {
        try {
          const file = new File([blob], filename, { type: 'image/png' });
          if (navigator.canShare && !navigator.canShare({ files: [file] })) {
            dlBtn.click();
            return;
          }
          await navigator.share({ files: [file], title: `Báo cáo Truyền thông Tết — ${tmState.sheetName}` });
        } catch (err) {
          if (err?.name !== 'AbortError') dlBtn.click();
        }
      };

      modal.classList.remove('hidden');
    } catch (err) {
      if (typeof window.showToast === 'function') {
        window.showToast(err?.message || 'Không xuất được ảnh báo cáo.');
      }
    } finally {
      if (btn) {
        btn.disabled = false;
        btn.textContent = '📸 Xuất ảnh';
      }
    }
  }

  window.initTetMediaView = function () {
    loadTetMediaData(false);
  };

  window.resetTetMediaCache = function () {
    tmState.loaded = false;
    tmState.provinceCache = {};
    tmState.selectedDate = '';
  };
})();
