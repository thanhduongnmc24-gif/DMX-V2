import { isSuperAdminUser, jsonResponse, requireAdmin, requireStaff } from '../../_lib/auth.js';
import {
  DMX_CATALOG_CATEGORIES,
  getCatalogSummary,
  getCatalogSyncState,
  setCatalogSyncState,
  syncCategoryLiveFromDmx,
  upsertCatalogProducts,
} from '../../_lib/dmx-catalog.js';
import { parseDmxSearchHtml } from './search.js';

function timingSafeEqualStr(a, b) {
  const sa = String(a || '');
  const sb = String(b || '');
  const maxLen = Math.max(sa.length, sb.length);
  let diff = sa.length ^ sb.length;
  for (let i = 0; i < maxLen; i++) {
    diff |= (sa.charCodeAt(i) || 0) ^ (sb.charCodeAt(i) || 0);
  }
  return diff === 0;
}

function hasValidSyncSecret(request, env) {
  const expected = String(env?.SYNC_SECRET || '').trim();
  if (!expected || expected.length < 16) return false;
  const provided = String(request.headers.get('X-Sync-Secret') || '').trim();
  return provided.length > 0 && timingSafeEqualStr(provided, expected);
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireStaff(request, env);
  if (auth.error) return auth.error;

  if (!env?.DB) {
    return jsonResponse({ error: 'Chưa cấu hình Cloudflare D1.' }, 500);
  }

  const [syncState, summary] = await Promise.all([
    getCatalogSyncState(env.DB),
    getCatalogSummary(env.DB),
  ]);

  const categories = DMX_CATALOG_CATEGORIES.map((c) => ({
    id: c.id,
    label: c.label,
    count: summary.by_category[c.id]?.count || 0,
    updated_at: summary.by_category[c.id]?.updated_at || 0,
  }));

  return jsonResponse({
    status: syncState.status,
    message: syncState.message,
    updated_at: syncState.updated_at,
    total_products: summary.total_products,
    categories,
  });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  if (!env?.DB) {
    return jsonResponse({ error: 'Chưa cấu hình Cloudflare D1.' }, 500);
  }

  const isSecretOk = hasValidSyncSecret(request, env);
  let authUser = null;
  if (!isSecretOk) {
    const auth = await requireAdmin(request, env);
    if (auth.error) return auth.error;
    authUser = auth.user;
  }

  let body = {};
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: 'Dữ liệu JSON không hợp lệ.' }, 400);
  }

  const action = String(body?.action || '').trim();

  if (action === 'set_status') {
    if (!isSecretOk && !isSuperAdminUser(authUser)) {
      return jsonResponse({ error: 'Chỉ Quản trị tối cao mới có quyền đổi trạng thái đồng bộ danh mục dùng chung.' }, 403);
    }
    const status = body?.status === 'running' ? 'running' : 'idle';
    const message = String(body?.message || '').trim();
    await setCatalogSyncState(env.DB, { status, message });
    return jsonResponse({ ok: true, status, message });
  }

  if (action === 'upsert_batch') {
    if (!isSecretOk && !isSuperAdminUser(authUser)) {
      return jsonResponse({ error: 'Chỉ Quản trị tối cao mới có quyền ghi trực tiếp danh mục sản phẩm dùng chung.' }, 403);
    }
    const categoryId = String(body?.categoryId || '').trim();
    const products = Array.isArray(body?.products) ? body.products : [];
    const saved = await upsertCatalogProducts(env.DB, products, categoryId);
    return jsonResponse({ ok: true, categoryId, saved });
  }

  if (action === 'sync_category') {
    const categoryId = String(body?.categoryId || '').trim();
    const offset = Math.max(0, Math.floor(Number(body?.offset || 0) || 0));
    const batchSize = Math.max(1, Math.min(6, Math.floor(Number(body?.batchSize || 4) || 4)));
    const cat = DMX_CATALOG_CATEGORIES.find((c) => c.id === categoryId);
    if (!cat) {
      return jsonResponse({ error: 'Ngành hàng không hợp lệ.' }, 400);
    }

    await setCatalogSyncState(env.DB, {
      status: 'running',
      message: `Đang cập nhật ${cat.label} (${Math.min(offset + batchSize, cat.paths.length)}/${cat.paths.length} nhóm)...`,
    });

    try {
      const result = await syncCategoryLiveFromDmx(env.DB, categoryId, parseDmxSearchHtml, { offset, batchSize });
      if (result.done) {
        await setCatalogSyncState(env.DB, {
          status: 'idle',
          message: `Đã cập nhật ${cat.label}`,
        });
      }
      const summary = await getCatalogSummary(env.DB);
      return jsonResponse({
        ok: true,
        categoryId: cat.id,
        label: cat.label,
        fetched: result.fetched,
        saved: result.saved,
        offset: result.offset,
        nextOffset: result.nextOffset,
        totalPaths: result.totalPaths,
        done: result.done,
        total_products: summary.total_products,
      });
    } catch (err) {
      await setCatalogSyncState(env.DB, {
        status: 'idle',
        message: `Lỗi cập nhật ${cat.label}: ${err?.message || 'không xác định'}`,
      }).catch(() => {});
      return jsonResponse({ error: err?.message || 'Cập nhật thất bại.' }, 500);
    }
  }

  return jsonResponse({ error: 'Hành động không được hỗ trợ.' }, 400);
}
