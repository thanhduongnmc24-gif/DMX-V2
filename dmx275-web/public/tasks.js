(function () {
  'use strict';

  function todayIsoVn() {
    const now = new Date();
    const vn = new Date(now.getTime() + 7 * 3600 * 1000);
    return vn.toISOString().slice(0, 10);
  }

  function currentWeekKeyVn() {
    const now = new Date();
    const vn = new Date(now.getTime() + 7 * 3600 * 1000);
    const d = new Date(Date.UTC(vn.getUTCFullYear(), vn.getUTCMonth(), vn.getUTCDate()));
    const dayNum = d.getUTCDay() || 7;
    d.setUTCDate(d.getUTCDate() + 4 - dayNum);
    const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
    const weekNo = Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    return `${d.getUTCFullYear()}-W${String(weekNo).padStart(2, '0')}`;
  }

  function shiftDateIso(iso, deltaDays) {
    const parts = String(iso || '').split('-').map(Number);
    if (parts.length !== 3) return todayIsoVn();
    const d = new Date(Date.UTC(parts[0], parts[1] - 1, parts[2] + deltaDays));
    return d.toISOString().slice(0, 10);
  }

  function shiftWeekKey(wk, deltaWeeks) {
    const m = /^(\d{4})-W(\d{2})$/.exec(String(wk || ''));
    if (!m) return currentWeekKeyVn();
    const year = Number(m[1]);
    const week = Number(m[2]);
    // Monday of ISO week 1
    const jan4 = new Date(Date.UTC(year, 0, 4));
    const day = jan4.getUTCDay() || 7;
    const monW1 = new Date(Date.UTC(year, 0, 4 - day + 1));
    const target = new Date(monW1.getTime() + (week - 1 + deltaWeeks) * 7 * 86400000);
    const d = new Date(Date.UTC(target.getUTCFullYear(), target.getUTCMonth(), target.getUTCDate()));
    const dn = d.getUTCDay() || 7;
    d.setUTCDate(d.getUTCDate() + 4 - dn);
    const ys = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
    const wn = Math.ceil((((d - ys) / 86400000) + 1) / 7);
    return `${d.getUTCFullYear()}-W${String(wn).padStart(2, '0')}`;
  }

  function formatDateDisplay(iso) {
    const p = String(iso || '').split('-');
    if (p.length !== 3) return iso;
    return `${p[2]}/${p[1]}/${p[0]}`;
  }

  function formatWeekRange(wk) {
    const m = /^(\d{4})-W(\d{2})$/.exec(String(wk || ''));
    if (!m) return wk;
    const year = Number(m[1]);
    const week = Number(m[2]);
    const jan4 = new Date(Date.UTC(year, 0, 4));
    const day = jan4.getUTCDay() || 7;
    const mon = new Date(Date.UTC(year, 0, 4 - day + 1 + (week - 1) * 7));
    const sun = new Date(mon.getTime() + 6 * 86400000);
    const f = (d) => `${String(d.getUTCDate()).padStart(2, '0')}/${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
    return `Tuần ${week} (${f(mon)} – ${f(sun)})`;
  }

  function esc(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function el(id) {
    return document.getElementById(id);
  }

  const tkState = {
    rootId: 'tasks-staff-root',
    loading: false,
    scope: 'day',
    dayKey: todayIsoVn(),
    weekKey: currentWeekKeyVn(),
    statusFilter: 'ALL',
    assigneeFilter: 'ALL',
    search: '',
    tasks: [],
    staff: [],
    summary: { total: 0, done: 0, in_progress: 0, todo: 0, avg_progress: 0 },
    access: { can_manage_tasks: false, can_manage_permissions: false, can_toggle_tenant: false, tenant_enabled: false },
    currentUsername: '',
    editingTaskId: null,
    expandedIds: new Set(),
  };

  function activePeriodKey() {
    return tkState.scope === 'week' ? tkState.weekKey : tkState.dayKey;
  }

  function getFilteredTasks() {
    const q = tkState.search.trim().toLowerCase();
    return tkState.tasks.filter((t) => {
      if (tkState.statusFilter === 'unfinished' && t.status === 'done') return false;
      if (tkState.statusFilter === 'done' && t.status !== 'done') return false;
      if (tkState.statusFilter === 'in_progress' && t.status !== 'in_progress') return false;
      if (tkState.statusFilter === 'todo' && t.status !== 'todo') return false;
      if (tkState.assigneeFilter !== 'ALL') {
        if (!t.assignees.some((a) => a.username === tkState.assigneeFilter)) return false;
      }
      if (q) {
        const hay = `${t.title} ${t.note} ${t.assignees.map((a) => `${a.display_name} ${a.username}`).join(' ')}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }

  function priorityBadge(pri) {
    if (pri === 'urgent') return '<span class="tk-pri is-urgent">🔥 Khẩn</span>';
    if (pri === 'high') return '<span class="tk-pri is-high">⚡ Cao</span>';
    return '';
  }

  function statusBadge(st, pct) {
    if (st === 'done') return '<span class="tk-st is-done">✅ Đã xong</span>';
    if (st === 'in_progress') return `<span class="tk-st is-prog">🔄 ${pct}%</span>`;
    return '<span class="tk-st is-todo">⏳ Chưa làm</span>';
  }

  function formatShortDate(iso) {
    const p = String(iso || '').split('-');
    if (p.length !== 3) return String(iso || '');
    return `${p[2]}/${p[1]}`;
  }

  function formatTaskDateBadge(t) {
    const s = String(t?.start_date || t?.period_key || '').trim();
    const e = String(t?.end_date || s).trim();
    if (!s) return '';
    if (e && e > s) return `${formatShortDate(s)} → ${formatShortDate(e)}`;
    return formatShortDate(s);
  }

  function avatarInitial(name) {
    const clean = String(name || '').trim();
    if (!clean) return '?';
    const parts = clean.split(/\s+/).filter(Boolean);
    const last = parts[parts.length - 1] || clean;
    return last.charAt(0).toUpperCase();
  }

  function formatTaskNoteHtml(note) {
    const lines = String(note || '')
      .split(/\r?\n/)
      .map((l) => l.trim().replace(/^[-•*▪]\s*/, ''))
      .filter(Boolean);
    if (!lines.length) return '';
    return `<ul class="tk-note-list">${lines.map((l) => `<li>${esc(l)}</li>`).join('')}</ul>`;
  }

  const TK_ICO = {
    lock: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg>',
    refresh: '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a9 9 0 1 1-2.64-6.36"/><polyline points="21 3 21 9 15 9"/></svg>',
    calendar: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="18" rx="2"/><line x1="16" y1="2" x2="16" y2="6"/><line x1="8" y1="2" x2="8" y2="6"/><line x1="3" y1="10" x2="21" y2="10"/></svg>',
    search: '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="11" cy="11" r="7"/><line x1="21" y1="21" x2="16.65" y2="16.65"/></svg>',
    chevDown: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"><polyline points="6 9 12 15 18 9"/></svg>',
    chevUp: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"><polyline points="18 15 12 9 6 15"/></svg>',
    comment: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/></svg>',
    edit: '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20h9"/><path d="M16.5 3.5a2.12 2.12 0 0 1 3 3L7 19l-4 1 1-4Z"/></svg>',
    trash: '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M10 11v6"/><path d="M14 11v6"/><path d="M9 6V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/></svg>',
    check: '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>',
  };

  function renderTasks() {
    const root = el(tkState.rootId);
    if (!root) return;

    const filtered = getFilteredTasks();
    const sum = tkState.summary || { total: 0, done: 0, in_progress: 0, todo: 0, avg_progress: 0 };
    const canManage = Boolean(tkState.access?.can_manage_tasks);
    const canPerms = Boolean(tkState.access?.can_manage_permissions || tkState.access?.can_toggle_tenant);

    const staffFilterOpts = [
      `<option value="ALL" ${tkState.assigneeFilter === 'ALL' ? 'selected' : ''}>Tất cả NV</option>`,
      ...tkState.staff.map((s) => `<option value="${esc(s.username)}" ${tkState.assigneeFilter === s.username ? 'selected' : ''}>${esc(s.display_name)}</option>`),
    ].join('');

    const cardsHtml = filtered.length
      ? filtered
          .map((t) => {
            const isOpen = tkState.expandedIds.has(t.id);
            let leadIconHtml = '';
            let leadCls = 'is-norm';
            if (t.status === 'done') {
              leadIconHtml = TK_ICO.check;
              leadCls = 'is-done';
            } else if (t.priority === 'urgent') {
              leadIconHtml = '<span class="tk-pri-emoji">🔥</span>';
              leadCls = 'is-urgent';
            } else if (t.priority === 'high') {
              leadIconHtml = '<span class="tk-pri-emoji">⚡</span>';
              leadCls = 'is-high';
            } else {
              leadIconHtml = TK_ICO.check;
              leadCls = 'is-norm';
            }

            const firstAsg = t.assignees.length === 1
              ? t.assignees[0].display_name
              : t.assignees.length > 1
              ? `${t.assignees[0].display_name} +${t.assignees.length - 1}`
              : '';
            const dateBadge = formatTaskDateBadge(t);
            const subMeta = [firstAsg, dateBadge].filter(Boolean).join(' · ');
            const pctCls = t.avg_progress >= 100 ? 'is-done' : t.avg_progress > 0 ? 'is-prog' : 'is-todo';

            const assigneesHtml = isOpen
              ? t.assignees
                  .map((a) => {
                    const canEditThis = canManage || a.username === tkState.currentUsername;
                    const fillCls = a.progress >= 100 ? 'is-done' : a.progress > 0 ? 'is-prog' : 'is-todo';
                    const updTime = a.updated_at
                      ? new Date(a.updated_at).toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' })
                      : '';
                    return `
                      <div class="tk-assignee-box" data-task-id="${esc(t.id)}" data-assignee="${esc(a.username)}">
                        <div class="tk-asg-head">
                          <div class="tk-asg-name">
                            <span class="tk-asg-avatar ${fillCls}">${esc(avatarInitial(a.display_name))}</span>
                            <strong>${esc(a.display_name)}</strong>
                            ${updTime ? `<span class="tk-asg-time">· ${esc(updTime)}</span>` : ''}
                          </div>
                          <span class="tk-asg-pct ${fillCls}">${a.progress}%</span>
                        </div>
                        <div class="tk-bar-track"><div class="tk-bar-fill ${fillCls}" style="width:${a.progress}%"></div></div>
                        ${a.progress_note ? `<div class="tk-asg-note">${TK_ICO.comment}<span>${esc(a.progress_note)}</span></div>` : ''}
                        ${
                          canEditThis
                            ? `
                              <div class="tk-upd-row">
                                <div class="tk-quick-pcts">
                                  ${[0, 25, 50, 75, 100]
                                    .map(
                                      (v) =>
                                        `<button type="button" class="tk-qpct ${a.progress === v ? 'active' : ''}" data-qpct="${v}">${v}%</button>`
                                    )
                                    .join('')}
                                </div>
                                <input type="range" min="0" max="100" step="5" value="${a.progress}" class="tk-range-inp" style="--tk-val:${a.progress}%" aria-label="Tiến độ phần trăm" />
                                <div class="tk-upd-save-row">
                                  <input type="text" class="tk-note-inp" value="${esc(a.progress_note)}" placeholder="Ghi chú tiến độ..." />
                                  <button type="button" class="tk-btn-save-prog">Lưu</button>
                                </div>
                              </div>
                            `
                            : ''
                        }
                      </div>
                    `;
                  })
                  .join('')
              : '';

            return `
              <div class="tk-card tk-card-${esc(t.status)} ${isOpen ? 'is-open' : ''}">
                <button type="button" class="tk-row-toggle" data-toggle-tid="${esc(t.id)}" aria-expanded="${isOpen ? 'true' : 'false'}">
                  <span class="tk-row-left">
                    <span class="tk-pri-box ${leadCls}">${leadIconHtml}</span>
                    <span class="tk-row-text">
                      <span class="tk-row-title">${esc(t.title)}</span>
                      ${subMeta ? `<span class="tk-row-asg">${esc(subMeta)}</span>` : ''}
                    </span>
                  </span>
                  <span class="tk-row-right">
                    <span class="tk-row-pct ${pctCls}">${t.avg_progress}%</span>
                    <span class="tk-row-chev">${isOpen ? TK_ICO.chevUp : TK_ICO.chevDown}</span>
                  </span>
                </button>
                ${
                  isOpen
                    ? `
                      <div class="tk-card-body">
                        ${t.note ? `<div class="tk-card-note">${formatTaskNoteHtml(t.note)}</div>` : ''}
                        <div class="tk-assignees-list">${assigneesHtml}</div>
                        <div class="tk-card-foot">
                          <span>Giao bởi <strong>${esc(t.created_by_name)}</strong></span>
                          ${
                            canManage
                              ? `<div class="tk-card-acts">
                                  <button type="button" class="tk-act-btn tk-btn-edit" data-tid="${esc(t.id)}">${TK_ICO.edit} Sửa</button>
                                  <button type="button" class="tk-act-btn is-del tk-btn-del" data-tid="${esc(t.id)}">${TK_ICO.trash} Xóa</button>
                                </div>`
                              : ''
                          }
                        </div>
                      </div>
                    `
                    : ''
                }
              </div>
            `;
          })
          .join('')
      : `<div class="empty-state">Chưa có công việc nào trong 30 ngày gần nhất.${canManage ? ' Bấm "+ Giao" để tạo mới.' : ''}</div>`;

    root.innerHTML = `
      <div class="tk-shell-head">
        <div class="tk-top-row">
          <div class="tk-head-badge">${TK_ICO.calendar}<span>30 ngày gần nhất</span></div>
          <div class="tk-top-actions">
            ${canManage ? '<button type="button" class="tk-btn-primary" id="tk-btn-new">+ Giao</button>' : ''}
            ${canPerms ? `<button type="button" class="tk-btn-soft" id="tk-btn-perms">${TK_ICO.lock} Quyền</button>` : ''}
            <button type="button" class="tk-btn-icon" id="tk-btn-refresh" ${tkState.loading ? 'disabled' : ''} title="Làm mới">${TK_ICO.refresh}</button>
          </div>
        </div>

        <div class="tk-mini-sum">
          <div class="tk-mini-sum-top">
            <span class="tk-ms-pct">${sum.avg_progress}%</span>
            <div class="tk-ms-stats">
              <span class="tk-ms-item is-done">Xong <b>${sum.done}/${sum.total}</b></span>
              <span class="tk-ms-dot">·</span>
              <span class="tk-ms-item is-prog">Đang <b>${sum.in_progress}</b></span>
              <span class="tk-ms-dot">·</span>
              <span class="tk-ms-item is-todo">Chưa <b>${sum.todo}</b></span>
            </div>
          </div>
          <div class="tk-ms-bar"><div class="tk-ms-bar-fill" style="width:${Math.min(100, Math.max(0, sum.avg_progress))}%"></div></div>
        </div>

        <div class="tk-filter-bar ${canManage ? 'has-staff' : ''}">
          <select id="tk-status-filter" aria-label="Lọc trạng thái">
            <option value="ALL" ${tkState.statusFilter === 'ALL' ? 'selected' : ''}>Tất cả (${sum.total})</option>
            <option value="unfinished" ${tkState.statusFilter === 'unfinished' ? 'selected' : ''}>Chưa xong (${sum.in_progress + sum.todo})</option>
            <option value="in_progress" ${tkState.statusFilter === 'in_progress' ? 'selected' : ''}>Đang làm (${sum.in_progress})</option>
            <option value="todo" ${tkState.statusFilter === 'todo' ? 'selected' : ''}>Chưa làm (${sum.todo})</option>
            <option value="done" ${tkState.statusFilter === 'done' ? 'selected' : ''}>Đã xong (${sum.done})</option>
          </select>
          ${canManage ? `<select id="tk-staff-filter" aria-label="Lọc nhân viên">${staffFilterOpts}</select>` : ''}
          <div class="tk-search-wrap">
            ${TK_ICO.search}
            <input id="tk-search-inp" type="search" value="${esc(tkState.search)}" placeholder="Tìm việc..." />
          </div>
        </div>
      </div>

      <div class="tk-list">${cardsHtml}</div>
    `;

    // Bind events
    el('tk-status-filter')?.addEventListener('change', (e) => {
      tkState.statusFilter = e.target.value;
      renderTasks();
    });
    el('tk-staff-filter')?.addEventListener('change', (e) => {
      tkState.assigneeFilter = e.target.value;
      renderTasks();
    });
    el('tk-search-inp')?.addEventListener('input', (e) => {
      tkState.search = e.target.value;
      renderTasks();
      const inp = el('tk-search-inp');
      if (inp) {
        inp.focus();
        inp.setSelectionRange(inp.value.length, inp.value.length);
      }
    });

    el('tk-btn-refresh')?.addEventListener('click', () => loadTasks());
    el('tk-btn-new')?.addEventListener('click', () => openTaskEditorModal(null));
    el('tk-btn-perms')?.addEventListener('click', openTasksPermsModal);

    // Toggle 1-line collapsed task row -> expand/collapse
    root.querySelectorAll('.tk-row-toggle').forEach((btn) => {
      btn.addEventListener('click', () => {
        const tid = btn.dataset.toggleTid;
        if (!tid) return;
        if (tkState.expandedIds.has(tid)) tkState.expandedIds.delete(tid);
        else tkState.expandedIds.add(tid);
        renderTasks();
      });
    });

    // Edit & Delete task
    root.querySelectorAll('.tk-btn-edit').forEach((btn) => {
      btn.addEventListener('click', () => {
        const found = tkState.tasks.find((x) => x.id === btn.dataset.tid);
        if (found) openTaskEditorModal(found);
      });
    });
    root.querySelectorAll('.tk-btn-del').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const tid = btn.dataset.tid;
        if (!tid || !confirm('Xóa công việc này?')) return;
        try {
          await window.apiFetch(`/api/tasks/${encodeURIComponent(tid)}`, { method: 'DELETE' });
          if (typeof window.showToast === 'function') window.showToast('Đã xóa công việc.');
          loadTasks();
        } catch (err) {
          if (typeof window.showToast === 'function') window.showToast(err?.message || 'Không xóa được.');
        }
      });
    });

    // Progress controls per assignee
    root.querySelectorAll('.tk-assignee-box').forEach((box) => {
      const range = box.querySelector('.tk-range-inp');
      const pctLabel = box.querySelector('.tk-asg-pct');
      const fillBar = box.querySelector('.tk-bar-fill');
      const noteInp = box.querySelector('.tk-note-inp');
      const saveBtn = box.querySelector('.tk-btn-save-prog');

      const syncPreview = (val) => {
        const p = Math.max(0, Math.min(100, Number(val) || 0));
        if (range) {
          range.value = String(p);
          range.style.setProperty('--tk-val', `${p}%`);
        }
        if (pctLabel) pctLabel.textContent = `${p}%`;
        if (fillBar) fillBar.style.width = `${p}%`;
        box.querySelectorAll('.tk-qpct').forEach((qb) => {
          qb.classList.toggle('active', Number(qb.dataset.qpct) === p);
        });
      };

      box.querySelectorAll('.tk-qpct').forEach((qb) => {
        qb.addEventListener('click', () => syncPreview(Number(qb.dataset.qpct)));
      });
      range?.addEventListener('input', (e) => syncPreview(e.target.value));

      saveBtn?.addEventListener('click', async () => {
        const taskId = box.dataset.taskId;
        const assignee = box.dataset.assignee;
        const progress = Number(range?.value || 0);
        const progressNote = noteInp?.value || '';
        saveBtn.disabled = true;
        saveBtn.textContent = '⏳';
        try {
          await window.apiFetch('/api/tasks/progress', {
            method: 'POST',
            body: JSON.stringify({
              task_id: taskId,
              assignee_username: assignee,
              progress,
              progress_note: progressNote,
            }),
          });
          if (typeof window.showToast === 'function') {
            window.showToast(`Đã cập nhật tiến độ ${progress}%.`);
          }
          await loadTasks();
        } catch (err) {
          if (typeof window.showToast === 'function') window.showToast(err?.message || 'Không lưu được tiến độ.');
        } finally {
          saveBtn.disabled = false;
          saveBtn.textContent = 'Lưu';
        }
      });
    });
  }

  async function loadTasks() {
    const root = el(tkState.rootId);
    if (!root) return;
    tkState.loading = true;
    try {
      const data = await window.apiFetch('/api/tasks');
      tkState.tasks = Array.isArray(data.tasks) ? data.tasks : [];
      tkState.staff = Array.isArray(data.staff) ? data.staff : [];
      tkState.summary = data.summary || { total: 0, done: 0, in_progress: 0, todo: 0, avg_progress: 0 };
      tkState.access = data.access || tkState.access;
      tkState.currentUsername = String(data.current_username || '').toLowerCase();
    } catch (err) {
      root.innerHTML = `<div class="admin-card"><div class="alert alert-error">${esc(err?.message || 'Không tải được danh sách công việc.')}</div></div>`;
      tkState.loading = false;
      return;
    } finally {
      tkState.loading = false;
    }
    renderTasks();
  }

  /* ==================== MODAL TẠO / SỬA CÔNG VIỆC ==================== */
  function ensureTaskModal() {
    let modal = el('tk-edit-modal');
    if (modal) return modal;
    modal = document.createElement('div');
    modal.id = 'tk-edit-modal';
    modal.className = 'modal hidden';
    modal.setAttribute('role', 'dialog');
    modal.setAttribute('aria-modal', 'true');
    modal.innerHTML = `
      <div class="modal-backdrop" id="tk-ed-backdrop"></div>
      <div class="modal-dialog modal-sm tk-modal-dialog">
        <div class="modal-head tk-modal-head">
          <h3 id="tk-ed-title">Giao việc mới</h3>
          <button type="button" class="icon-btn tk-modal-close" id="tk-ed-close" aria-label="Đóng">&times;</button>
        </div>
        <div class="modal-body tk-modal-body" id="tk-ed-body"></div>
        <div class="modal-foot tk-modal-foot">
          <button type="button" class="tk-act-btn" id="tk-ed-cancel">Hủy</button>
          <button type="button" class="tk-btn-primary" id="tk-ed-save">Lưu công việc</button>
        </div>
      </div>
    `;
    document.body.appendChild(modal);
    const close = () => modal.classList.add('hidden');
    el('tk-ed-backdrop')?.addEventListener('click', close);
    el('tk-ed-close')?.addEventListener('click', close);
    el('tk-ed-cancel')?.addEventListener('click', close);
    el('tk-ed-save')?.addEventListener('click', submitTaskEditor);
    return modal;
  }

  function openTaskEditorModal(task) {
    const modal = ensureTaskModal();
    tkState.editingTaskId = task ? task.id : null;
    el('tk-ed-title').textContent = task ? 'Sửa công việc' : 'Giao việc mới';

    const today = todayIsoVn();
    const curStart = task?.start_date || task?.period_key || today;
    const curEnd = task?.end_date || curStart;
    const curScope = curEnd > curStart || task?.scope === 'range' ? 'range' : 'day';
    const curPri = task ? task.priority : 'normal';
    const selectedSet = new Set((task?.assignees || []).map((a) => a.username));

    const staffHtml = tkState.staff.length
      ? tkState.staff
          .map(
            (s) => `
            <label class="tk-staff-pick-item${selectedSet.has(s.username) ? ' is-checked' : ''}">
              <input type="checkbox" class="tk-asg-chk" value="${esc(s.username)}" ${selectedSet.has(s.username) ? 'checked' : ''} />
              <span class="tk-asg-avatar">${esc(avatarInitial(s.display_name))}</span>
              <span class="tk-staff-pick-info">
                <strong>${esc(s.display_name)}</strong>
                <span>@${esc(s.username)}</span>
              </span>
              <span class="tk-staff-pick-chk">${TK_ICO.check}</span>
            </label>
          `
          )
          .join('')
      : '<div class="muted">Chưa có tài khoản nhân viên trong cụm.</div>';

    el('tk-ed-body').innerHTML = `
      <div class="tk-m-field">
        <label for="tk-f-title">Nội dung công việc *</label>
        <input id="tk-f-title" class="tk-m-inp" type="text" value="${esc(task?.title || '')}" placeholder="VD: Kiểm tra trưng bày khu Tivi, dán tem giá mới..." />
      </div>
      <div class="tk-m-field">
        <label for="tk-f-note">Ghi chú chi tiết</label>
        <textarea id="tk-f-note" class="tk-m-textarea" rows="3" placeholder="Mỗi dòng sẽ hiển thị thành 1 gạch đầu dòng...">${esc(task?.note || '')}</textarea>
      </div>
      <div class="tk-m-field">
        <label>Thời gian thực hiện</label>
        <div class="tk-modal-seg" id="tk-f-scope-seg" data-scope="${curScope}">
          <button type="button" class="tk-modal-seg-btn${curScope === 'day' ? ' active' : ''}" data-val="day">1 ngày</button>
          <button type="button" class="tk-modal-seg-btn${curScope === 'range' ? ' active' : ''}" data-val="range">Nhiều ngày</button>
        </div>
      </div>
      <div class="tk-m-dates-grid${curScope === 'range' ? ' is-range' : ''}" id="tk-f-dates-row">
        <div class="tk-m-field">
          <label for="tk-f-start" id="tk-f-start-lbl">${curScope === 'range' ? 'Từ ngày' : 'Ngày thực hiện'}</label>
          <label class="tk-m-date-box">
            ${TK_ICO.calendar}
            <span id="tk-f-start-txt">${esc(formatDateDisplay(curStart))}</span>
            <input id="tk-f-start" type="date" value="${esc(curStart)}" />
          </label>
        </div>
        <div class="tk-m-field${curScope === 'range' ? '' : ' hidden'}" id="tk-f-end-wrap">
          <label for="tk-f-end">Đến ngày</label>
          <label class="tk-m-date-box">
            ${TK_ICO.calendar}
            <span id="tk-f-end-txt">${esc(formatDateDisplay(curEnd))}</span>
            <input id="tk-f-end" type="date" value="${esc(curEnd)}" min="${esc(curStart)}" />
          </label>
        </div>
      </div>
      <div class="tk-m-field">
        <label>Độ ưu tiên</label>
        <div class="tk-pri-seg" id="tk-f-pri-seg" data-pri="${curPri}">
          <button type="button" class="tk-pri-seg-btn${curPri === 'normal' ? ' active' : ''}" data-val="normal">✓ Bình thường</button>
          <button type="button" class="tk-pri-seg-btn is-high${curPri === 'high' ? ' active' : ''}" data-val="high">⚡ Cao</button>
          <button type="button" class="tk-pri-seg-btn is-urgent${curPri === 'urgent' ? ' active' : ''}" data-val="urgent">🔥 Khẩn cấp</button>
        </div>
      </div>
      <div class="tk-m-field">
        <label>Chỉ định nhân viên thực hiện *</label>
        <div class="tk-staff-pick-list">${staffHtml}</div>
      </div>
    `;

    const scopeSeg = el('tk-f-scope-seg');
    const priSeg = el('tk-f-pri-seg');
    const datesRow = el('tk-f-dates-row');
    const startInp = el('tk-f-start');
    const endInp = el('tk-f-end');
    const startTxt = el('tk-f-start-txt');
    const endTxt = el('tk-f-end-txt');
    const endWrap = el('tk-f-end-wrap');
    const startLbl = el('tk-f-start-lbl');

    scopeSeg?.querySelectorAll('.tk-modal-seg-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const next = btn.dataset.val === 'range' ? 'range' : 'day';
        scopeSeg.dataset.scope = next;
        scopeSeg.querySelectorAll('.tk-modal-seg-btn').forEach((b) => b.classList.toggle('active', b === btn));
        const isRange = next === 'range';
        datesRow?.classList.toggle('is-range', isRange);
        endWrap?.classList.toggle('hidden', !isRange);
        if (startLbl) startLbl.textContent = isRange ? 'Từ ngày' : 'Ngày thực hiện';
        if (isRange && endInp && startInp && (!endInp.value || endInp.value < startInp.value)) {
          endInp.value = startInp.value;
          if (endTxt) endTxt.textContent = formatDateDisplay(endInp.value);
        }
      });
    });

    priSeg?.querySelectorAll('.tk-pri-seg-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        priSeg.dataset.pri = btn.dataset.val || 'normal';
        priSeg.querySelectorAll('.tk-pri-seg-btn').forEach((b) => b.classList.toggle('active', b === btn));
      });
    });

    startInp?.addEventListener('change', () => {
      if (startTxt && startInp.value) startTxt.textContent = formatDateDisplay(startInp.value);
      if (endInp && startInp.value) {
        endInp.min = startInp.value;
        if (!endInp.value || endInp.value < startInp.value) {
          endInp.value = startInp.value;
          if (endTxt) endTxt.textContent = formatDateDisplay(endInp.value);
        }
      }
    });

    endInp?.addEventListener('change', () => {
      if (endTxt && endInp.value) endTxt.textContent = formatDateDisplay(endInp.value);
    });

    el('tk-ed-body')?.querySelectorAll('.tk-staff-pick-item input[type="checkbox"]').forEach((chk) => {
      chk.addEventListener('change', () => {
        chk.closest('.tk-staff-pick-item')?.classList.toggle('is-checked', chk.checked);
      });
    });

    modal.classList.remove('hidden');
  }

  async function submitTaskEditor() {
    const title = String(el('tk-f-title')?.value || '').trim();
    const note = String(el('tk-f-note')?.value || '').trim();
    const scope = el('tk-f-scope-seg')?.dataset.scope === 'range' ? 'range' : 'day';
    const start_date = String(el('tk-f-start')?.value || todayIsoVn()).trim();
    const end_date = scope === 'range' ? String(el('tk-f-end')?.value || start_date).trim() : start_date;
    const priority = el('tk-f-pri-seg')?.dataset.pri || 'normal';
    const assignees = Array.from(document.querySelectorAll('.tk-asg-chk:checked')).map((c) => c.value);

    if (!title) {
      if (typeof window.showToast === 'function') window.showToast('Vui lòng nhập nội dung công việc.');
      return;
    }
    if (scope === 'range' && end_date < start_date) {
      if (typeof window.showToast === 'function') window.showToast('Ngày kết thúc phải lớn hơn hoặc bằng ngày bắt đầu.');
      return;
    }
    if (!assignees.length) {
      if (typeof window.showToast === 'function') window.showToast('Vui lòng chọn ít nhất 1 nhân viên.');
      return;
    }

    const btn = el('tk-ed-save');
    if (btn) btn.disabled = true;
    try {
      const payload = { title, note, scope, start_date, end_date, period_key: start_date, priority, assignees };
      if (tkState.editingTaskId) {
        await window.apiFetch(`/api/tasks/${encodeURIComponent(tkState.editingTaskId)}`, {
          method: 'PATCH',
          body: JSON.stringify(payload),
        });
      } else {
        await window.apiFetch('/api/tasks', {
          method: 'POST',
          body: JSON.stringify(payload),
        });
      }
      el('tk-edit-modal')?.classList.add('hidden');
      if (typeof window.showToast === 'function') {
        window.showToast(tkState.editingTaskId ? 'Đã cập nhật công việc.' : 'Đã giao việc thành công.');
      }
      await loadTasks();
    } catch (err) {
      if (typeof window.showToast === 'function') window.showToast(err?.message || 'Không lưu được công việc.');
    } finally {
      if (btn) btn.disabled = false;
    }
  }

  /* ==================== MODAL PHÂN QUYỀN GIAO VIỆC ==================== */
  function ensureTasksPermsModal() {
    let modal = el('tk-perms-modal');
    if (modal) return modal;
    modal = document.createElement('div');
    modal.id = 'tk-perms-modal';
    modal.className = 'modal hidden';
    modal.setAttribute('role', 'dialog');
    modal.setAttribute('aria-modal', 'true');
    modal.innerHTML = `
      <div class="modal-backdrop" id="tk-pm-backdrop"></div>
      <div class="modal-dialog modal-sm tk-modal-dialog">
        <div class="modal-head tk-modal-head">
          <h3>Phân quyền mục Giao việc</h3>
          <button type="button" class="icon-btn tk-modal-close" id="tk-pm-close" aria-label="Đóng">&times;</button>
        </div>
        <div class="modal-body tk-modal-body" id="tk-pm-body"></div>
        <div class="modal-foot tk-modal-foot">
          <button type="button" class="tk-act-btn" id="tk-pm-cancel">Đóng</button>
          <button type="button" class="tk-btn-primary" id="tk-pm-save">Lưu phân quyền</button>
        </div>
      </div>
    `;
    document.body.appendChild(modal);
    const close = () => modal.classList.add('hidden');
    el('tk-pm-backdrop')?.addEventListener('click', close);
    el('tk-pm-close')?.addEventListener('click', close);
    el('tk-pm-cancel')?.addEventListener('click', close);
    el('tk-pm-save')?.addEventListener('click', saveTasksPerms);
    return modal;
  }

  async function openTasksPermsModal() {
    const modal = ensureTasksPermsModal();
    modal.classList.remove('hidden');
    const body = el('tk-pm-body');
    if (!body) return;
    body.innerHTML = '<div class="empty-state">⏳ Đang tải danh sách phân quyền...</div>';
    try {
      const data = await window.apiFetch('/api/tasks/permissions');
      const staff = Array.isArray(data.staff) ? data.staff : [];
      const tenants = Array.isArray(data.tenants) ? data.tenants : [];

      const tenantsHtml = data.can_toggle_tenant
        ? `
          <div class="tk-perm-sec">
            <div class="tk-perm-sec-head">
              <strong>1. Cấp quyền Cụm / Siêu thị (${tenants.filter((t) => t.enabled).length}/${tenants.length})</strong>
            </div>
            <div class="tk-staff-pick-list tk-perm-list">
              ${tenants
                .map(
                  (t) => `
                  <label class="tk-staff-pick-item${t.enabled ? ' is-checked' : ''}">
                    <input type="checkbox" class="tk-perm-tenant-chk" value="${esc(t.tenant_id)}" ${t.enabled ? 'checked' : ''} />
                    <span class="tk-asg-avatar is-tenant">${esc(avatarInitial(t.tenant_id))}</span>
                    <span class="tk-staff-pick-info">
                      <strong>Cụm: ${esc(t.tenant_id)}${t.tenant_id === data.tenant_id ? ' (đang xem)' : ''}</strong>
                      <span>Admin: ${esc(t.admin_name)} · ${t.user_count} TK</span>
                    </span>
                    <span class="tk-staff-pick-chk">${TK_ICO.check}</span>
                  </label>
                `
                )
                .join('')}
            </div>
          </div>
        `
        : '';

      const staffHtml = `
        <div class="tk-perm-sec">
          <div class="tk-perm-sec-head">
            <strong>${data.can_toggle_tenant ? '2. ' : ''}Nhân viên được dùng (${staff.filter((s) => s.allowed).length}/${staff.length})</strong>
            ${
              staff.length
                ? '<div class="tk-perm-head-acts"><button type="button" class="tk-perm-mini-btn" id="tk-pm-all">Chọn hết</button><button type="button" class="tk-perm-mini-btn" id="tk-pm-none">Bỏ hết</button></div>'
                : ''
            }
          </div>
          ${
            staff.length
              ? `<div class="tk-staff-pick-list tk-perm-list">
                  ${staff
                    .map(
                      (s) => `
                      <label class="tk-staff-pick-item${s.allowed ? ' is-checked' : ''}">
                        <input type="checkbox" class="tk-perm-staff-chk" value="${esc(s.username)}" ${s.allowed ? 'checked' : ''} />
                        <span class="tk-asg-avatar">${esc(avatarInitial(s.display_name))}</span>
                        <span class="tk-staff-pick-info">
                          <strong>${esc(s.display_name)}</strong>
                          <span>@${esc(s.username)} · ${esc(s.role)}</span>
                        </span>
                        <span class="tk-staff-pick-chk">${TK_ICO.check}</span>
                      </label>
                    `
                    )
                    .join('')}
                </div>`
              : '<div class="empty-state" style="padding:12px">Chưa có tài khoản nhân viên thường nào trong cụm này.</div>'
          }
        </div>
      `;

      body.innerHTML = `${tenantsHtml}${staffHtml}`;

      body.querySelectorAll('.tk-staff-pick-item input[type="checkbox"]').forEach((chk) => {
        chk.addEventListener('change', () => {
          chk.closest('.tk-staff-pick-item')?.classList.toggle('is-checked', chk.checked);
        });
      });

      el('tk-pm-all')?.addEventListener('click', () => {
        body.querySelectorAll('.tk-perm-staff-chk').forEach((c) => {
          c.checked = true;
          c.closest('.tk-staff-pick-item')?.classList.add('is-checked');
        });
      });
      el('tk-pm-none')?.addEventListener('click', () => {
        body.querySelectorAll('.tk-perm-staff-chk').forEach((c) => {
          c.checked = false;
          c.closest('.tk-staff-pick-item')?.classList.remove('is-checked');
        });
      });
    } catch (err) {
      body.innerHTML = `<div class="alert alert-error">${esc(err?.message || 'Không tải được phân quyền.')}</div>`;
    }
  }

  async function saveTasksPerms() {
    const btn = el('tk-pm-save');
    if (btn) btn.disabled = true;
    try {
      const payload = {};
      const tChks = Array.from(document.querySelectorAll('.tk-perm-tenant-chk'));
      if (tChks.length) {
        const flags = {};
        tChks.forEach((c) => { flags[c.value] = Boolean(c.checked); });
        payload.tenant_flags = flags;
      }
      payload.allowed_users = Array.from(document.querySelectorAll('.tk-perm-staff-chk:checked')).map((c) => c.value);

      await window.apiFetch('/api/tasks/permissions', {
        method: 'PUT',
        body: JSON.stringify(payload),
      });
      el('tk-perms-modal')?.classList.add('hidden');
      if (typeof window.showToast === 'function') {
        window.showToast(`Đã lưu phân quyền Giao việc (${payload.allowed_users.length} nhân viên).`);
      }
    } catch (err) {
      if (typeof window.showToast === 'function') window.showToast(err?.message || 'Không lưu được phân quyền.');
    } finally {
      if (btn) btn.disabled = false;
    }
  }

  window.initTasksView = function (targetRootId) {
    if (targetRootId) tkState.rootId = targetRootId;
    loadTasks();
  };

  window.openTasksPermissionsModal = openTasksPermsModal;
})();
