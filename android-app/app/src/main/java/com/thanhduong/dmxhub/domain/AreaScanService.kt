package com.thanhduong.dmxhub.domain

import com.thanhduong.dmxhub.data.model.DiaDiemQuet
import com.thanhduong.dmxhub.data.model.DoiThuBiLoaiTru
import com.thanhduong.dmxhub.data.model.KetQuaTimDiaChi
import com.thanhduong.dmxhub.data.model.LoaiDiaDiemQuet
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder
import java.text.Normalizer
import java.util.Locale
import java.util.concurrent.TimeUnit
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

data class AreaScanResult(
    val pois: List<DiaDiemQuet>,
    val sources: List<String>,
    val excludedByFilterCount: Int,
)

/**
 * Multi-source Area Map scanning service mirroring iOS DichVuQuetVaToiUuTuyen.swift:
 * 1. ArcGIS World Geocoding (FREE, zero key, ~500ms) — Markets, Schools, Colleges, Malls, Shops
 * 2. OpenStreetMap Nominatim bounded search (FREE, ~300ms) — Schools, Markets, Supermarkets, Malls, Electronics
 * 3. Overpass OSM fast fallback (6s timeout) — Extra electronics/mobile/appliance nodes when healthy
 * 4. Google Places API (optional user API Key, exact iOS parity) — Full live competitor coverage
 */
object AreaScanService {

    private val fastClient = OkHttpClient.Builder()
        .connectTimeout(7, TimeUnit.SECONDS)
        .readTimeout(9, TimeUnit.SECONDS)
        .build()

    private val overpassClient = OkHttpClient.Builder()
        .connectTimeout(4, TimeUnit.SECONDS)
        .readTimeout(6, TimeUnit.SECONDS)
        .build()

    private val formType = "application/x-www-form-urlencoded; charset=utf-8".toMediaType()
    private val jsonType = "application/json; charset=utf-8".toMediaType()

    private val overpassEndpoints = listOf(
        "https://overpass.kumi.systems/api/interpreter",
        "https://overpass-api.de/api/interpreter",
    )

    fun normalizeVi(raw: String): String {
        return Normalizer.normalize(raw, Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
            .replace("đ", "d")
            .replace("Đ", "d")
            .lowercase(Locale.ROOT)
            .trim()
    }

    fun parseLatLngInput(raw: String): Pair<Double, Double>? {
        val rx = Regex("(-?\\d{1,2}\\.\\d+)\\s*[,;\\s]\\s*(-?\\d{2,3}\\.\\d+)")
        val m = rx.find(raw.trim()) ?: return null
        val lat = m.groupValues[1].toDoubleOrNull() ?: return null
        val lng = m.groupValues[2].toDoubleOrNull() ?: return null
        return if (lat in 8.0..24.0 && lng in 102.0..110.5) lat to lng else null
    }

    fun haversineMeters(lat1: Double, lng1: Double, lat2: Double, lng2: Double): Double {
        val r = 6_371_000.0
        val dLat = Math.toRadians(lat2 - lat1)
        val dLng = Math.toRadians(lng2 - lng1)
        val a = sin(dLat / 2).pow(2) +
            cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) * sin(dLng / 2).pow(2)
        return r * 2.0 * atan2(sqrt(a), sqrt(1.0 - a))
    }

    fun formatDistance(meters: Double): String {
        return if (meters < 1000.0) "${meters.toInt()} m"
        else String.format(Locale.US, "%.2f km", meters / 1000.0)
    }

    fun classifyPoi(name: String, shopTag: String, amenityTag: String): LoaiDiaDiemQuet {
        val n = normalizeVi(name)
        val shop = shopTag.lowercase(Locale.ROOT).trim()
        val amenity = amenityTag.lowercase(Locale.ROOT).trim()

        // 1. MWG ecosystem (ĐMX, TGDĐ, TopZone, Ava)
        val isMwg = n.contains("dien may xanh") ||
            n.contains("dmx") ||
            n.contains("the gioi di dong") ||
            n.contains("tgdd") ||
            n.contains("topzone") ||
            n.contains("avakids") ||
            n.contains("ava sport")
        if (isMwg) return LoaiDiaDiemQuet.HE_THONG_MWG

        // 2. Schools / Universities / Colleges
        val isSchool = amenity in setOf("school", "university", "college", "kindergarten") ||
            shop in setOf("school", "college", "university") ||
            n.contains("truong ") || n.startsWith("truong") ||
            n.contains("tieu hoc") || n.contains("thcs") || n.contains("thpt") ||
            n.contains("dai hoc") || n.contains("cao dang") || n.contains("mam non")
        if (isSchool) return LoaiDiaDiemQuet.TRUONG_HOC

        // 3. Markets / Supermarkets / Malls
        val isMarket = amenity in setOf("marketplace", "market") ||
            shop in setOf("supermarket", "mall", "department_store", "market", "shopping center") ||
            n.startsWith("cho ") || n.contains(" cho ") ||
            n.contains("vincom") || n.contains("go!") || n.contains("big c") ||
            n.contains("coopmart") || n.contains("co.opmart") || n.contains("bach hoa xanh") ||
            n.contains("winmart") || (n.contains("sieu thi") && !n.contains("dien may"))
        if (isMarket && !n.contains("dien may")) return LoaiDiaDiemQuet.CHO

        // 4. Electronics / Appliance / Mobile competitors (1:1 iOS)
        val competitorKeywords = listOf(
            "dien may", "cho lon", "fpt", "nguyen kim", "cellphones",
            "mediamart", "viettel store", "viettelstore", "hoang ha",
            "pico", "hc ", "gia dung", "dien lanh", "dien thoai",
            "dieu hoa", "tivi", "tu lanh", "may giat", "laptop",
            "didongviet", "di dong viet", "bach long", "mobilecity",
            "philips", "electrolux", "samsung", "panasonic", "sony center",
        )
        val isCompetitorShop = shop in setOf(
            "electronics", "electronics store", "appliance", "mobile_phone",
            "computer", "telecommunication", "radiotechnics", "cell phone"
        )
        if (isCompetitorShop || competitorKeywords.any { n.contains(it) }) {
            return LoaiDiaDiemQuet.DOI_THU
        }

        return LoaiDiaDiemQuet.KHAC
    }

    fun isCompetitorExcluded(
        name: String,
        address: String,
        id: String,
        lat: Double,
        lng: Double,
        excludedKeywords: List<String>,
        excludedItems: List<DoiThuBiLoaiTru>,
    ): Boolean {
        val haystack = normalizeVi("$name $address")
        val kwHit = excludedKeywords.any { rawKw ->
            val kw = normalizeVi(rawKw)
            kw.isNotEmpty() && haystack.contains(kw)
        }
        if (kwHit) return true

        val normName = normalizeVi(name)
        return excludedItems.any { ex ->
            ex.id == id || (normalizeVi(ex.ten) == normName && haversineMeters(lat, lng, ex.viDo, ex.kinhDo) < 60.0)
        }
    }

    suspend fun searchAddress(query: String): List<KetQuaTimDiaChi> = withContext(Dispatchers.IO) {
        val clean = query.trim()
        if (clean.isEmpty()) return@withContext emptyList()

        parseLatLngInput(clean)?.let { (lat, lng) ->
            return@withContext listOf(
                KetQuaTimDiaChi(
                    ten = "Tọa độ GPS (${String.format(Locale.US, "%.4f, %.4f", lat, lng)})",
                    diaChi = "Tâm nhập trực tiếp theo tọa độ",
                    viDo = lat,
                    kinhDo = lng,
                )
            )
        }

        val url = "https://nominatim.openstreetmap.org/search".toHttpUrl().newBuilder()
            .addQueryParameter("format", "json")
            .addQueryParameter("countrycodes", "vn")
            .addQueryParameter("addressdetails", "1")
            .addQueryParameter("limit", "6")
            .addQueryParameter("q", clean)
            .build()

        val req = Request.Builder()
            .url(url)
            .header("User-Agent", "DMXHubAndroid/4.1 (dmxhub@thanhduong)")
            .header("Accept-Language", "vi,en")
            .get()
            .build()

        runCatching {
            fastClient.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return@use emptyList()
                val arr = JSONArray(resp.body?.string().orEmpty())
                buildList {
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        val lat = obj.optString("lat").toDoubleOrNull() ?: continue
                        val lng = obj.optString("lon").toDoubleOrNull() ?: continue
                        val display = obj.optString("display_name")
                        val shortName = obj.optString("name").ifBlank {
                            display.split(",").firstOrNull()?.trim().orEmpty()
                        }
                        add(KetQuaTimDiaChi(ten = shortName, diaChi = display, viDo = lat, kinhDo = lng))
                    }
                }
            }
        }.getOrDefault(emptyList())
    }

    suspend fun scanAroundCenters(
        centers: List<Pair<Double, Double>>,
        radiusMeters: Double,
        excludeKeywords: List<String>,
        excludedItems: List<DoiThuBiLoaiTru>,
        googlePlacesApiKey: String = "",
    ): AreaScanResult = withContext(Dispatchers.IO) {
        if (centers.isEmpty()) return@withContext AreaScanResult(emptyList(), emptyList(), 0)
        val clampedRadius = radiusMeters.coerceIn(300.0, 10000.0)
        val rawCollected = mutableListOf<DiaDiemQuet>()
        val usedSources = linkedSetOf<String>()

        coroutineScope {
            val tasks = centers.flatMap { (lat, lng) ->
                val list = mutableListOf(
                    async { "ArcGIS" to scanArcGisCategories(lat, lng, clampedRadius, centers) },
                    async { "Nominatim" to scanNominatimBounded(lat, lng, clampedRadius, centers) },
                    async { "OpenStreetMap" to scanOverpassFast(lat, lng, clampedRadius, centers) },
                )
                val cleanKey = googlePlacesApiKey.trim()
                if (cleanKey.isNotEmpty()) {
                    list.add(async { "Google Places" to scanGooglePlaces(lat, lng, clampedRadius, cleanKey, centers) })
                }
                list
            }
            tasks.awaitAll().forEach { (sourceName, items) ->
                if (items.isNotEmpty()) {
                    rawCollected.addAll(items)
                    usedSources.add(sourceName)
                }
            }
        }

        // Deduplicate (< 45m + normalized name) and apply persistent exclusion rules
        val deduped = mutableListOf<DiaDiemQuet>()
        var excludedCount = 0
        // Prioritize Google Places & Overpass records first when deduplicating
        val prioritized = rawCollected.sortedWith(
            compareBy<DiaDiemQuet> {
                when (it.nguon) {
                    "Google Places" -> 0
                    "OpenStreetMap" -> 1
                    "Nominatim" -> 2
                    else -> 3
                }
            }.thenBy { it.khoangCachMet }
        )
        for (item in prioritized) {
            if (item.loai == LoaiDiaDiemQuet.DOI_THU && isCompetitorExcluded(
                    name = item.ten,
                    address = item.diaChi,
                    id = item.id,
                    lat = item.viDo,
                    lng = item.kinhDo,
                    excludedKeywords = excludeKeywords,
                    excludedItems = excludedItems,
                )
            ) {
                excludedCount++
                continue
            }
            val normName = normalizeVi(item.ten)
            val isDup = deduped.any { existing ->
                normalizeVi(existing.ten) == normName &&
                    haversineMeters(existing.viDo, existing.kinhDo, item.viDo, item.kinhDo) < 60.0
            }
            if (!isDup) deduped.add(item)
        }

        AreaScanResult(
            pois = deduped.sortedWith(
                compareBy<DiaDiemQuet> {
                    when (it.loai) {
                        LoaiDiaDiemQuet.DOI_THU -> 0
                        LoaiDiaDiemQuet.HE_THONG_MWG -> 1
                        LoaiDiaDiemQuet.CHO -> 2
                        LoaiDiaDiemQuet.TRUONG_HOC -> 3
                        LoaiDiaDiemQuet.KHAC -> 4
                    }
                }.thenBy { it.khoangCachMet }
            ),
            sources = usedSources.toList(),
            excludedByFilterCount = excludedCount,
        )
    }

    private fun computeBoundingBox(lat: Double, lng: Double, radiusMeters: Double): DoubleArray {
        val dLat = radiusMeters / 111_320.0
        val dLng = radiusMeters / (111_320.0 * cos(Math.toRadians(lat)).coerceAtLeast(0.2))
        // minLng, minLat, maxLng, maxLat
        return doubleArrayOf(lng - dLng, lat - dLat, lng + dLng, lat + dLat)
    }

    private fun scanArcGisCategories(
        lat: Double,
        lng: Double,
        radiusMeters: Double,
        centers: List<Pair<Double, Double>>,
    ): List<DiaDiemQuet> {
        val bb = computeBoundingBox(lat, lng, radiusMeters)
        val extent = String.format(Locale.US, "%.5f,%.5f,%.5f,%.5f", bb[0], bb[1], bb[2], bb[3])
        val categoryBatches = listOf(
            "Market,Supermarket,Shopping Center,Department Store" to 25,
            "School,College,University" to 25,
            "Shops and Service" to 25,
        )
        val out = mutableListOf<DiaDiemQuet>()
        for ((cats, limit) in categoryBatches) {
            val url = "https://geocode.arcgis.com/arcgis/rest/services/World/GeocodeServer/findAddressCandidates".toHttpUrl().newBuilder()
                .addQueryParameter("f", "json")
                .addQueryParameter("category", cats)
                .addQueryParameter("location", String.format(Locale.US, "%.5f,%.5f", lng, lat))
                .addQueryParameter("searchExtent", extent)
                .addQueryParameter("maxLocations", limit.toString())
                .addQueryParameter("outFields", "PlaceName,Type,StAddr")
                .build()
            runCatching {
                fastClient.newCall(Request.Builder().url(url).get().build()).execute().use { resp ->
                    if (!resp.isSuccessful) return@use
                    val arr = JSONObject(resp.body?.string().orEmpty()).optJSONArray("candidates") ?: return@use
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        val loc = obj.optJSONObject("location") ?: continue
                        val pLat = loc.optDouble("y")
                        val pLng = loc.optDouble("x")
                        if (pLat.isNaN() || pLng.isNaN()) continue
                        val dist = centers.minOfOrNull { (cLat, cLng) -> haversineMeters(cLat, cLng, pLat, pLng) } ?: continue
                        if (dist > radiusMeters + 80.0) continue
                        val attrs = obj.optJSONObject("attributes")
                        val name = attrs?.optString("PlaceName").orEmpty().ifBlank { obj.optString("address") }.trim()
                        if (name.isBlank()) continue
                        val type = attrs?.optString("Type").orEmpty()
                        val addr = attrs?.optString("StAddr").orEmpty().ifBlank { type }
                        val loai = classifyPoi(name, type, type)
                        val id = "arc_${name.hashCode()}_${(pLat * 10000).toInt()}_${(pLng * 10000).toInt()}"
                        out.add(DiaDiemQuet(id = id, ten = name, diaChi = addr, loai = loai, viDo = pLat, kinhDo = pLng, khoangCachMet = dist, nguon = "ArcGIS"))
                    }
                }
            }
        }
        return out
    }

    private fun scanNominatimBounded(
        lat: Double,
        lng: Double,
        radiusMeters: Double,
        centers: List<Pair<Double, Double>>,
    ): List<DiaDiemQuet> {
        val bb = computeBoundingBox(lat, lng, radiusMeters)
        val viewbox = String.format(Locale.US, "%.5f,%.5f,%.5f,%.5f", bb[0], bb[3], bb[2], bb[1])
        val queries = listOf("school", "chợ", "supermarket", "mall", "điện máy", "fpt", "thế giới di động")
        val out = mutableListOf<DiaDiemQuet>()
        for (q in queries) {
            val url = "https://nominatim.openstreetmap.org/search".toHttpUrl().newBuilder()
                .addQueryParameter("format", "json")
                .addQueryParameter("bounded", "1")
                .addQueryParameter("viewbox", viewbox)
                .addQueryParameter("limit", "15")
                .addQueryParameter("q", q)
                .build()
            runCatching {
                val req = Request.Builder()
                    .url(url)
                    .header("User-Agent", "DMXHubAndroid/4.1 (dmxhub@thanhduong)")
                    .header("Accept-Language", "vi,en")
                    .get()
                    .build()
                fastClient.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) return@use
                    val arr = JSONArray(resp.body?.string().orEmpty())
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        val pLat = obj.optString("lat").toDoubleOrNull() ?: continue
                        val pLng = obj.optString("lon").toDoubleOrNull() ?: continue
                        val dist = centers.minOfOrNull { (cLat, cLng) -> haversineMeters(cLat, cLng, pLat, pLng) } ?: continue
                        if (dist > radiusMeters + 80.0) continue
                        val display = obj.optString("display_name")
                        val name = obj.optString("name").ifBlank { display.split(",").firstOrNull()?.trim().orEmpty() }
                        if (name.isBlank()) continue
                        val type = obj.optString("type")
                        val loai = classifyPoi(name, type, type)
                        val id = "nom_${obj.optLong("place_id")}"
                        val addr = display.split(",").drop(1).take(2).joinToString(", ").trim().ifBlank { type }
                        out.add(DiaDiemQuet(id = id, ten = name, diaChi = addr, loai = loai, viDo = pLat, kinhDo = pLng, khoangCachMet = dist, nguon = "Nominatim"))
                    }
                }
            }
        }
        return out
    }

    private fun scanOverpassFast(
        lat: Double,
        lng: Double,
        radiusMeters: Double,
        centers: List<Pair<Double, Double>>,
    ): List<DiaDiemQuet> {
        val r = radiusMeters.toInt()
        val query = """
            [out:json][timeout:6];
            (
              node["shop"~"electronics|appliance|mobile_phone|computer|supermarket|mall"](around:$r,$lat,$lng);
              way["shop"~"electronics|appliance|mobile_phone|computer|supermarket|mall"](around:$r,$lat,$lng);
              node["amenity"~"school|marketplace"](around:$r,$lat,$lng);
              way["amenity"~"school|marketplace"](around:$r,$lat,$lng);
            );
            out center 100;
        """.trimIndent()
        val bodyStr = "data=" + URLEncoder.encode(query, "UTF-8")
        for (endpoint in overpassEndpoints) {
            val parsed = runCatching {
                val req = Request.Builder()
                    .url(endpoint)
                    .post(bodyStr.toRequestBody(formType))
                    .header("User-Agent", "DMXHubAndroid/4.1")
                    .build()
                overpassClient.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) return@use null
                    val elements = JSONObject(resp.body?.string().orEmpty()).optJSONArray("elements") ?: return@use emptyList<DiaDiemQuet>()
                    buildList<DiaDiemQuet> {
                        for (i in 0 until elements.length()) {
                            val el = elements.optJSONObject(i) ?: continue
                            val tags = el.optJSONObject("tags") ?: continue
                            val pLat = if (el.has("lat")) el.optDouble("lat") else el.optJSONObject("center")?.optDouble("lat") ?: continue
                            val pLng = if (el.has("lon")) el.optDouble("lon") else el.optJSONObject("center")?.optDouble("lon") ?: continue
                            if (pLat.isNaN() || pLng.isNaN()) continue
                            val dist = centers.minOfOrNull { (cLat, cLng) -> haversineMeters(cLat, cLng, pLat, pLng) } ?: continue
                            if (dist > radiusMeters + 80.0) continue
                            val name = tags.optString("name").ifBlank { tags.optString("brand") }.trim()
                            if (name.isBlank()) continue
                            val shop = tags.optString("shop")
                            val amenity = tags.optString("amenity")
                            val street = listOf(tags.optString("addr:housenumber"), tags.optString("addr:street"), tags.optString("addr:suburb"))
                                .filter { it.isNotBlank() }.joinToString(", ")
                            add(
                                DiaDiemQuet(
                                    id = "osm_${el.optString("type")}_${el.optLong("id")}",
                                    ten = name,
                                    diaChi = street.ifBlank { shop.ifBlank { amenity } },
                                    loai = classifyPoi(name, shop, amenity),
                                    viDo = pLat,
                                    kinhDo = pLng,
                                    khoangCachMet = dist,
                                    nguon = "OpenStreetMap",
                                )
                            )
                        }
                    }
                }
            }.getOrNull()
            if (parsed != null && parsed.isNotEmpty()) return parsed
        }
        return emptyList()
    }

    private fun scanGooglePlaces(
        lat: Double,
        lng: Double,
        radiusMeters: Double,
        apiKey: String,
        centers: List<Pair<Double, Double>>,
    ): List<DiaDiemQuet> {
        val textQueries = listOf(
            "điện máy", "Điện Máy Xanh", "Thế Giới Di Động",
            "FPT Shop", "Điện Máy Chợ Lớn", "chợ", "trường học",
        )
        val out = mutableListOf<DiaDiemQuet>()
        val url = "https://places.googleapis.com/v1/places:searchText"
        for (q in textQueries) {
            val payload = JSONObject()
                .put("textQuery", q)
                .put("languageCode", "vi")
                .put("maxResultCount", 20)
                .put(
                    "locationBias",
                    JSONObject().put(
                        "circle",
                        JSONObject()
                            .put("center", JSONObject().put("latitude", lat).put("longitude", lng))
                            .put("radius", radiusMeters.coerceAtMost(50000.0))
                    )
                )
                .toString()
            runCatching {
                val req = Request.Builder()
                    .url(url)
                    .post(payload.toRequestBody(jsonType))
                    .header("X-Goog-Api-Key", apiKey)
                    .header("X-Goog-FieldMask", "places.id,places.displayName,places.formattedAddress,places.location,places.primaryType")
                    .build()
                fastClient.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) return@use
                    val places = JSONObject(resp.body?.string().orEmpty()).optJSONArray("places") ?: return@use
                    for (i in 0 until places.length()) {
                        val p = places.optJSONObject(i) ?: continue
                        val loc = p.optJSONObject("location") ?: continue
                        val pLat = loc.optDouble("latitude")
                        val pLng = loc.optDouble("longitude")
                        val dist = centers.minOfOrNull { (cLat, cLng) -> haversineMeters(cLat, cLng, pLat, pLng) } ?: continue
                        if (dist > radiusMeters + 80.0) continue
                        val name = p.optJSONObject("displayName")?.optString("text").orEmpty().trim()
                        if (name.isBlank()) continue
                        val addr = p.optString("formattedAddress")
                        val type = p.optString("primaryType")
                        out.add(
                            DiaDiemQuet(
                                id = "gg_${p.optString("id")}",
                                ten = name,
                                diaChi = addr,
                                loai = classifyPoi(name, type, type),
                                viDo = pLat,
                                kinhDo = pLng,
                                khoangCachMet = dist,
                                nguon = "Google Places",
                            )
                        )
                    }
                }
            }
        }
        return out
    }
}
