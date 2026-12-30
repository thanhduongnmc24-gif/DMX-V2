import { jsonResponse, requireAuth } from '../../_lib/auth.js';
import { decodeHtmlEntities, isValidDriveId, resolveTetMediaAccess } from '../../_lib/tet-media.js';

const IMAGE_EXT_RE = /\.(jpg|jpeg|png|webp|gif|bmp|heic|heif|avif)$/i;
const VIDEO_EXT_RE = /\.(mp4|mov|m4v|webm|avi|mkv)$/i;

function parseEmbeddedDriveFolder(html) {
  const folders = [];
  const files = [];
  const seen = new Set();

  // Trích xuất từng entry trong Google Drive embeddedfolderview
  const entryRe = /<div class="flip-entry"[^>]*>([\s\S]*?)<\/div>\s*<\/div>/gi;
  let m;
  const fallbackPairs = [];

  while ((m = entryRe.exec(html)) !== null) {
    fallbackPairs.push(m[1]);
  }

  const linkTitleRe = /href="(https:\/\/drive\.google\.com\/(drive\/folders|file\/d)\/([a-zA-Z0-9_-]{10,80})[^"]*)"[^>]*>[\s\S]*?class="flip-entry-title">([^<]+)</gi;
  let lm;
  while ((lm = linkTitleRe.exec(html)) !== null) {
    const rawUrl = decodeHtmlEntities(lm[1]);
    const kind = lm[2];
    const id = lm[3];
    const name = decodeHtmlEntities(lm[4]).trim();
    if (!id || seen.has(id)) continue;
    seen.add(id);

    if (kind === 'drive/folders') {
      folders.push({
        id,
        name: name || 'Thư mục con',
        url: `https://drive.google.com/drive/folders/${id}`,
      });
    } else {
      const isImage = IMAGE_EXT_RE.test(name);
      const isVideo = VIDEO_EXT_RE.test(name);
      files.push({
        id,
        name: name || 'Tệp đính kèm',
        url: rawUrl,
        is_image: isImage,
        is_video: isVideo,
        thumb_url: `/api/tet-media/drive-img?id=${encodeURIComponent(id)}&sz=w600`,
        full_url: `/api/tet-media/drive-img?id=${encodeURIComponent(id)}&sz=w1600`,
      });
    }
  }

  folders.sort((a, b) => a.name.localeCompare(b.name, 'vi', { numeric: true }));
  files.sort((a, b) => a.name.localeCompare(b.name, 'vi', { numeric: true }));
  return { folders, files };
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTetMediaAccess(env, auth.user);
  if (!access.canAccess) {
    return jsonResponse({ error: 'Bạn chưa được cấp quyền xem minh chứng Truyền thông Tết.' }, 403);
  }

  const url = new URL(request.url);
  const folderId = String(url.searchParams.get('folder_id') || '').trim();
  if (!isValidDriveId(folderId)) {
    return jsonResponse({ error: 'Mã thư mục Google Drive không hợp lệ.' }, 400);
  }

  const targetUrl = `https://drive.google.com/embeddedfolderview?id=${encodeURIComponent(folderId)}#list`;
  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 12000);
    const resp = await fetch(targetUrl, {
      redirect: 'manual',
      headers: {
        'User-Agent': 'Mozilla/5.0 (compatible; DMX275-Hub/1.0)',
        Accept: 'text/html',
      },
      signal: controller.signal,
    });
    clearTimeout(timer);

    if (resp.status >= 300 && resp.status < 400) {
      return jsonResponse({
        ok: true,
        folder_id: folderId,
        drive_url: `https://drive.google.com/drive/folders/${folderId}`,
        restricted: true,
        folders: [],
        files: [],
        message: 'Thư mục này yêu cầu quyền truy cập Google Drive — bấm "Mở Google Drive" để xem trực tiếp.',
      });
    }
    if (!resp.ok) {
      return jsonResponse({ error: `Không đọc được thư mục Google Drive (HTTP ${resp.status}).` }, 502);
    }

    const html = await resp.text();
    const { folders, files } = parseEmbeddedDriveFolder(html);

    // Đếm song song số ảnh & thư mục con bên trong từng thư mục con (tối đa 16 mục để nhanh & tránh quá tải)
    if (folders.length > 0 && folders.length <= 16) {
      await Promise.all(
        folders.map(async (sub) => {
          try {
            const c = new AbortController();
            const t = setTimeout(() => c.abort(), 6000);
            const r = await fetch(`https://drive.google.com/embeddedfolderview?id=${encodeURIComponent(sub.id)}#list`, {
              redirect: 'manual',
              headers: {
                'User-Agent': 'Mozilla/5.0 (compatible; DMX275-Hub/1.0)',
                Accept: 'text/html',
              },
              signal: c.signal,
            });
            clearTimeout(t);
            if (!r.ok) {
              sub.image_count = null;
              sub.subfolder_count = null;
              sub.file_count = null;
              return;
            }
            const subHtml = await r.text();
            const parsed = parseEmbeddedDriveFolder(subHtml);
            sub.image_count = parsed.files.filter((f) => f.is_image).length;
            sub.subfolder_count = parsed.folders.length;
            sub.file_count = parsed.files.length;
          } catch {
            sub.image_count = null;
            sub.subfolder_count = null;
            sub.file_count = null;
          }
        })
      );
    }

    return jsonResponse({
      ok: true,
      folder_id: folderId,
      drive_url: `https://drive.google.com/drive/folders/${folderId}`,
      restricted: false,
      folders,
      files,
    });
  } catch (err) {
    return jsonResponse(
      { error: `Lỗi tải thư mục Google Drive: ${err?.name === 'AbortError' ? 'Hết thời gian chờ' : err?.message || 'Không xác định'}` },
      502
    );
  }
}
