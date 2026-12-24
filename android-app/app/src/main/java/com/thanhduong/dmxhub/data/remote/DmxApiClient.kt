package com.thanhduong.dmxhub.data.remote

import com.thanhduong.dmxhub.data.local.DmxLocalStore
import com.thanhduong.dmxhub.data.model.CaiDatDMX
import com.thanhduong.dmxhub.data.model.DuLieuDamMay
import com.thanhduong.dmxhub.data.model.DuLieuNgayDMX
import com.thanhduong.dmxhub.data.model.GoiDayDuLieuDMX
import com.thanhduong.dmxhub.data.model.LichGuiBaoCaoDMX
import com.thanhduong.dmxhub.data.model.LoiMayChu
import com.thanhduong.dmxhub.data.model.MarketingPostResult
import com.thanhduong.dmxhub.data.model.PhanHoiBanTinSang
import com.thanhduong.dmxhub.data.model.PhanHoiBaoCaoAIMoiNhat
import com.thanhduong.dmxhub.data.model.PhanHoiDangBaiMessengerFB
import com.thanhduong.dmxhub.data.model.PhanHoiDanhSachAIMessenger
import com.thanhduong.dmxhub.data.model.PhanHoiDanhSachBanNhapToRoi
import com.thanhduong.dmxhub.data.model.PhanHoiDanhSachNhom
import com.thanhduong.dmxhub.data.model.PhanHoiDanhSachSieuThi
import com.thanhduong.dmxhub.data.model.PhanHoiDanhSachTaiKhoan
import com.thanhduong.dmxhub.data.model.PhanHoiDoiMatKhauDMX
import com.thanhduong.dmxhub.data.model.PhanHoiDongBoVanHanhDMX275
import com.thanhduong.dmxhub.data.model.PhanHoiGuiBaoCaoAI
import com.thanhduong.dmxhub.data.model.PhanHoiGuiPushBroadcast
import com.thanhduong.dmxhub.data.model.PhanHoiLienKetLine
import com.thanhduong.dmxhub.data.model.PhanHoiLuuLich
import com.thanhduong.dmxhub.data.model.PhanHoiMaGanNhom
import com.thanhduong.dmxhub.data.model.PhanHoiScanJobChuaXem
import com.thanhduong.dmxhub.data.model.PhanHoiTaoScanJob
import com.thanhduong.dmxhub.data.model.PhanHoiTaoTaiKhoan
import com.thanhduong.dmxhub.data.model.PhanHoiThuAIMessenger
import com.thanhduong.dmxhub.data.model.PhienDangNhapDMX
import com.thanhduong.dmxhub.data.model.ThongTinMeDMX
import com.thanhduong.dmxhub.data.model.ThongTinTaiKhoanDMX
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException
import java.text.Normalizer
import java.util.concurrent.TimeUnit

class DmxApiException(message: String, val httpStatus: Int = 0) : IOException(message)

/**
 * Direct Cloudflare Worker API client matching iOS DichVuDongBo.swift 100%.
 * Includes Auth + Auto JWT Refresh + Store Data 2-Way Sync + VPS Original Image Scan + LINE Bot + AI Reports.
 */
class DmxApiClient(private val localStore: DmxLocalStore) {

    private val baseUrl = "https://dmx-line-bot.thanhduongnmc24.workers.dev"
    private val jsonMediaType = "application/json; charset=utf-8".toMediaType()
    private val refreshMutex = Mutex()

    val json = Json {
        ignoreUnknownKeys = true
        coerceInputValues = true
        isLenient = true
        explicitNulls = false
    }

    private val httpClient = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(45, TimeUnit.SECONDS)
        .writeTimeout(45, TimeUnit.SECONDS)
        .followRedirects(true)
        .build()

    fun normalizeUsername(raw: String): String {
        val decomposed = Normalizer.normalize(raw, Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
            .replace("đ", "d")
            .replace("Đ", "D")
            .lowercase()
            .trim()
        return decomposed
            .replace(Regex("[^a-z0-9._-]+"), "-")
            .trim('-')
    }

    suspend fun login(username: String, password: String): PhienDangNhapDMX = withContext(Dispatchers.IO) {
        val cleanUser = normalizeUsername(username)
        val payload = buildJsonObject {
            put("ten_dang_nhap", cleanUser)
            put("mat_khau", password)
        }.toString()

        val req = Request.Builder()
            .url("$baseUrl/api/dmx/auth/login")
            .post(payload.toRequestBody(jsonMediaType))
            .header("Accept", "application/json")
            .build()

        httpClient.newCall(req).execute().use { resp ->
            val rawBody = resp.body?.string().orEmpty()
            if (!resp.isSuccessful) {
                throw DmxApiException(extractError(rawBody, "Tên đăng nhập hoặc mật khẩu chưa đúng."), resp.code)
            }
            val parsed = json.decodeFromString<PhienDangNhapDMX>(rawBody)
            val normalized = if (parsed.isSuperAdmin) {
                parsed.copy(
                    laAdmin = true,
                    choDungBot = true,
                    choXemThiDuaTinh = true,
                    choXemDonHangXa = true,
                    choDungWeb = true,
                )
            } else parsed
            localStore.saveSession(normalized)
            normalized
        }
    }

    suspend fun fetchCurrentSessionMe(): PhienDangNhapDMX? {
        val current = localStore.loadSession() ?: return null
        val me = authedRequest(path = "/api/dmx/auth/me", method = "GET") { body ->
            json.decodeFromString<ThongTinMeDMX>(body)
        }
        val merged = current.copy(
            userId = me.id.ifBlank { current.userId },
            tenDangNhap = me.tenDangNhap?.takeIf { it.isNotBlank() } ?: current.tenDangNhap,
            laAdmin = me.laAdmin ?: current.laAdmin,
            choDungBot = me.choDungBot ?: current.choDungBot,
            choXemThiDuaTinh = me.choXemThiDuaTinh ?: current.choXemThiDuaTinh,
            choXemDonHangXa = me.choXemDonHangXa ?: current.choXemDonHangXa,
            choChotTuyenToRoi = me.choChotTuyenToRoi ?: current.choChotTuyenToRoi,
            choDungWeb = me.choDungWeb ?: current.choDungWeb,
        )
        val normalized = if (merged.isSuperAdmin) {
            merged.copy(
                laAdmin = true,
                choDungBot = true,
                choXemThiDuaTinh = true,
                choXemDonHangXa = true,
                choChotTuyenToRoi = true,
                choDungWeb = true,
            )
        } else merged
        localStore.saveSession(normalized)
        return normalized
    }

    suspend fun fetchStores(): PhanHoiDanhSachSieuThi =
        authedRequest(path = "/api/dmx/stores", method = "GET") { body ->
            json.decodeFromString<PhanHoiDanhSachSieuThi>(body)
        }

    suspend fun selectStore(storeId: String): PhanHoiDanhSachSieuThi {
        val payload = buildJsonObject {
            put("hanhDong", "chon")
            put("sieuThiId", storeId)
        }.toString()
        return authedRequest(path = "/api/dmx/stores", method = "POST", bodyJson = payload) { body ->
            json.decodeFromString<PhanHoiDanhSachSieuThi>(body)
        }
    }

    suspend fun fetchStoreData(storeId: String): DuLieuDamMay =
        authedRequest(
            path = "/api/dmx/data",
            method = "GET",
            query = mapOf("sid" to storeId),
            storeIdHeader = storeId,
        ) { body ->
            json.decodeFromString<DuLieuDamMay>(body)
        }

    suspend fun pushStoreData(
        storeId: String,
        caiDat: CaiDatDMX? = null,
        cacNgay: Map<String, DuLieuNgayDMX>? = null,
    ) {
        val payload = json.encodeToString(GoiDayDuLieuDMX(storeId, caiDat, cacNgay))
        authedRequest(
            path = "/api/dmx/data",
            method = "POST",
            bodyJson = payload,
            storeIdHeader = storeId,
        ) { }
    }

    // ==================== VPS ORIGINAL IMAGE SCAN ====================

    suspend fun createVpsScanJob(
        storeId: String,
        dateYmd: String,
        realtime: Boolean,
        apiKeys: List<String>,
        preferredModel: String = "auto",
    ): String {
        val payload = buildJsonObject {
            put("sieu_thi_id", storeId)
            put("ngay", dateYmd)
            put("che_do", if (realtime) "realtime" else "luy_ke")
            put("api_keys", buildJsonArray { apiKeys.forEach { add(JsonPrimitive(it)) } })
            put("preferred_model", preferredModel.ifBlank { "auto" })
        }.toString()
        val res = authedRequest(
            path = "/api/dmx/scan-jobs",
            method = "POST",
            bodyJson = payload,
            storeIdHeader = storeId,
        ) { body ->
            json.decodeFromString<PhanHoiTaoScanJob>(body)
        }
        return res.id?.takeIf { it.isNotBlank() }
            ?: throw DmxApiException(res.loi ?: "Không tạo được phiên quét VPS.")
    }

    suspend fun uploadOriginalImageForScanJob(
        jobId: String,
        index: Int,
        imageBytes: ByteArray,
        mimeType: String,
    ) = withContext(Dispatchers.IO) {
        val session = localStore.loadSession()
            ?: throw DmxApiException("Chưa có phiên đăng nhập.", 401)
        val url = "$baseUrl/api/dmx/scan-jobs/upload-image".toHttpUrl().newBuilder()
            .addQueryParameter("job_id", jobId)
            .addQueryParameter("idx", index.toString())
            .build()
        val req = Request.Builder()
            .url(url)
            .post(imageBytes.toRequestBody(mimeType.toMediaType()))
            .header("Authorization", "Bearer ${session.accessToken}")
            .build()
        httpClient.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) {
                val raw = resp.body?.string().orEmpty()
                throw DmxApiException(extractError(raw, "Tải ảnh ${index + 1} lên VPS thất bại (HTTP ${resp.code})."), resp.code)
            }
        }
    }

    suspend fun submitVpsScanJob(jobId: String) {
        val payload = buildJsonObject { put("job_id", jobId) }.toString()
        authedRequest(path = "/api/dmx/scan-jobs/submit", method = "POST", bodyJson = payload) { }
    }

    suspend fun fetchLatestUnreadScanJob(): PhanHoiScanJobChuaXem =
        authedRequest(path = "/api/dmx/scan-jobs/latest-unread", method = "GET") { body ->
            json.decodeFromString<PhanHoiScanJobChuaXem>(body)
        }

    suspend fun ackScanJob(jobId: String) {
        val payload = buildJsonObject { put("job_id", jobId) }.toString()
        authedRequest(path = "/api/dmx/scan-jobs/ack", method = "POST", bodyJson = payload) { }
    }

    // ==================== LINE BOT & AUTO SCHEDULE ====================

    suspend fun fetchLineConfig(storeId: String): PhanHoiDanhSachNhom =
        authedRequest(
            path = "/api/dmx/line/config",
            method = "GET",
            query = mapOf("sid" to storeId),
            storeIdHeader = storeId,
        ) { body ->
            json.decodeFromString<PhanHoiDanhSachNhom>(body)
        }

    suspend fun createLineGroupCode(): PhanHoiMaGanNhom =
        authedRequest(path = "/api/dmx/line/group-code", method = "POST", bodyJson = "{}") { body ->
            json.decodeFromString<PhanHoiMaGanNhom>(body)
        }

    suspend fun linkPersonalLine(code6: String): PhanHoiLienKetLine {
        val payload = buildJsonObject { put("ma", code6.filter { it.isDigit() }) }.toString()
        return authedRequest(path = "/api/dmx/line/link", method = "POST", bodyJson = payload) { body ->
            json.decodeFromString<PhanHoiLienKetLine>(body)
        }
    }

    suspend fun saveLineSchedule(
        storeId: String,
        id: String? = null,
        groupId: String,
        gio: String,
        cacThu: List<Int>,
        cacNoiDung: List<String>,
        kieuGui: String,
        dangHoatDong: Boolean = true,
    ): LichGuiBaoCaoDMX {
        val payload = buildJsonObject {
            if (!id.isNullOrBlank()) put("id", id)
            put("line_group_id", groupId)
            put("sieu_thi_id", storeId)
            put("gio", gio)
            put("cac_thu", JsonArray(cacThu.map { JsonPrimitive(it) }))
            put("cac_noi_dung", JsonArray(cacNoiDung.map { JsonPrimitive(it) }))
            put("kieu_gui", if (kieuGui == "text") "text" else "anh")
            put("dang_hoat_dong", dangHoatDong)
        }.toString()
        val res = authedRequest(
            path = "/api/dmx/line/schedule",
            method = "POST",
            bodyJson = payload,
            storeIdHeader = storeId,
        ) { body ->
            json.decodeFromString<PhanHoiLuuLich>(body)
        }
        return res.lich ?: throw DmxApiException("Máy chủ chưa trả lại lịch đã lưu.")
    }

    suspend fun deleteLineSchedule(scheduleId: String) {
        authedRequest(
            path = "/api/dmx/line/schedule",
            method = "DELETE",
            query = mapOf("id" to scheduleId),
        ) { }
    }

    // ==================== AI SECRETARY & MORNING BRIEFING ====================

    suspend fun fetchLatestAiReport(storeId: String, dateYmd: String): PhanHoiBaoCaoAIMoiNhat =
        authedRequest(
            path = "/api/dmx/ai-reports/latest",
            method = "GET",
            query = mapOf("loai" to "secretary", "ngay" to dateYmd, "sieu_thi_id" to storeId),
            storeIdHeader = storeId,
        ) { body ->
            json.decodeFromString<PhanHoiBaoCaoAIMoiNhat>(body)
        }

    suspend fun enqueueAiSecretaryReport(
        storeId: String,
        storeName: String,
        dateYmd: String,
        summary: JsonObject,
        force: Boolean = true,
    ): PhanHoiGuiBaoCaoAI {
        val payload = buildJsonObject {
            put("loai", "secretary")
            put("sieu_thi_id", storeId)
            put("ten_sieu_thi", storeName)
            put("ngay", dateYmd)
            put("force", force)
            put("summary", summary)
        }.toString()
        return authedRequest(
            path = "/api/dmx/ai-reports/enqueue",
            method = "POST",
            bodyJson = payload,
            storeIdHeader = storeId,
        ) { body ->
            json.decodeFromString<PhanHoiGuiBaoCaoAI>(body)
        }
    }

    suspend fun fetchMorningBriefing(dateYmd: String? = null): PhanHoiBanTinSang {
        val q = buildMap { if (!dateYmd.isNullOrBlank()) put("ngay", dateYmd) }
        return authedRequest(path = "/api/dmx/morning-briefing", method = "GET", query = q) { body ->
            json.decodeFromString<PhanHoiBanTinSang>(body)
        }
    }

    /** Downloads Google Sheet exported as XLSX directly (supports optional gid tab!) */
    suspend fun downloadGoogleSheetAsXlsx(rawUrl: String): ByteArray = withContext(Dispatchers.IO) {
        val trimmed = rawUrl.trim()
        val match = Regex("/spreadsheets/d/([a-zA-Z0-9-_]+)").find(trimmed)
        val gidMatch = Regex("[?&#]gid=(\\d+)").find(trimmed)
        val targetUrl = if (match != null) {
            val base = "https://docs.google.com/spreadsheets/d/${match.groupValues[1]}/export?format=xlsx"
            if (gidMatch != null) "$base&gid=${gidMatch.groupValues[1]}" else base
        } else {
            trimmed
        }
        val req = Request.Builder().url(targetUrl).get().build()
        httpClient.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw DmxApiException("Không tải được Google Sheet (HTTP ${resp.code}). Hãy mở quyền 'Ai có đường liên kết đều xem được'.")
            }
            resp.body?.bytes() ?: throw DmxApiException("File tải về bị rỗng.")
        }
    }

    /** Downloads Google Sheet single tab as CSV (fast for large inventory sheets with gid) */
    suspend fun downloadGoogleSheetAsCsv(rawUrl: String): ByteArray = withContext(Dispatchers.IO) {
        val trimmed = rawUrl.trim()
        val match = Regex("/spreadsheets/d/([a-zA-Z0-9-_]+)").find(trimmed)
            ?: throw DmxApiException("Link Google Sheet không hợp lệ.")
        val gid = Regex("[?&#]gid=(\\d+)").find(trimmed)?.groupValues?.get(1) ?: "0"
        val targetUrl = "https://docs.google.com/spreadsheets/d/${match.groupValues[1]}/export?format=csv&gid=$gid"
        val req = Request.Builder().url(targetUrl).get().build()
        httpClient.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) {
                throw DmxApiException("Không tải được Google Sheet CSV (HTTP ${resp.code}).")
            }
            resp.body?.bytes() ?: throw DmxApiException("Dữ liệu Google Sheet rỗng.")
        }
    }

    // ==================== PHASE 4: PASSWORD & ADMIN USERS ====================

    suspend fun changeMyPassword(newPassword: String): PhienDangNhapDMX {
        if (newPassword.length < 6) {
            throw DmxApiException("Mật khẩu mới cần có ít nhất 6 ký tự.")
        }
        val payload = buildJsonObject { put("mat_khau_moi", newPassword) }.toString()
        val res = authedRequest(
            path = "/api/dmx/auth/password",
            method = "POST",
            bodyJson = payload,
        ) { body ->
            json.decodeFromString<PhanHoiDoiMatKhauDMX>(body)
        }
        val cur = localStore.loadSession() ?: PhienDangNhapDMX()
        val updated = cur.copy(
            accessToken = res.accessToken?.takeIf { it.isNotBlank() } ?: cur.accessToken,
            refreshToken = res.refreshToken?.takeIf { it.isNotBlank() } ?: cur.refreshToken,
            expiresAt = res.expiresAt ?: cur.expiresAt,
            userId = res.userId ?: cur.userId,
            tenDangNhap = res.tenDangNhap ?: cur.tenDangNhap,
            laAdmin = res.laAdmin ?: cur.laAdmin,
            choDungBot = res.choDungBot ?: cur.choDungBot,
            choXemThiDuaTinh = res.choXemThiDuaTinh ?: cur.choXemThiDuaTinh,
            choXemDonHangXa = res.choXemDonHangXa ?: cur.choXemDonHangXa,
            choChotTuyenToRoi = res.choChotTuyenToRoi ?: cur.choChotTuyenToRoi,
            choDungWeb = res.choDungWeb ?: cur.choDungWeb,
        )
        localStore.saveSession(updated)
        return updated
    }

    suspend fun adminFetchUsers(): List<ThongTinTaiKhoanDMX> =
        authedRequest(path = "/api/dmx/admin/users", method = "GET") { body ->
            json.decodeFromString<PhanHoiDanhSachTaiKhoan>(body).users
                .filterNot { it.laAdminGoc }
        }

    suspend fun adminCreateUser(username: String, password: String, isAdmin: Boolean): ThongTinTaiKhoanDMX {
        val cleanUser = normalizeUsername(username)
        val payload = buildJsonObject {
            put("ten_dang_nhap", cleanUser)
            put("mat_khau", password)
            put("la_admin", isAdmin)
        }.toString()
        val res = authedRequest(
            path = "/api/dmx/admin/users",
            method = "POST",
            bodyJson = payload,
        ) { body ->
            json.decodeFromString<PhanHoiTaoTaiKhoan>(body)
        }
        return res.user ?: throw DmxApiException("Máy chủ chưa trả lại thông tin tài khoản mới.")
    }

    suspend fun adminUpdateUserField(userId: String, field: String, value: Boolean) {
        val payload = buildJsonObject {
            put("user_id", userId)
            put(field, value)
        }.toString()
        authedRequest(path = "/api/dmx/admin/users", method = "PATCH", bodyJson = payload) { }
    }

    suspend fun adminResetUserPassword(userId: String, username: String, newPassword: String) {
        val payload = buildJsonObject {
            put("user_id", userId)
            put("ten_dang_nhap", username)
            put("mat_khau_moi", newPassword)
        }.toString()
        authedRequest(path = "/api/dmx/admin/users", method = "PATCH", bodyJson = payload) { }
    }

    suspend fun adminDeleteUser(userId: String) {
        authedRequest(
            path = "/api/dmx/admin/users",
            method = "DELETE",
            query = mapOf("user_id" to userId),
        ) { }
    }

    suspend fun sendPushBroadcastDmx275(
        title: String,
        message: String,
        includeSelf: Boolean = true,
    ): PhanHoiGuiPushBroadcast {
        val payload = buildJsonObject {
            put("title", title)
            put("message", message)
            put("includeSelf", includeSelf)
        }.toString()
        return authedRequest(path = "/api/dmx/ops/push-broadcast", method = "POST", bodyJson = payload) { body ->
            json.decodeFromString<PhanHoiGuiPushBroadcast>(body)
        }
    }

    // ==================== PHASE 5: TRUYỀN THÔNG (FB POST, AI MESSENGER, GEMINI) ====================

    suspend fun fetchAiMessengerPages(): PhanHoiDanhSachAIMessenger =
        authedRequest(path = "/api/dmx/fb-messenger/pages", method = "GET") { body ->
            json.decodeFromString<PhanHoiDanhSachAIMessenger>(body)
        }

    suspend fun saveAiMessengerPage(payloadJson: String) {
        authedRequest(path = "/api/dmx/fb-messenger/pages", method = "POST", bodyJson = payloadJson) { }
    }

    suspend fun deleteAiMessengerPage(pageId: String) {
        authedRequest(
            path = "/api/dmx/fb-messenger/pages",
            method = "DELETE",
            query = mapOf("page_id" to pageId),
        ) { }
    }

    suspend fun testAiMessengerReply(pageId: String, question: String): PhanHoiThuAIMessenger {
        val payload = buildJsonObject {
            put("page_id", pageId)
            put("tin_nhan", question)
        }.toString()
        return authedRequest(path = "/api/dmx/fb-messenger/test", method = "POST", bodyJson = payload) { body ->
            json.decodeFromString<PhanHoiThuAIMessenger>(body)
        }
    }

    suspend fun controlMessengerThread(pageId: String, senderPsid: String, action: String, minutes: Int = 60) {
        val payload = buildJsonObject {
            put("page_id", pageId)
            put("sender_psid", senderPsid)
            put("hanh_dong", action)
            put("so_phut", minutes)
        }.toString()
        authedRequest(path = "/api/dmx/fb-messenger/thread-control", method = "POST", bodyJson = payload) { }
    }

    suspend fun publishFacebookPostViaCloud(
        pageId: String,
        message: String,
        mode: String, // "draft" | "public"
        imageBase64: String? = null,
    ): PhanHoiDangBaiMessengerFB {
        val payload = buildJsonObject {
            put("page_id", pageId)
            put("message", message)
            put("che_do", mode)
            if (!imageBase64.isNullOrBlank()) put("image_base64", imageBase64)
        }.toString()
        return authedRequest(path = "/api/dmx/fb-messenger/publish", method = "POST", bodyJson = payload) { body ->
            json.decodeFromString<PhanHoiDangBaiMessengerFB>(body)
        }
    }

    /** Calls Gemini directly with the user's synced API keys to write 3 FB styles + Flow prompt */
    suspend fun generateMarketingPostsWithGemini(
        apiKeys: List<String>,
        productName: String,
        listPrice: String,
        promoPrice: String,
        offers: String,
        highlights: String,
        contact: String,
        style: String,
        aspectRatio: String,
    ): MarketingPostResult = withContext(Dispatchers.IO) {
        val cleanKeys = apiKeys.map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        if (cleanKeys.isEmpty()) {
            throw DmxApiException("Chưa có Gemini API Key. Hãy thêm key trong Cài đặt trước khi tạo bài.")
        }

        val prompt = """
            Bạn là chuyên gia Marketing của siêu thị Điện Máy Xanh (Việt Nam).
            Dựa trên thông tin sản phẩm sau:
            - Sản phẩm: $productName
            - Giá niêm yết: $listPrice
            - Giá khuyến mãi: $promoPrice
            - Ưu đãi: $offers
            - Điểm nổi bật: $highlights
            - Liên hệ / địa chỉ: $contact
            - Phong cách thiết kế poster: $style (tỉ lệ ảnh $aspectRatio)

            Hãy trả về đúng định dạng JSON (không thêm markdown ```json):
            {
              "hai_huoc": "bài đăng Facebook giọng hài hước bắt trend, có emoji",
              "chuyen_nghiep": "bài đăng Facebook chuyên nghiệp, rõ ràng thông số & uy tín ĐMX",
              "chot_sale": "bài đăng Facebook thôi thúc chốt sale ngay, nhấn mạnh giá sốc & CTA",
              "prompt_flow": "detailed English prompt for Google Flow image generator (aspect ratio $aspectRatio, Vietnamese Điện Máy Xanh blue & yellow retail poster style, showcasing $productName, crisp studio lighting, bold promo text placement)"
            }
        """.trimIndent()

        val bodyJson = buildJsonObject {
            put("contents", buildJsonArray {
                add(buildJsonObject {
                    put("parts", buildJsonArray {
                        add(buildJsonObject { put("text", prompt) })
                    })
                })
            })
            put("generationConfig", buildJsonObject {
                put("responseMimeType", "application/json")
            })
        }.toString()

        var lastErr = "Không gọi được Gemini API."
        val models = listOf("gemini-2.5-flash", "gemini-2.0-flash")
        for (model in models) {
            for (key in cleanKeys) {
                val url = "https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$key"
                val req = Request.Builder().url(url).post(bodyJson.toRequestBody(jsonMediaType)).build()
                runCatching {
                    httpClient.newCall(req).execute().use { resp ->
                        val raw = resp.body?.string().orEmpty()
                        if (!resp.isSuccessful) {
                            lastErr = "Gemini HTTP ${resp.code}: ${raw.take(180)}"
                            return@use null
                        }
                        val root = json.parseToJsonElement(raw) as? JsonObject ?: return@use null
                        val candidates = root["candidates"] as? JsonArray ?: return@use null
                        val first = candidates.firstOrNull() as? JsonObject ?: return@use null
                        val content = first["content"] as? JsonObject ?: return@use null
                        val parts = content["parts"] as? JsonArray ?: return@use null
                        val text = ((parts.firstOrNull() as? JsonObject)?.get("text") as? JsonPrimitive)?.content.orEmpty()
                        val cleaned = text.trim().removePrefix("```json").removePrefix("```").removeSuffix("```").trim()
                        val parsed = json.parseToJsonElement(cleaned) as? JsonObject ?: return@use null
                        MarketingPostResult(
                            haiHuoc = (parsed["hai_huoc"] as? JsonPrimitive)?.content.orEmpty(),
                            chuyenNghiep = (parsed["chuyen_nghiep"] as? JsonPrimitive)?.content.orEmpty(),
                            chotSale = (parsed["chot_sale"] as? JsonPrimitive)?.content.orEmpty(),
                            promptFlow = (parsed["prompt_flow"] as? JsonPrimitive)?.content.orEmpty(),
                        )
                    }
                }.getOrNull()?.let { return@withContext it }
            }
        }
        throw DmxApiException(lastErr)
    }

    // ==================== PHASE 5: BẢN ĐỒ KHU VỰC (DMX275 OPS SYNC) ====================

    suspend fun fetchOpsSyncDmx275(): PhanHoiDongBoVanHanhDMX275 =
        authedRequest(path = "/api/dmx/ops/sync", method = "GET") { body ->
            json.decodeFromString<PhanHoiDongBoVanHanhDMX275>(body)
        }

    suspend fun fetchFlyerDrafts(): PhanHoiDanhSachBanNhapToRoi =
        authedRequest(path = "/api/dmx/ops/flyer-drafts", method = "GET") { body ->
            json.decodeFromString<PhanHoiDanhSachBanNhapToRoi>(body)
        }

    suspend fun approveFlyerDraft(draftId: String) {
        val payload = buildJsonObject { put("draft_id", draftId) }.toString()
        authedRequest(path = "/api/dmx/ops/flyer-drafts/approve", method = "POST", bodyJson = payload) { }
    }

    suspend fun deleteFlyerDraft(draftId: String) {
        authedRequest(
            path = "/api/dmx/ops/flyer-drafts",
            method = "DELETE",
            query = mapOf("id" to draftId),
        ) { }
    }

    // ==================== CORE AUTHED REQUEST & REFRESH ====================

    private suspend fun refreshSessionLocked(): Boolean = refreshMutex.withLock {
        val cur = localStore.loadSession() ?: return false
        if (cur.refreshToken.isBlank()) return false
        val payload = buildJsonObject { put("refresh_token", cur.refreshToken) }.toString()
        val req = Request.Builder()
            .url("$baseUrl/api/dmx/auth/refresh")
            .post(payload.toRequestBody(jsonMediaType))
            .header("Accept", "application/json")
            .build()
        return runCatching {
            httpClient.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return@use false
                val raw = resp.body?.string().orEmpty()
                val next = json.decodeFromString<PhienDangNhapDMX>(raw)
                if (next.accessToken.isBlank()) return@use false
                val normalized = if (next.isSuperAdmin) {
                    next.copy(
                        laAdmin = true,
                        choDungBot = true,
                        choXemThiDuaTinh = true,
                        choXemDonHangXa = true,
                        choDungWeb = true,
                    )
                } else next
                localStore.saveSession(normalized)
                true
            }
        }.getOrDefault(false)
    }

    private suspend fun <T> authedRequest(
        path: String,
        method: String,
        query: Map<String, String> = emptyMap(),
        bodyJson: String? = null,
        storeIdHeader: String? = null,
        allowRetry: Boolean = true,
        parser: (String) -> T,
    ): T = withContext(Dispatchers.IO) {
        val session = localStore.loadSession()
            ?: throw DmxApiException("Chưa có phiên đăng nhập. Vui lòng đăng nhập lại.", 401)
        val urlBuilder = "$baseUrl$path".toHttpUrl().newBuilder()
        query.forEach { (k, v) -> urlBuilder.addQueryParameter(k, v) }

        val reqBuilder = Request.Builder()
            .url(urlBuilder.build())
            .header("Accept", "application/json")
            .header("Authorization", "Bearer ${session.accessToken}")

        val sid = storeIdHeader ?: localStore.getSelectedStoreId()
        if (sid.isNotBlank()) reqBuilder.header("X-DMX-Store-ID", sid)

        when (method.uppercase()) {
            "POST" -> reqBuilder.post((bodyJson ?: "{}").toRequestBody(jsonMediaType))
            "PATCH" -> reqBuilder.patch((bodyJson ?: "{}").toRequestBody(jsonMediaType))
            "DELETE" -> if (bodyJson != null) {
                reqBuilder.delete(bodyJson.toRequestBody(jsonMediaType))
            } else reqBuilder.delete()
            else -> reqBuilder.get()
        }

        httpClient.newCall(reqBuilder.build()).execute().use { resp ->
            val rawBody = resp.body?.string().orEmpty()
            if (resp.code == 401 && allowRetry) {
                if (refreshSessionLocked()) {
                    return@withContext authedRequest(path, method, query, bodyJson, storeIdHeader, false, parser)
                }
                throw DmxApiException("Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.", 401)
            }
            if (!resp.isSuccessful) {
                throw DmxApiException(extractError(rawBody, "Máy chủ DMX từ chối yêu cầu (HTTP ${resp.code})."), resp.code)
            }
            parser(rawBody)
        }
    }

    private fun extractError(rawBody: String, fallback: String): String {
        val parsed = runCatching { json.decodeFromString<LoiMayChu>(rawBody) }.getOrNull()
        return parsed?.loi?.takeIf { it.isNotBlank() }
            ?: parsed?.error?.takeIf { it.isNotBlank() }
            ?: fallback
    }
}
