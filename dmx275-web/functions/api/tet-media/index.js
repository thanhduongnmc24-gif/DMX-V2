import { jsonResponse, requireAuth } from '../../_lib/auth.js';
import {
  DEFAULT_TET_MEDIA_SHEET_ID,
  evalMetric,
  extractDriveFolderFromCell,
  parseNumericCell,
  resolveTetMediaAccess,
  resolveTetMediaProvince,
  stripHtmlTags,
  TET_MEDIA_PROVINCES,
} from '../../_lib/tet-media.js';

function detectHeaderColumns(cells) {
  const norm = (s) =>
    stripHtmlTags(s)
      .toLowerCase()
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/đ/g, 'd')
      .replace(/\s+/g, ' ')
      .trim();

  const texts = cells.map(norm);
  const ngayIdx = texts.findIndex((t) => t === 'ngay');
  const tenIdx = texts.findIndex((t) => t.includes('ten sieu thi'));
  if (ngayIdx < 0 || tenIdx < 0) return null;

  const findCol = (pred, fallback) => {
    const idx = texts.findIndex(pred);
    return idx >= 0 ? idx : fallback;
  };

  return {
    ngay: ngayIdx,
    kenh: findCol((t) => t === 'kenh', ngayIdx + 1),
    maSt: findCol((t) => t.includes('ma sieu thi') || t === 'ma st', ngayIdx + 2),
    tenSt: tenIdx,
    standee: findCol((t) => t.includes('standee'), -1),
    phuon: findCol((t) => t.includes('phuon'), -1),
    roadshow: findCol((t) => t.includes('roadshow') && !t.includes('chi tieu') && !t.includes('dat'), 7),
    mxh: findCol((t) => t.includes('mxh') && !t.includes('chi tieu') && !t.includes('dat') && !t.includes('co phi'), 8),
    livestream: findCol((t) => (t.includes('livestream') || t === 'live') && !t.includes('chi tieu') && !t.includes('dat'), 9),
    toRoi: findCol((t) => t.includes('to roi'), -1),
    folder: findCol((t) => (t.includes('folder') || t.includes('minh chung')) && !t.includes('co phi'), 11),
    ghiChu: findCol((t) => t.includes('ghi chu'), 12),
    targetRoadshow: findCol((t) => t.includes('chi tieu') && t.includes('roadshow'), 14),
    targetMxh: findCol((t) => t.includes('chi tieu') && t.includes('mxh'), 15),
    targetLivestream: findCol((t) => t.includes('chi tieu') && t.includes('live'), 16),
    mxhCoPhi: findCol((t) => t.includes('mxh co phi') && !t.includes('folder'), 21),
    folderPaid: findCol((t) => t.includes('folder') && t.includes('co phi'), 22),
  };
}

function parseHtmlSheetRows(html) {
  const rows = [];
  const tbodyMatch = html.match(/<tbody[^>]*>([\s\S]*?)<\/tbody>/i);
  const body = tbodyMatch ? tbodyMatch[1] : html;
  const trRegex = /<tr[^>]*>([\s\S]*?)<\/tr>/gi;
  let trMatch;

  // Mặc định theo cấu trúc mới nhất (có cột SL tờ rơi, Folder / Minh chứng, Ghi chú, Chỉ tiêu)
  let cols = {
    ngay: 1,
    kenh: 2,
    maSt: 3,
    tenSt: 4,
    standee: 5,
    phuon: 6,
    roadshow: 7,
    mxh: 8,
    livestream: 9,
    toRoi: 10,
    folder: 11,
    ghiChu: 12,
    targetRoadshow: 14,
    targetMxh: 15,
    targetLivestream: 16,
    mxhCoPhi: 21,
    folderPaid: 22,
  };

  while ((trMatch = trRegex.exec(body)) !== null) {
    const trHtml = trMatch[1];
    const cells = [];
    const tdRegex = /<td([^>]*)>([\s\S]*?)<\/td>/gi;
    let tdMatch;
    while ((tdMatch = tdRegex.exec(trHtml)) !== null) {
      const attrs = tdMatch[1] || '';
      const content = tdMatch[2] || '';
      cells.push(content);
      const cs = attrs.match(/colspan\s*=\s*["']?(\d+)/i);
      const span = cs ? Math.min(20, Math.max(1, Number(cs[1]) || 1)) : 1;
      for (let k = 1; k < span; k++) cells.push('');
    }
    if (cells.length < 14) continue;

    const detected = detectHeaderColumns(cells);
    if (detected) {
      cols = detected;
      continue;
    }

    const ngay = stripHtmlTags(cells[cols.ngay]);
    if (!/^\d{1,2}\/\d{1,2}\/\d{4}$/.test(ngay)) continue;

    const kenh = stripHtmlTags(cells[cols.kenh]);
    const maSt = stripHtmlTags(cells[cols.maSt]);
    const tenSt = stripHtmlTags(cells[cols.tenSt]);
    if (!tenSt && !maSt) continue;

    const standee = cols.standee >= 0 ? stripHtmlTags(cells[cols.standee]) : '';
    const phuon = cols.phuon >= 0 ? stripHtmlTags(cells[cols.phuon]) : '';

    const roadshow = parseNumericCell(stripHtmlTags(cells[cols.roadshow]));
    const mxh = parseNumericCell(stripHtmlTags(cells[cols.mxh]));
    const livestream = parseNumericCell(stripHtmlTags(cells[cols.livestream]));
    const toRoi = cols.toRoi >= 0 ? parseNumericCell(stripHtmlTags(cells[cols.toRoi])) : null;

    const folderCell = cells[cols.folder] || '';
    const folderInfo = extractDriveFolderFromCell(folderCell);
    const folderLabel = stripHtmlTags(folderCell) || 'Folder siêu thị';
    const ghiChu = cols.ghiChu >= 0 ? stripHtmlTags(cells[cols.ghiChu]) : '';

    const targetRoadshow = parseNumericCell(stripHtmlTags(cells[cols.targetRoadshow]));
    const targetMxh = parseNumericCell(stripHtmlTags(cells[cols.targetMxh]));
    const targetLivestream = parseNumericCell(stripHtmlTags(cells[cols.targetLivestream]));

    const roadshowStatus = evalMetric(roadshow, targetRoadshow);
    const mxhStatus = evalMetric(mxh, targetMxh);
    const livestreamStatus = evalMetric(livestream, targetLivestream);

    let overall = 'empty';
    if (roadshowStatus === 'pass' && mxhStatus === 'pass' && livestreamStatus === 'pass') {
      overall = 'pass';
    } else if (roadshowStatus !== 'empty' || mxhStatus !== 'empty' || livestreamStatus !== 'empty' || toRoi !== null) {
      overall = 'fail';
    }

    const mxhCoPhi = cols.mxhCoPhi >= 0 && cells[cols.mxhCoPhi] ? stripHtmlTags(cells[cols.mxhCoPhi]) : '';
    const folderPaid = cols.folderPaid >= 0 && cells[cols.folderPaid] ? extractDriveFolderFromCell(cells[cols.folderPaid]) : { url: '', id: '' };

    rows.push({
      ngay,
      kenh,
      ma_st: maSt,
      ten_st: tenSt,
      standee,
      phuon,
      roadshow,
      mxh,
      livestream,
      to_roi: toRoi,
      target_roadshow: targetRoadshow,
      target_mxh: targetMxh,
      target_livestream: targetLivestream,
      roadshow_status: roadshowStatus,
      mxh_status: mxhStatus,
      livestream_status: livestreamStatus,
      overall,
      folder_label: folderLabel,
      folder_url: folderInfo.url,
      folder_id: folderInfo.id,
      ghi_chu: ghiChu,
      mxh_co_phi: mxhCoPhi,
      folder_paid_url: folderPaid.url,
      folder_paid_id: folderPaid.id,
    });
  }
  return rows;
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTetMediaAccess(env, auth.user);
  if (!access.canAccess) {
    return jsonResponse({ error: 'Bạn chưa được cấp quyền xem tab Truyền thông Tết.' }, 403);
  }

  const reqUrl = new URL(request.url);
  const reqGid = reqUrl.searchParams.get('gid');
  const province = resolveTetMediaProvince(reqGid || access.config?.gid);
  const sheetId = access.config?.sheetId || DEFAULT_TET_MEDIA_SHEET_ID;
  const gid = province.gid;
  const htmlUrl = `https://docs.google.com/spreadsheets/d/${encodeURIComponent(sheetId)}/htmlview/sheet?headers=true&gid=${encodeURIComponent(gid)}`;

  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 14000);
    const resp = await fetch(htmlUrl, {
      headers: {
        'User-Agent': 'Mozilla/5.0 (compatible; DMX275-Hub/1.0)',
        Accept: 'text/html',
      },
      signal: controller.signal,
    });
    clearTimeout(timer);

    if (!resp.ok) {
      return jsonResponse({ error: `Không tải được Google Sheet (HTTP ${resp.status}).` }, 502);
    }

    const html = await resp.text();
    const rows = parseHtmlSheetRows(html);

    const dateSet = [];
    const kenhSet = new Set();
    for (const r of rows) {
      if (!dateSet.includes(r.ngay)) dateSet.push(r.ngay);
      if (r.kenh) kenhSet.add(r.kenh);
    }

    return jsonResponse({
      ok: true,
      sheet_name: province.name,
      selected_gid: province.gid,
      provinces: TET_MEDIA_PROVINCES,
      sheet_url: `https://docs.google.com/spreadsheets/d/${sheetId}/edit?gid=${gid}#gid=${gid}`,
      dates: dateSet,
      channels: Array.from(kenhSet),
      total_rows: rows.length,
      rows,
      access: {
        can_manage_staff: access.canManageStaff,
        can_toggle_tenant: access.canToggleTenant,
        tenant_enabled: access.tenantEnabled,
      },
      fetched_at: Date.now(),
    });
  } catch (err) {
    return jsonResponse(
      { error: `Lỗi kết nối Google Sheet: ${err?.name === 'AbortError' ? 'Hết thời gian chờ' : err?.message || 'Không xác định'}` },
      502
    );
  }
}
