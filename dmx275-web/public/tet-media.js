(function () {
  'use strict';

  const tmState = {
    loaded: false,
    loading: false,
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

    for (const r of filtered) {
      if (r.overall === 'pass') passAll++;
      if (r.overall === 'empty') emptyCnt++;
      if (r.roadshow_status === 'pass') passRS++;
      if (r.mxh_status === 'pass') passMXH++;
      if (r.livestream_status === 'pass') passLive++;
    }

    const canManage = Boolean(tmState.access?.can_manage_staff || tmState.access?.can_toggle_tenant);
    const updatedStr = tmState.fetchedAt
      ? new Date(tmState.fetchedAt).toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit', second: '2-digit' })
      : '';

    const dateOptions = [
      ...tmState.dates.map((d) => `<option value="${esc(d)}" ${tmState.selectedDate === d ? 'selected' : ''}>Ngày ${esc(d)}</option>`),
      `<option value="ALL" ${tmState.selectedDate === 'ALL' ? 'selected' : ''}>Tất cả ngày (${tmState.dates.length})</option>`,
    ].join('');

    const channelOptions = [
      `<option value="ALL" ${tmState.selectedChannel === 'ALL' ? 'selected' : ''}>Tất cả kênh</option>`,
      ...tmState.channels.map((c) => `<option value="${esc(c)}" ${tmState.selectedChannel === c ? 'selected' : ''}>Kênh ${esc(c)}</option>`),
    ].join('');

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
                <td class="tm-c-res">${renderOverallBadge(r.overall)}</td>
                <td class="tm-c-folder"><div class="tm-folder-actions">${folderBtns.join('')}</div></td>
              </tr>
            `;
          })
          .join('')
      : `<tr><td colspan="8"><div class="empty-state">Không có siêu thị nào khớp bộ lọc.</div></td></tr>`;

    root.innerHTML = `
      <div class="admin-card tm-header-card">
        <div class="admin-card-head">
          <div>
            <h3>🎊 Truyền thông Tết — ${esc(tmState.sheetName)}</h3>
            <p class="muted">So sánh thực hiện <strong>Roadshow / MXH / Livestream</strong> (cột H/I/J) với chỉ tiêu (cột N/O/P) · Bấm cột K để kiểm chứng thư mục &amp; xem ảnh.${updatedStr ? ` · Cập nhật ${esc(updatedStr)}` : ''}</p>
          </div>
          <div class="admin-head-btns">
            ${canManage ? '<button type="button" class="btn btn-ghost btn-sm" id="tm-btn-perms">👥 Phân quyền NV</button>' : ''}
            ${tmState.sheetUrl ? `<a class="btn btn-ghost btn-sm" href="${esc(tmState.sheetUrl)}" target="_blank" rel="noopener noreferrer">📊 Mở Sheet</a>` : ''}
            <button type="button" class="btn btn-primary btn-sm" id="tm-btn-refresh" ${tmState.loading ? 'disabled' : ''}>${tmState.loading ? '⏳ Đang tải...' : '🔄 Làm mới'}</button>
          </div>
        </div>

        <div class="tm-kpi-grid">
          <div class="tm-kpi-card">
            <span>Tổng siêu thị</span>
            <strong>${total}</strong>
            <small>${emptyCnt} chưa nhập</small>
          </div>
          <div class="tm-kpi-card is-ok">
            <span>Đạt đủ 3/3</span>
            <strong>${passAll} / ${total}</strong>
            <small>${total ? Math.round((passAll / total) * 100) : 0}% hoàn thành</small>
          </div>
          <div class="tm-kpi-card">
            <span>🛵 Roadshow (H≥N)</span>
            <strong>${passRS} / ${total}</strong>
            <small>Đạt chỉ tiêu ngày</small>
          </div>
          <div class="tm-kpi-card">
            <span>📱 MXH (I≥O)</span>
            <strong>${passMXH} / ${total}</strong>
            <small>Đạt chỉ tiêu ngày</small>
          </div>
          <div class="tm-kpi-card">
            <span>🎥 Livestream (J≥P)</span>
            <strong>${passLive} / ${total}</strong>
            <small>Đạt chỉ tiêu ngày</small>
          </div>
        </div>

        <div class="tm-filter-bar">
          <select id="tm-date-select" aria-label="Chọn ngày">${dateOptions}</select>
          <select id="tm-channel-select" aria-label="Lọc kênh">${channelOptions}</select>
          <select id="tm-status-select" aria-label="Lọc trạng thái">
            <option value="ALL" ${tmState.selectedStatus === 'ALL' ? 'selected' : ''}>Tất cả kết quả</option>
            <option value="pass" ${tmState.selectedStatus === 'pass' ? 'selected' : ''}>✅ Đạt đủ 3/3</option>
            <option value="fail" ${tmState.selectedStatus === 'fail' ? 'selected' : ''}>⚠️ Chưa đạt</option>
            <option value="empty" ${tmState.selectedStatus === 'empty' ? 'selected' : ''}>⏳ Chưa nhập</option>
          </select>
          <input id="tm-search" type="search" value="${esc(tmState.search)}" placeholder="🔍 Tìm tên siêu thị, mã ST..." />
        </div>
      </div>

      <div class="admin-card tm-table-card">
        <div class="table-wrap">
          <table class="data-table tm-table">
            <thead>
              <tr>
                <th style="width:40px;text-align:center">#</th>
                <th style="width:66px;text-align:center">Kênh</th>
                <th>Siêu thị</th>
                <th style="width:110px;text-align:center">Roadshow<br><small>(H / N)</small></th>
                <th style="width:110px;text-align:center">MXH<br><small>(I / O)</small></th>
                <th style="width:110px;text-align:center">Livestream<br><small>(J / P)</small></th>
                <th style="width:118px;text-align:center">Kết quả</th>
                <th style="width:160px;text-align:center">Folder minh chứng (K)</th>
              </tr>
            </thead>
            <tbody>${tableRowsHtml}</tbody>
          </table>
        </div>
      </div>
    `;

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
    el('tm-btn-refresh')?.addEventListener('click', () => loadTetMediaData(true));
    el('tm-btn-perms')?.addEventListener('click', openTetMediaPermsModal);

    root.querySelectorAll('.tm-folder-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const fid = btn.dataset.folderId;
        const fname = btn.dataset.folderName || 'Folder minh chứng';
        if (fid) openDriveBrowser(fid, fname, true);
      });
    });
  }

  async function loadTetMediaData(force = false) {
    const root = el('tet-media-root');
    if (!root) return;
    if (tmState.loading) return;
    if (tmState.loaded && !force) {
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
      const data = await window.apiFetch('/api/tet-media');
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
    } catch (err) {
      root.innerHTML = `
        <div class="admin-card">
          <div class="alert alert-error">${esc(err?.message || 'Không tải được dữ liệu Truyền thông Tết.')}</div>
          <div style="margin-top:10px">
            <button type="button" class="btn btn-primary btn-sm" id="tm-btn-retry">🔄 Thử lại</button>
          </div>
        </div>
      `;
      el('tm-btn-retry')?.addEventListener('click', () => loadTetMediaData(true));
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
              .map(
                (f) => `
                <button type="button" class="tm-drive-folder-card" data-fid="${esc(f.id)}" data-fname="${esc(f.name)}">
                  <span class="tm-df-ico">📁</span>
                  <span class="tm-df-name">${esc(f.name)}</span>
                  <span class="tm-df-arrow">›</span>
                </button>
              `
              )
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
      const toggleHtml = data.can_toggle_tenant
        ? `
          <div class="tm-perm-tenant-box">
            <label class="tm-perm-toggle-row">
              <div>
                <strong>Bật tab cho siêu thị / cụm "${esc(data.tenant_id)}"</strong>
                <div class="muted" style="font-size:0.78rem">Khi bật, Admin cụm này sẽ thấy tab Truyền thông Tết và được chọn nhân viên sử dụng.</div>
              </div>
              <input type="checkbox" id="tm-perm-tenant-enabled" ${data.tenant_enabled ? 'checked' : ''} />
            </label>
          </div>
        `
        : '';

      const staffListHtml = staff.length
        ? `
          <div class="tm-perm-staff-head">
            <strong>Chọn nhân viên được xem tab (${staff.filter((s) => s.allowed).length}/${staff.length})</strong>
            <div style="display:flex;gap:6px">
              <button type="button" class="btn btn-ghost btn-sm" id="tm-perm-all">Chọn hết</button>
              <button type="button" class="btn btn-ghost btn-sm" id="tm-perm-none">Bỏ hết</button>
            </div>
          </div>
          <div class="tm-perm-staff-list">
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
          </div>
        `
        : '<div class="empty-state" style="padding:14px">Chưa có tài khoản nhân viên thường nào trong cụm này.</div>';

      body.innerHTML = `${toggleHtml}${staffListHtml}`;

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
      const tenantChk = el('tm-perm-tenant-enabled');
      if (tenantChk) {
        payload.tenant_enabled = Boolean(tenantChk.checked);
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

  window.initTetMediaView = function () {
    loadTetMediaData(false);
  };

  window.resetTetMediaCache = function () {
    tmState.loaded = false;
    tmState.selectedDate = '';
  };
})();
