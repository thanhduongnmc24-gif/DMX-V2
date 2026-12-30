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

function parseHtmlSheetRows(html) {
  const rows = [];
  const tbodyMatch = html.match(/<tbody[^>]*>([\s\S]*?)<\/tbody>/i);
  const body = tbodyMatch ? tbodyMatch[1] : html;
  const trRegex = /<tr[^>]*>([\s\S]*?)<\/tr>/gi;
  let trMatch;

  while ((trMatch = trRegex.exec(body)) !== null) {
    const trHtml = trMatch[1];
    const cells = [];
    const tdRegex = /<td[^>]*>([\s\S]*?)<\/td>/gi;
    let tdMatch;
    while ((tdMatch = tdRegex.exec(trHtml)) !== null) {
      cells.push(tdMatch[1]);
    }
    if (cells.length < 16) continue;

    // Cột A=0, B=1(Ngày), C=2(Kênh), D=3(Mã ST), E=4(Tên ST), F=5(Standee), G=6(Phướn),
    // H=7(Roadshow), I=8(MXH), J=9(Livestream), K=10(Folder minh chứng), L=11(Ghi chú),
    // N=13(Chỉ tiêu Roadshow), O=14(Chỉ tiêu MXH), P=15(Chỉ tiêu Live), V=21(MXH có phí), W=22(Folder có phí)
    const ngay = stripHtmlTags(cells[1]);
    if (!/^\d{1,2}\/\d{1,2}\/\d{4}$/.test(ngay)) continue;

    const kenh = stripHtmlTags(cells[2]);
    const maSt = stripHtmlTags(cells[3]);
    const tenSt = stripHtmlTags(cells[4]);
    if (!tenSt && !maSt) continue;

    const standee = stripHtmlTags(cells[5]);
    const phuon = stripHtmlTags(cells[6]);

    const roadshow = parseNumericCell(stripHtmlTags(cells[7]));
    const mxh = parseNumericCell(stripHtmlTags(cells[8]));
    const livestream = parseNumericCell(stripHtmlTags(cells[9]));

    const folderInfo = extractDriveFolderFromCell(cells[10]);
    const folderLabel = stripHtmlTags(cells[10]) || 'Folder siêu thị';
    const ghiChu = stripHtmlTags(cells[11]);

    const targetRoadshow = parseNumericCell(stripHtmlTags(cells[13]));
    const targetMxh = parseNumericCell(stripHtmlTags(cells[14]));
    const targetLivestream = parseNumericCell(stripHtmlTags(cells[15]));

    const roadshowStatus = evalMetric(roadshow, targetRoadshow);
    const mxhStatus = evalMetric(mxh, targetMxh);
    const livestreamStatus = evalMetric(livestream, targetLivestream);

    let overall = 'empty';
    if (roadshowStatus === 'pass' && mxhStatus === 'pass' && livestreamStatus === 'pass') {
      overall = 'pass';
    } else if (roadshowStatus !== 'empty' || mxhStatus !== 'empty' || livestreamStatus !== 'empty') {
      overall = 'fail';
    }

    const mxhCoPhi = cells[21] ? stripHtmlTags(cells[21]) : '';
    const folderPaid = cells[22] ? extractDriveFolderFromCell(cells[22]) : { url: '', id: '' };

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
