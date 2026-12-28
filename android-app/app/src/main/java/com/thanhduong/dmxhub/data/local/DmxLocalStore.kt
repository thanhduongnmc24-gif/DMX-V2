package com.thanhduong.dmxhub.data.local

import android.content.Context
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
import com.thanhduong.dmxhub.data.model.AreaMapCacheData
import com.thanhduong.dmxhub.data.model.DiaDiemSieuThiLuu
import com.thanhduong.dmxhub.data.model.DoiThuBiLoaiTru
import com.thanhduong.dmxhub.data.model.DuLieuDamMay
import com.thanhduong.dmxhub.data.model.DuLieuDonHangDiaChi
import com.thanhduong.dmxhub.data.model.DuLieuFileThiDuaTinh
import com.thanhduong.dmxhub.data.model.DuLieuTonKhoCache
import com.thanhduong.dmxhub.data.model.PhienDangNhapDMX
import com.thanhduong.dmxhub.data.model.SieuThiDMX
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

/**
 * Offline-first local persistence:
 * - Auth session, preferences & local Gemini keys in app-private SharedPreferences
 * - Per-store cloud snapshots in internal filesDir/dmx_cache/store_<id>.json
 * - Auto-saved Province VTB Excel parsed data in vtb_<mode>.json (persists across restarts!)
 */
class DmxLocalStore(private val context: Context) {
    private val prefs = context.getSharedPreferences("dmx_v2_prefs", Context.MODE_PRIVATE)
    private val securePrefs: SharedPreferences = createSecurePrefs(context)
    private val cacheDir = File(context.filesDir, "dmx_cache").apply { mkdirs() }

    init {
        migrateLegacySecrets()
    }

    private fun createSecurePrefs(ctx: Context): SharedPreferences {
        return runCatching {
            val masterKey = MasterKey.Builder(ctx)
                .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
                .build()
            EncryptedSharedPreferences.create(
                ctx,
                "dmx_v2_secure_prefs",
                masterKey,
                EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
                EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
            )
        }.getOrElse {
            prefs
        }
    }

    private fun migrateLegacySecrets() {
        if (securePrefs === prefs) return
        val keysToMigrate = listOf(KEY_SESSION, KEY_GEMINI_KEYS, KEY_AREA_GOOGLE_KEY)
        val secureEditor = securePrefs.edit()
        val legacyEditor = prefs.edit()
        var migrated = false
        for (k in keysToMigrate) {
            if (prefs.contains(k)) {
                val existing = prefs.getString(k, null)
                if (!existing.isNullOrEmpty() && !securePrefs.contains(k)) {
                    secureEditor.putString(k, existing)
                }
                legacyEditor.remove(k)
                migrated = true
            }
        }
        if (migrated) {
            secureEditor.apply()
            legacyEditor.apply()
        }
    }

    private val json = Json {
        ignoreUnknownKeys = true
        coerceInputValues = true
        isLenient = true
        encodeDefaults = true
    }

    fun loadSession(): PhienDangNhapDMX? {
        val raw = securePrefs.getString(KEY_SESSION, null) ?: return null
        return runCatching { json.decodeFromString<PhienDangNhapDMX>(raw) }.getOrNull()
    }

    fun saveSession(session: PhienDangNhapDMX) {
        securePrefs.edit().putString(KEY_SESSION, json.encodeToString(session)).apply()
    }

    fun clearSession() {
        securePrefs.edit().remove(KEY_SESSION).apply()
        prefs.edit()
            .remove(KEY_SESSION)
            .remove(KEY_STORES)
            .remove(KEY_SELECTED_STORE)
            .apply()
    }

    fun loadStores(): List<SieuThiDMX> {
        val raw = prefs.getString(KEY_STORES, null) ?: return emptyList()
        return runCatching { json.decodeFromString<List<SieuThiDMX>>(raw) }.getOrDefault(emptyList())
    }

    fun saveStores(stores: List<SieuThiDMX>) {
        prefs.edit().putString(KEY_STORES, json.encodeToString(stores)).apply()
    }

    fun getSelectedStoreId(): String = prefs.getString(KEY_SELECTED_STORE, "") ?: ""

    fun setSelectedStoreId(id: String) {
        prefs.edit().putString(KEY_SELECTED_STORE, id).apply()
    }

    fun isDarkNeon(): Boolean = prefs.getBoolean(KEY_DARK_NEON, false)

    fun setDarkNeon(enabled: Boolean) {
        prefs.edit().putBoolean(KEY_DARK_NEON, enabled).apply()
    }

    fun getLocalGeminiKeys(): List<String> {
        val raw = securePrefs.getString(KEY_GEMINI_KEYS, "") ?: ""
        return raw.split("\n", ",", ";").map { it.trim() }.filter { it.isNotEmpty() }.distinct()
    }

    fun saveLocalGeminiKeys(keys: List<String>) {
        val cleaned = keys.map { it.trim() }.filter { it.isNotEmpty() }.distinct().joinToString("\n")
        securePrefs.edit().putString(KEY_GEMINI_KEYS, cleaned).apply()
    }

    fun getVtbSheetUrl(mode: String): String =
        prefs.getString("${KEY_VTB_SHEET_PREFIX}$mode", "") ?: ""

    fun saveVtbSheetUrl(mode: String, url: String) {
        prefs.edit().putString("${KEY_VTB_SHEET_PREFIX}$mode", url.trim()).apply()
    }

    fun saveVtbData(mode: String, data: DuLieuFileThiDuaTinh) {
        val file = File(cacheDir, "vtb_${mode.replace(Regex("[^a-zA-Z0-9_-]"), "_")}.json")
        runCatching { file.writeText(json.encodeToString(data), Charsets.UTF_8) }
    }

    fun loadVtbData(mode: String): DuLieuFileThiDuaTinh? {
        val file = File(cacheDir, "vtb_${mode.replace(Regex("[^a-zA-Z0-9_-]"), "_")}.json")
        if (!file.exists()) return null
        return runCatching { json.decodeFromString<DuLieuFileThiDuaTinh>(file.readText(Charsets.UTF_8)) }.getOrNull()
    }

    // ==================== PHASE 3: INVENTORY & ORDERS CACHE ====================

    fun getInventorySheetUrl(): String = prefs.getString(KEY_INVENTORY_SHEET_URL, "") ?: ""
    fun saveInventorySheetUrl(url: String) = prefs.edit().putString(KEY_INVENTORY_SHEET_URL, url.trim()).apply()

    fun getInventoryStoreFilter(): String = prefs.getString(KEY_INVENTORY_STORE_FILTER, "") ?: ""
    fun saveInventoryStoreFilter(code: String) = prefs.edit().putString(KEY_INVENTORY_STORE_FILTER, code.trim()).apply()

    fun saveInventoryCache(data: DuLieuTonKhoCache) {
        val file = File(cacheDir, "inventory_${data.nguon}.json")
        runCatching { file.writeText(json.encodeToString(data), Charsets.UTF_8) }
    }

    fun loadInventoryCache(source: String): DuLieuTonKhoCache? {
        val file = File(cacheDir, "inventory_$source.json")
        if (!file.exists()) return null
        return runCatching { json.decodeFromString<DuLieuTonKhoCache>(file.readText(Charsets.UTF_8)) }.getOrNull()
    }

    fun getOrdersSheetUrl(): String = prefs.getString(KEY_ORDERS_SHEET_URL, "") ?: ""
    fun saveOrdersSheetUrl(url: String) = prefs.edit().putString(KEY_ORDERS_SHEET_URL, url.trim()).apply()

    fun saveOrdersCache(data: DuLieuDonHangDiaChi) {
        val file = File(cacheDir, "orders_by_area.json")
        runCatching { file.writeText(json.encodeToString(data), Charsets.UTF_8) }
    }

    fun loadOrdersCache(): DuLieuDonHangDiaChi? {
        val file = File(cacheDir, "orders_by_area.json")
        if (!file.exists()) return null
        return runCatching { json.decodeFromString<DuLieuDonHangDiaChi>(file.readText(Charsets.UTF_8)) }.getOrNull()
    }

    fun saveStoreSnapshot(storeId: String, snapshot: DuLieuDamMay) {
        if (storeId.isBlank()) return
        val safeName = storeId.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        val file = File(cacheDir, "store_$safeName.json")
        runCatching { file.writeText(json.encodeToString(snapshot), Charsets.UTF_8) }
    }

    fun loadStoreSnapshot(storeId: String): DuLieuDamMay? {
        if (storeId.isBlank()) return null
        val safeName = storeId.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        val file = File(cacheDir, "store_$safeName.json")
        if (!file.exists()) return null
        return runCatching { json.decodeFromString<DuLieuDamMay>(file.readText(Charsets.UTF_8)) }.getOrNull()
    }

    // ==================== AREA MAP SAVED STORES, SCAN & EXCLUSIONS ====================

    fun loadAreaSavedStores(): List<DiaDiemSieuThiLuu> {
        val raw = prefs.getString(KEY_AREA_SAVED_STORES, null) ?: return emptyList()
        return runCatching { json.decodeFromString<List<DiaDiemSieuThiLuu>>(raw) }.getOrDefault(emptyList())
    }

    fun saveAreaSavedStores(list: List<DiaDiemSieuThiLuu>) {
        prefs.edit().putString(KEY_AREA_SAVED_STORES, json.encodeToString(list)).apply()
    }

    fun loadAreaExcludedKeywords(): List<String> {
        if (!prefs.contains(KEY_AREA_EXCLUDED_KW)) {
            val defaults = listOf("điện cơ")
            saveAreaExcludedKeywords(defaults)
            return defaults
        }
        val raw = prefs.getString(KEY_AREA_EXCLUDED_KW, null) ?: return emptyList()
        return runCatching { json.decodeFromString<List<String>>(raw) }.getOrDefault(emptyList())
    }

    fun saveAreaExcludedKeywords(list: List<String>) {
        prefs.edit().putString(KEY_AREA_EXCLUDED_KW, json.encodeToString(list)).apply()
    }

    fun loadAreaExcludedCompetitors(): List<DoiThuBiLoaiTru> {
        val raw = prefs.getString(KEY_AREA_EXCLUDED_ITEMS, null) ?: return emptyList()
        return runCatching { json.decodeFromString<List<DoiThuBiLoaiTru>>(raw) }.getOrDefault(emptyList())
    }

    fun saveAreaExcludedCompetitors(list: List<DoiThuBiLoaiTru>) {
        prefs.edit().putString(KEY_AREA_EXCLUDED_ITEMS, json.encodeToString(list)).apply()
    }

    fun loadAreaMapCache(): AreaMapCacheData? {
        val file = File(cacheDir, "area_map_scan.json")
        if (!file.exists()) return null
        return runCatching { json.decodeFromString<AreaMapCacheData>(file.readText(Charsets.UTF_8)) }.getOrNull()
    }

    fun saveAreaMapCache(data: AreaMapCacheData) {
        val file = File(cacheDir, "area_map_scan.json")
        runCatching { file.writeText(json.encodeToString(data), Charsets.UTF_8) }
    }

    fun getAreaGooglePlacesKey(): String = securePrefs.getString(KEY_AREA_GOOGLE_KEY, "") ?: ""
    fun saveAreaGooglePlacesKey(key: String) = securePrefs.edit().putString(KEY_AREA_GOOGLE_KEY, key.trim()).apply()

    fun clearAllCaches() {
        cacheDir.listFiles()?.forEach { runCatching { it.delete() } }
    }

    companion object {
        private const val KEY_SESSION = "session_json"
        private const val KEY_STORES = "stores_json"
        private const val KEY_SELECTED_STORE = "selected_store_id"
        private const val KEY_DARK_NEON = "theme_dark_neon"
        private const val KEY_GEMINI_KEYS = "local_gemini_keys"
        private const val KEY_VTB_SHEET_PREFIX = "vtb_sheet_url_"
        private const val KEY_INVENTORY_SHEET_URL = "inventory_sheet_url"
        private const val KEY_INVENTORY_STORE_FILTER = "inventory_store_filter"
        private const val KEY_ORDERS_SHEET_URL = "orders_sheet_url"
        private const val KEY_AREA_SAVED_STORES = "area_saved_stores_json"
        private const val KEY_AREA_EXCLUDED_KW = "area_excluded_kw_json"
        private const val KEY_AREA_EXCLUDED_ITEMS = "area_excluded_items_json"
        private const val KEY_AREA_GOOGLE_KEY = "area_google_places_key"
    }
}
