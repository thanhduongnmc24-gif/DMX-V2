import UIKit
import MapKit
import CoreLocation
import Security

final class DichVuQuetKhuVuc {
    static let dungChung = DichVuQuetKhuVuc()
    private init() {}

    static let khoaGoogleApiKey = "dmx_google_maps_api_key_v1"
    private static let dichVuKeychainGG = "com.thanhduong.v2dmx.google-places-key"

    var googleApiKey: String {
        get {
            if let keyKC = Self.docGoogleKeyTuKeychain(), !keyKC.isEmpty {
                return keyKC
            }
            // Di chuyển tự động key cũ từ UserDefaults sang Keychain để bảo mật tốt hơn
            let cu = (UserDefaults.standard.string(forKey: Self.khoaGoogleApiKey) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !cu.isEmpty {
                Self.luuGoogleKeyVaoKeychain(cu)
                UserDefaults.standard.removeObject(forKey: Self.khoaGoogleApiKey)
                return cu
            }
            return ""
        }
        set {
            let sach = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            UserDefaults.standard.removeObject(forKey: Self.khoaGoogleApiKey)
            Self.luuGoogleKeyVaoKeychain(sach)
        }
    }

    private static func docGoogleKeyTuKeychain() -> String? {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: dichVuKeychainGG,
            kSecAttrAccount as String: khoaGoogleApiKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &ref) == errSecSuccess,
              let data = ref as? Data else { return nil }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func luuGoogleKeyVaoKeychain(_ key: String) {
        let xoa: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: dichVuKeychainGG,
            kSecAttrAccount as String: khoaGoogleApiKey
        ]
        SecItemDelete(xoa as CFDictionary)
        guard !key.isEmpty, let data = key.data(using: .utf8) else { return }
        var them = xoa
        them[kSecValueData as String] = data
        them[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(them as CFDictionary, nil)
    }

    private let phienMang: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 14
        cfg.timeoutIntervalForResource = 22
        return URLSession(configuration: cfg)
    }()

    /// Quét đồng thời nhiều tâm (1 hoặc nhiều siêu thị/địa điểm) rồi hợp nhất, loại trùng
    func quetNhieuTam(
        cacTam: [CLLocationCoordinate2D],
        banKinhMet: Double,
        capNhatTrangThai: @escaping (String) -> Void,
        hoanThanh: @escaping ([DiaDiemQuet], [String]) -> Void
    ) {
        guard !cacTam.isEmpty else {
            DispatchQueue.main.async { hoanThanh([], []) }
            return
        }

        let nhomTong = DispatchGroup()
        let khoa = NSLock()
        var tatCaGop: [DiaDiemQuet] = []
        var nguonSet: Set<String> = []

        DispatchQueue.main.async {
            if cacTam.count > 1 {
                capNhatTrangThai("Đang quét đồng thời \(cacTam.count) vị trí đã chọn...")
            } else {
                capNhatTrangThai("Đang quét đối thủ, ĐMX/TGDĐ, trường học & chợ...")
            }
        }

        for tam in cacTam {
            nhomTong.enter()
            quetMotTam(tam: tam, banKinhMet: banKinhMet) { ds, dsNguon in
                khoa.lock()
                tatCaGop.append(contentsOf: ds)
                for n in dsNguon { nguonSet.insert(n) }
                khoa.unlock()
                nhomTong.leave()
            }
        }

        nhomTong.notify(queue: .global(qos: .userInitiated)) {
            let daLoc = self.hopNhatVaLoaiTrungNhieuTam(tatCaGop, cacTam: cacTam, banKinhMet: banKinhMet)
            DispatchQueue.main.async {
                hoanThanh(daLoc, Array(nguonSet).sorted())
            }
        }
    }

    private func quetMotTam(
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        hoanThanh: @escaping ([DiaDiemQuet], [String]) -> Void
    ) {
        let nhom = DispatchGroup()
        let khoa = NSLock()
        var tatCa: [DiaDiemQuet] = []
        var ghiChuNguon: [String] = []

        func themKetQua(_ ds: [DiaDiemQuet], tenNguon: String) {
            khoa.lock()
            tatCa.append(contentsOf: ds)
            if !ds.isEmpty { ghiChuNguon.append(tenNguon) }
            khoa.unlock()
        }

        // 1. Nguồn Apple MapKit LocalSearch
        nhom.enter()
        quetBangAppleLocalSearch(tam: tam, banKinhMet: banKinhMet) { ds in
            themKetQua(ds, tenNguon: "Apple Map")
            nhom.leave()
        }

        // 2. Nguồn OpenStreetMap Overpass API
        nhom.enter()
        quetBangOverpassOSM(tam: tam, banKinhMet: banKinhMet) { ds in
            themKetQua(ds, tenNguon: "OpenStreetMap")
            nhom.leave()
        }

        // 3. Nguồn Google Places API (nếu người dùng đã nhập API Key)
        let keyGG = googleApiKey
        if !keyGG.isEmpty {
            nhom.enter()
            quetBangGooglePlaces(tam: tam, banKinhMet: banKinhMet, apiKey: keyGG) { ds in
                themKetQua(ds, tenNguon: "Google Places")
                nhom.leave()
            }
        }

        nhom.notify(queue: .global(qos: .userInitiated)) {
            hoanThanh(tatCa, ghiChuNguon)
        }
    }

    // MARK: 1. Apple MKLocalSearch

    private func quetBangAppleLocalSearch(
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        hoanThanh: @escaping ([DiaDiemQuet]) -> Void
    ) {
        let vung = MKCoordinateRegion(
            center: tam,
            latitudinalMeters: banKinhMet * 2.15,
            longitudinalMeters: banKinhMet * 2.15
        )
        let truyVan: [(String, LoaiDiaDiemQuet)] = [
            ("Điện Máy Xanh", .heThongMWG),
            ("Thế Giới Di Động", .heThongMWG),
            ("điện máy", .doiThu),
            ("gia dụng", .doiThu),
            ("điện lạnh", .doiThu),
            ("máy lạnh", .doiThu),
            ("điện thoại", .doiThu),
            ("cửa hàng điện tử", .doiThu),
            ("trường học", .truongHoc),
            ("trường tiểu học", .truongHoc),
            ("trường THCS", .truongHoc),
            ("trường THPT", .truongHoc),
            ("trường mầm non", .truongHoc),
            ("chợ", .cho),
            ("nhà hàng quán ăn", .khac),
            ("cà phê trà sữa", .khac),
            ("shop quần áo thời trang", .khac),
            ("thú cưng pet shop", .khac),
            ("siêu thị mini nhà thuốc", .khac)
        ]

        let nhom = DispatchGroup()
        let khoa = NSLock()
        var ketQua: [DiaDiemQuet] = []
        let viTriTam = CLLocation(latitude: tam.latitude, longitude: tam.longitude)

        for (tuKhoa, loaiGoiY) in truyVan {
            nhom.enter()
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = tuKhoa
            req.region = vung
            req.resultTypes = .pointOfInterest

            let search = MKLocalSearch(request: req)
            search.start { resp, _ in
                defer { nhom.leave() }
                guard let items = resp?.mapItems else { return }
                var danhSachTam: [DiaDiemQuet] = []
                for item in items {
                    let ten = (item.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !ten.isEmpty else { continue }
                    let toaDo = item.placemark.coordinate
                    let kc = viTriTam.distance(from: CLLocation(latitude: toaDo.latitude, longitude: toaDo.longitude))
                    guard kc <= banKinhMet else { continue }

                    if let cat = item.pointOfInterestCategory, self.laDanhMucAppleBiLoai(cat) {
                        continue
                    }
                    let diaChi = self.dinhDangDiaChi(item.placemark)
                    guard let loaiChuan = self.phanLoaiChinhXac(ten: ten, diaChi: diaChi, goiY: loaiGoiY, tagOSMChacChan: false) else {
                        continue
                    }

                    let id = "apple_\(loaiChuan.rawValue)_\(Int(toaDo.latitude * 100000))_\(Int(toaDo.longitude * 100000))"
                    danhSachTam.append(DiaDiemQuet(
                        id: id,
                        ten: ten,
                        diaChi: diaChi,
                        loai: loaiChuan,
                        viDo: toaDo.latitude,
                        kinhDo: toaDo.longitude,
                        khoangCachMet: kc,
                        nguon: "Apple"
                    ))
                }
                khoa.lock()
                ketQua.append(contentsOf: danhSachTam)
                khoa.unlock()
            }
        }

        nhom.notify(queue: .global(qos: .userInitiated)) {
            hoanThanh(ketQua)
        }
    }

    private func dinhDangDiaChi(_ pm: MKPlacemark) -> String {
        let phan = [pm.subThoroughfare, pm.thoroughfare, pm.subLocality, pm.locality]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return phan.joined(separator: ", ")
    }

    // MARK: 2. OpenStreetMap Overpass API

    private func quetBangOverpassOSM(
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        hoanThanh: @escaping ([DiaDiemQuet]) -> Void
    ) {
        let r = Int(max(100, min(20000, banKinhMet)))
        let lat = String(format: "%.6f", tam.latitude)
        let lon = String(format: "%.6f", tam.longitude)

        let query = """
        [out:json][timeout:16];
        (
          nwr(around:\(r),\(lat),\(lon))["amenity"~"^(school|kindergarten|college|university|marketplace|restaurant|cafe|fast_food|pharmacy|veterinary)$"];
          nwr(around:\(r),\(lat),\(lon))["shop"~"^(electronics|appliance|electrical|houseware|hifi|computer|mobile_phone|marketplace|clothes|fashion|pet|convenience|supermarket|bakery|beauty|hairdresser|shoes|cosmetics)$"];
          nwr(around:\(r),\(lat),\(lon))["name"~"^(Chợ|Trường|Điện [Mm]áy|Điện [Ll]ạnh|Điện [Tt]hoại|Máy [Ll]ạnh|Thế [Gg]iới [Dd]i [Đđ]ộng|TopZone|Gia [Dd]ụng|Siêu [Tt]hị Điện)",i];
        );
        out center tags 420;
        """

        let cacMayChu = [
            "https://overpass-api.de/api/interpreter",
            "https://overpass.kumi.systems/api/interpreter"
        ]

        goiOverpass(danhSachURL: cacMayChu, chiSo: 0, query: query, tam: tam, banKinhMet: banKinhMet, hoanThanh: hoanThanh)
    }

    private func goiOverpass(
        danhSachURL: [String],
        chiSo: Int,
        query: String,
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        hoanThanh: @escaping ([DiaDiemQuet]) -> Void
    ) {
        guard chiSo < danhSachURL.count, let url = URL(string: danhSachURL[chiSo]) else {
            hoanThanh([])
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        req.setValue("DMX-V2-iOS/1.0", forHTTPHeaderField: "User-Agent")
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let body = "data=" + (query.addingPercentEncoding(withAllowedCharacters: allowed) ?? query)
        req.httpBody = body.data(using: .utf8)

        phienMang.dataTask(with: req) { [weak self] data, resp, err in
            guard let self = self else { hoanThanh([]); return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if err != nil || code != 200 || data == nil {
                self.goiOverpass(danhSachURL: danhSachURL, chiSo: chiSo + 1, query: query, tam: tam, banKinhMet: banKinhMet, hoanThanh: hoanThanh)
                return
            }
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let elements = json["elements"] as? [[String: Any]] else {
                hoanThanh([])
                return
            }

            let viTriTam = CLLocation(latitude: tam.latitude, longitude: tam.longitude)
            var ketQua: [DiaDiemQuet] = []

            for el in elements {
                let tags = el["tags"] as? [String: Any] ?? [:]
                let ten = ((tags["name"] as? String) ?? (tags["brand"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !ten.isEmpty else { continue }

                var latVal: Double?
                var lonVal: Double?
                if let la = el["lat"] as? Double, let lo = el["lon"] as? Double {
                    latVal = la; lonVal = lo
                } else if let center = el["center"] as? [String: Any],
                          let la = center["lat"] as? Double, let lo = center["lon"] as? Double {
                    latVal = la; lonVal = lo
                }
                guard let la = latVal, let lo = lonVal else { continue }

                let kc = viTriTam.distance(from: CLLocation(latitude: la, longitude: lo))
                guard kc <= banKinhMet else { continue }

                let amenity = (tags["amenity"] as? String ?? "").lowercased()
                let shop = (tags["shop"] as? String ?? "").lowercased()

                let goiY: LoaiDiaDiemQuet?
                let tagChacChan: Bool
                if ["school", "kindergarten", "college", "university"].contains(amenity) {
                    goiY = .truongHoc
                    tagChacChan = true
                } else if amenity == "marketplace" || shop == "marketplace" {
                    goiY = .cho
                    tagChacChan = true
                } else if ["electronics", "appliance", "electrical", "houseware", "hifi", "computer", "mobile_phone"].contains(shop) {
                    goiY = .doiThu
                    tagChacChan = true
                } else if ["restaurant", "cafe", "fast_food", "pharmacy", "veterinary"].contains(amenity)
                            || ["clothes", "fashion", "pet", "convenience", "supermarket", "bakery", "beauty", "hairdresser", "shoes", "cosmetics"].contains(shop) {
                    goiY = .khac
                    tagChacChan = true
                } else {
                    goiY = nil
                    tagChacChan = false
                }

                let duong = (tags["addr:street"] as? String) ?? ""
                let soNha = (tags["addr:housenumber"] as? String) ?? ""
                let phuong = (tags["addr:suburb"] as? String) ?? (tags["addr:district"] as? String) ?? ""
                let diaChi = [soNha, duong, phuong].filter { !$0.isEmpty }.joined(separator: ", ")

                guard let loaiChuan = self.phanLoaiChinhXac(ten: ten, diaChi: diaChi, goiY: goiY, tagOSMChacChan: tagChacChan) else {
                    continue
                }

                let idNum = el["id"] as? Int64 ?? Int64(la * 100000)
                ketQua.append(DiaDiemQuet(
                    id: "osm_\(idNum)",
                    ten: ten,
                    diaChi: diaChi,
                    loai: loaiChuan,
                    viDo: la,
                    kinhDo: lo,
                    khoangCachMet: kc,
                    nguon: "OSM"
                ))
            }

            hoanThanh(ketQua)
        }.resume()
    }

    // MARK: 3. Google Places API (Tùy chọn khi người dùng nhập Key)

    private func quetBangGooglePlaces(
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        apiKey: String,
        hoanThanh: @escaping ([DiaDiemQuet]) -> Void
    ) {
        let r = Int(max(100, min(50000, banKinhMet)))
        let loc = "\(tam.latitude),\(tam.longitude)"
        let dsTruyVan: [(String, LoaiDiaDiemQuet)] = [
            ("keyword=Điện+Máy+Xanh+Thế+Giới+Di+Động", .heThongMWG),
            ("type=electronics_store&keyword=điện+máy+gia+dụng", .doiThu),
            ("type=home_goods_store&keyword=gia+dụng", .doiThu),
            ("type=school", .truongHoc),
            ("keyword=chợ", .cho),
            ("type=restaurant", .khac),
            ("type=clothing_store", .khac),
            ("type=pet_store", .khac)
        ]

        let nhom = DispatchGroup()
        let khoa = NSLock()
        var ketQua: [DiaDiemQuet] = []
        let viTriTam = CLLocation(latitude: tam.latitude, longitude: tam.longitude)

        for (thamSo, loaiGoiY) in dsTruyVan {
            let raw = "https://maps.googleapis.com/maps/api/place/nearbysearch/json?location=\(loc)&radius=\(r)&\(thamSo)&language=vi&key=\(apiKey)"
            guard let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let url = URL(string: encoded) else { continue }
            nhom.enter()
            phienMang.dataTask(with: url) { [weak self] data, _, _ in
                defer { nhom.leave() }
                guard let self = self, let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let results = json["results"] as? [[String: Any]] else { return }

                var tamDS: [DiaDiemQuet] = []
                for item in results {
                    let ten = (item["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !ten.isEmpty,
                          let geo = item["geometry"] as? [String: Any],
                          let l = geo["location"] as? [String: Any],
                          let la = l["lat"] as? Double,
                          let lo = l["lng"] as? Double else { continue }

                    let kc = viTriTam.distance(from: CLLocation(latitude: la, longitude: lo))
                    guard kc <= banKinhMet else { continue }
                    let diaChi = (item["vicinity"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

                    guard let loaiChuan = self.phanLoaiChinhXac(ten: ten, diaChi: diaChi, goiY: loaiGoiY, tagOSMChacChan: false) else {
                        continue
                    }

                    let pid = (item["place_id"] as? String) ?? "gg_\(Int(la * 100000))_\(Int(lo * 100000))"
                    tamDS.append(DiaDiemQuet(
                        id: pid,
                        ten: ten,
                        diaChi: diaChi,
                        loai: loaiChuan,
                        viDo: la,
                        kinhDo: lo,
                        khoangCachMet: kc,
                        nguon: "Google"
                    ))
                }
                khoa.lock()
                ketQua.append(contentsOf: tamDS)
                khoa.unlock()
            }.resume()
        }

        nhom.notify(queue: .global(qos: .userInitiated)) {
            hoanThanh(ketQua)
        }
    }

    // MARK: Phân Loại & Loại Trùng Thông Minh Cho Thị Trường Việt Nam

    private func chuanHoaChuoi(_ s: String) -> String {
        return s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func laDanhMucAppleBiLoai(_ cat: MKPointOfInterestCategory) -> Bool {
        let danhMucLoai: Set<MKPointOfInterestCategory> = [
            .parking, .evCharger, .atm, .postOffice, .police, .fireStation,
            .beach, .campground, .marina, .publicTransport, .airport
        ]
        return danhMucLoai.contains(cat)
    }

    private func coTuNguyen(_ chuoi: String, tu: String) -> Bool {
        let pattern = "(^|[^\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: tu) + "($|[^\\p{L}\\p{N}])"
        return chuoi.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private func phanLoaiChinhXac(
        ten: String,
        diaChi: String,
        goiY: LoaiDiaDiemQuet?,
        tagOSMChacChan: Bool
    ) -> LoaiDiaDiemQuet? {
        let tenGoc = ten.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let t = chuanHoaChuoi(ten)
        guard !t.isEmpty else { return nil }

        // 1. Nhận diện hệ thống Điện Máy Xanh / Thế Giới Di Động / TopZone
        let laHeThongMWG = t.contains("dien may xanh")
            || t.contains("the gioi di dong")
            || t.contains("topzone")
            || coTuNguyen(t, tu: "dmx")
            || coTuNguyen(t, tu: "tgdd")
        if laHeThongMWG {
            return .heThongMWG
        }

        // 2. Loại trừ các cơ quan hành chính / trạm ATM / bãi giữ xe không phải điểm kinh doanh
        let loaiTruPhiThuongMai = [
            "cong an", "uy ban", "ubnd", "buu dien", "bai giu xe", "chua ", "nha tho", "ben xe"
        ]
        if loaiTruPhiThuongMai.contains(where: { t.contains($0) }) || coTuNguyen(t, tu: "atm") {
            return nil
        }

        // 3. Nhóm KHÁC (Nhà hàng, quán ăn, cafe, trà sữa, shop quần áo, thời trang, thú cưng, pet shop, siêu thị mini, spa, nhà thuốc...)
        // Đặt trước Chợ & Đối thủ để KHÔNG BAO GIỜ nhầm "Thịt Chó" thành "Chợ" hay quán ăn/showroom thành "Đối thủ"
        let nhomAnUong = [
            "nha hang", "quan an", "quan nhau", "quan com", "com tam", "com ga", "com binh dan",
            "bun bo", "bun cha", "bun rieu", "bun dau", "bun thit", "pho bo", "pho ga", "mi quang",
            "hu tieu", "banh mi", "banh xeo", "banh canh", "banh cuon", "banh beo", "banh trang",
            "lau ", "nuong ", "hai san", "thit cho", "thit de", "thit trau", "vit quay", "ga ran",
            "dac san", "am thuc", "buffet", "tra sua", "ca phe", "cafe", "coffee", "bia hoi",
            "quan bia", "karaoke", "bakery", "tiem banh", "an vat", "be thui", "chao long",
            "chao vit", "chao ech", "quan oc", "oc ", "bo ne", "bo kho", "pizza", "burger",
            "kfc", "lotteria", "jollibee", "highlands", "phuc long", "trung nguyen", "quán "
        ]
        let nhomShopThoiTrangThuCung = [
            "quan ao", "thoi trang", "fashion", "boutique", "giay dep", "tui xach", "my pham",
            "cosmetic", "thu cung", "pet shop", "petshop", "pet ", "thu y", "grooming",
            "shop ", "cua hang thoi trang", "ao dai", "me va be", "do choi tre em", "nha sach",
            "hoa tuoi", "tiem vang", "salon", "cat toc", "tham my", "spa ", "massage", "nail",
            "nha thuoc", "pharmacy", "long chau", "an khang", "pharmacity", "phong kham", "nha khoa",
            "tap hoa", "bach hoa xanh", "winmart", "vinmart", "circle k", "gs25", "7-eleven",
            "coopfood", "satrafoods", "familymart", "ministop", "sieu thi mini",
            "khach san", "nha nghi", "homestay", "hotel", "motel", "resort", "bida", "billiards"
        ]
        let nhomXeCo = [
            "o to", "oto", "garage", "gara", "rua xe", "sua xe", "xe may", "xe dap",
            "phu tung", "lop xe", "vo xe", "cham soc xe", "cay xang", "tram xang",
            "petrolimex", "pvoil", "showroom", "dai ly xe", "hyundai", "toyota", "honda",
            "mazda", "vinfast", "mitsubishi", "suzuki", "yamaha", "ford ", "chevrolet",
            "mercedes", "bmw ", "kia ", "isuzu", "thaco", "mua ban xe", "noi that xe"
        ]

        let laNhomAnUong = nhomAnUong.contains(where: { t.contains($0) || tenGoc.contains($0) })
            || coTuNguyen(t, tu: "quan")
            || coTuNguyen(t, tu: "pho")
            || coTuNguyen(t, tu: "bun")
            || coTuNguyen(t, tu: "com")
            || coTuNguyen(t, tu: "bar")
            || coTuNguyen(t, tu: "pub")
        let laNhomThuongMaiKhac = nhomShopThoiTrangThuCung.contains(where: { t.contains($0) })
            || nhomXeCo.contains(where: { t.contains($0) })

        // Kiểm tra ngoại lệ: nếu rõ ràng là đối thủ điện máy/điện thoại (VD: FPT Shop, CellphoneS, Điện Máy Chợ Lớn) thì không đẩy sang Khác
        let tuKhoaDoiThuChuan = [
            "dien may", "sieu thi dien may", "nguyen kim", "mediamart", "pico", "dien may cho lon",
            "fpt shop", "cellphones", "viettel store", "hoang ha mobile", "di dong viet",
            "bach long", "phong vu", "gearvn", "hacom", "minh tuan mobile", "24hstore", "hc center",
            "dien lanh", "may lanh", "dieu hoa", "tu lanh", "may giat", "tu dong", "may nuoc nong",
            "dien thoai", "di dong", "smartphone", "iphone", "mobile", "laptop", "may tinh",
            "vi tinh", "tin hoc", "phu kien dien thoai", "sua chua dien thoai", "ep kinh",
            "gia dung", "do gia dung", "dien gia dung", "dien tu", "thiet bi dien", "do dien",
            "may loc nuoc", "bep tu", "bep dien", "quat dien", "noi com", "tivi", "am thanh",
            "lock&lock", "elmich", "sunhouse", "kangaroo", "karofi", "daikin", "panasonic",
            "samsung", "toshiba", "sharp", "aqua", "casper", "nagakawa", "midea", "electrolux",
            "sony", "lg electronics", "bosch"
        ]
        if tuKhoaDoiThuChuan.contains(where: { t.contains($0) }) {
            if KhoLoaiTruDoiThu.dungChung.coBiLoaiTheoTuKhoa(ten: ten, diaChi: diaChi) {
                return nil
            }
            return .doiThu
        }

        if laNhomAnUong || laNhomThuongMaiKhac {
            return .khac
        }

        // 4. Nhận diện CHỢ (giữ dấu tiếng Việt "chợ" hoặc tag marketplace OSM)
        let laDienMayChoLon = t.contains("dien may cho lon") || t.contains("sieu thi dien may")
        if !laDienMayChoLon {
            let laChoCoDau = coTuNguyen(tenGoc, tu: "chợ")
            let laMarketOSM = (tagOSMChacChan && goiY == .cho)
            if laChoCoDau || laMarketOSM {
                if !t.contains("dien may") && !t.contains("sieu thi") && !t.contains("mini") {
                    return .cho
                }
            }
        }

        // 5. Nhận diện TRƯỜNG HỌC
        let tuKhoaTruong = [
            "truong ", "tieu hoc", "thcs", "thpt", "mam non", "mau giao", "nha tre",
            "dai hoc", "cao dang", "trung cap", "hoc vien", "school", "kindergarten",
            "university", "college", "academy", "anh ngu", "ngoai ngu"
        ]
        if tuKhoaTruong.contains(where: { t.contains($0) }) || (tagOSMChacChan && goiY == .truongHoc) {
            return .truongHoc
        }

        // 6. Fallback chuẩn theo tag OSM hoặc truy vấn nhóm Khác
        if tagOSMChacChan && goiY == .doiThu {
            if KhoLoaiTruDoiThu.dungChung.coBiLoaiTheoTuKhoa(ten: ten, diaChi: diaChi) {
                return nil
            }
            return .doiThu
        }
        if goiY == .khac {
            return .khac
        }

        return nil
    }

    private func hopNhatVaLoaiTrungNhieuTam(
        _ danhSach: [DiaDiemQuet],
        cacTam: [CLLocationCoordinate2D],
        banKinhMet: Double
    ) -> [DiaDiemQuet] {
        let dsLocTam = cacTam.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }

        func khoangCachNhoNhatDenCacTam(_ item: DiaDiemQuet) -> Double {
            let loc = CLLocation(latitude: item.viDo, longitude: item.kinhDo)
            return dsLocTam.map { $0.distance(from: loc) }.min() ?? item.khoangCachMet
        }

        func uuTienNguon(_ n: String) -> Int {
            switch n {
            case "Google": return 3
            case "Apple": return 2
            default: return 1
            }
        }

        let chuanHoaKC: [DiaDiemQuet] = danhSach.compactMap { item in
            if KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru(item) {
                return nil
            }
            let kcMin = khoangCachNhoNhatDenCacTam(item)
            guard kcMin <= banKinhMet else { return nil }
            return DiaDiemQuet(
                id: item.id,
                ten: item.ten,
                diaChi: item.diaChi,
                loai: item.loai,
                viDo: item.viDo,
                kinhDo: item.kinhDo,
                khoangCachMet: kcMin,
                nguon: item.nguon
            )
        }

        let sapXep = chuanHoaKC.sorted { a, b in
            if uuTienNguon(a.nguon) != uuTienNguon(b.nguon) {
                return uuTienNguon(a.nguon) > uuTienNguon(b.nguon)
            }
            return a.khoangCachMet < b.khoangCachMet
        }

        var ketQua: [DiaDiemQuet] = []
        for item in sapXep {
            let tenChuan = chuanHoaChuoi(item.ten)
            let locItem = CLLocation(latitude: item.viDo, longitude: item.kinhDo)

            let biTrung = ketQua.contains { daCo in
                guard daCo.loai == item.loai else { return false }
                let kc = locItem.distance(from: CLLocation(latitude: daCo.viDo, longitude: daCo.kinhDo))
                if kc < 55 { return true }
                let tenDaCo = chuanHoaChuoi(daCo.ten)
                if kc < 180 && (tenChuan == tenDaCo || tenChuan.contains(tenDaCo) || tenDaCo.contains(tenChuan)) {
                    return true
                }
                return false
            }

            if !biTrung {
                ketQua.append(item)
            }
        }

        return ketQua.sorted { $0.khoangCachMet < $1.khoangCachMet }
    }
}

// MARK: - Bộ Tối Ưu Tuyến Đường Phát Tờ Rơi Hiệu Quả Nhất (TSP + 2-opt + OSRM Road Routing)

final class BoToiUuTuyenPhatToRoi {
    static let dungChung = BoToiUuTuyenPhatToRoi()
    private init() {}

    private let phienMang: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 15
        return URLSession(configuration: cfg)
    }()

    func tinhTuyenHieuQuaNhat(
        tam: CLLocationCoordinate2D,
        tenDiemXuatPhat: String = "Siêu thị (Tâm quét)",
        danhSach: [DiaDiemQuet],
        banKinhMet: Double = 2000,
        hoanThanh: @escaping (KetQuaTuyenPhatToRoi?) -> Void
    ) {
        // Ưu tiên Chợ, Trường học và Đối thủ trong đúng bán kính phát tờ rơi (nếu trống mới mở rộng sang điểm Khác)
        let trongBanKinh = danhSach.filter { $0.khoangCachMet <= banKinhMet + 25.0 }
        let dsUuTien = trongBanKinh.filter { $0.loai == .cho || $0.loai == .truongHoc || $0.loai == .doiThu }
        let dsPhatToRoi = !dsUuTien.isEmpty ? dsUuTien : trongBanKinh.filter { $0.loai != .heThongMWG }
        guard !dsPhatToRoi.isEmpty else {
            DispatchQueue.main.async { hoanThanh(nil) }
            return
        }

        let viTriAll = dsPhatToRoi.map { CLLocation(latitude: $0.viDo, longitude: $0.kinhDo) }
        var diemSo: [(DiaDiemQuet, Double)] = []
        for (i, item) in dsPhatToRoi.enumerated() {
            var score = item.loai.diemUuTienToRoi
            var lanCan = 0
            for (j, otherLoc) in viTriAll.enumerated() where i != j {
                if viTriAll[i].distance(from: otherLoc) <= 300 {
                    lanCan += 1
                }
            }
            score += Double(min(lanCan, 6)) * 1.4
            score += max(0, 2.0 - item.khoangCachMet / 1500.0)
            diemSo.append((item, score))
        }

        // Trải đều điểm dừng khắp cả 4 hướng & vươn rộng ra toàn bộ bán kính quét (không bị bó hẹp quanh tâm!)
        let kcToiThieu = max(180.0, banKinhMet * 0.14)
        let sapXepDiem = diemSo.sorted { $0.1 > $1.1 }

        // Chia 4 góc phần tư so với tâm và chọn cân bằng từng hướng (mỗi hướng tối đa 3 điểm: cả vòng trong & vòng ngoài)
        var nhomGoc: [[DiaDiemQuet]] = [[], [], [], []]
        for (uv, _) in sapXepDiem {
            let dLat = uv.viDo - tam.latitude
            let dLon = uv.kinhDo - tam.longitude
            let g: Int
            if dLat >= 0 && dLon >= 0 { g = 0 }
            else if dLat < 0 && dLon >= 0 { g = 1 }
            else if dLat < 0 && dLon < 0 { g = 2 }
            else { g = 3 }
            nhomGoc[g].append(uv)
        }

        var daChon: [DiaDiemQuet] = []
        func thuThemDiem(_ uv: DiaDiemQuet, minDist: Double) -> Bool {
            let locUV = CLLocation(latitude: uv.viDo, longitude: uv.kinhDo)
            let quaGan = daChon.contains {
                locUV.distance(from: CLLocation(latitude: $0.viDo, longitude: $0.kinhDo)) < minDist
            }
            if !quaGan {
                daChon.append(uv)
                return true
            }
            return false
        }

        // Vòng 1: Lấy 1 điểm xa/vòng ngoài (>= 45% bán kính) ở mỗi hướng để mở rộng phạm vi phủ đều toàn vòng tròn
        for g in 0..<4 {
            if let xa = nhomGoc[g].first(where: { $0.khoangCachMet >= banKinhMet * 0.45 }) {
                _ = thuThemDiem(xa, minDist: kcToiThieu)
            }
        }
        // Vòng 2: Bổ sung đều từng hướng cho đủ tối đa 11 điểm nóng
        var vong = 0
        while daChon.count < 11 && vong < 8 {
            var coThem = false
            for g in 0..<4 {
                if daChon.count >= 11 { break }
                for uv in nhomGoc[g] {
                    if daChon.contains(where: { $0.id == uv.id }) { continue }
                    if thuThemDiem(uv, minDist: kcToiThieu) {
                        coThem = true
                        break
                    }
                }
            }
            if !coThem { break }
            vong += 1
        }
        // Nếu vẫn ít hơn 6 điểm do mật độ thưa, nới khoảng cách tối thiểu xuống 120m
        if daChon.count < 6 {
            for (uv, _) in sapXepDiem where !daChon.contains(where: { $0.id == uv.id }) {
                if daChon.count >= 11 { break }
                _ = thuThemDiem(uv, minDist: 120)
            }
        }
        if daChon.isEmpty, let dau = dsPhatToRoi.first {
            daChon = [dau]
        }

        let thuTuToiUu = toiUuThuTuTSP(xuatPhat: tam, cacDiem: daChon)
        var diemCoSoThuTu: [DiaDiemQuet] = []
        for (idx, var d) in thuTuToiUu.enumerated() {
            d.soThuTuTuyen = idx + 1
            diemCoSoThuTu.append(d)
        }

        var kcTungChang: [Double] = []
        var diemTruoc = CLLocation(latitude: tam.latitude, longitude: tam.longitude)
        var tongThang: Double = 0
        for d in diemCoSoThuTu {
            let loc = CLLocation(latitude: d.viDo, longitude: d.kinhDo)
            let seg = diemTruoc.distance(from: loc)
            kcTungChang.append(seg)
            tongThang += seg
            diemTruoc = loc
        }

        var chuoiToaDo: [String] = [String(format: "%.6f,%.6f", tam.longitude, tam.latitude)]
        for d in diemCoSoThuTu {
            chuoiToaDo.append(String(format: "%.6f,%.6f", d.kinhDo, d.viDo))
        }
        let urlStr = "https://router.project-osrm.org/route/v1/driving/\(chuoiToaDo.joined(separator: ";"))?overview=full&geometries=geojson&steps=true"

        guard let url = URL(string: urlStr) else {
            let duPhong = taoKetQuaDuPhong(tam: tam, tenDiemXuatPhat: tenDiemXuatPhat, diem: diemCoSoThuTu, kcChang: kcTungChang, tongThang: tongThang)
            DispatchQueue.main.async { hoanThanh(duPhong) }
            return
        }

        var req = URLRequest(url: url)
        req.setValue("DMX-V2-iOS/1.0", forHTTPHeaderField: "User-Agent")

        phienMang.dataTask(with: req) { [weak self] data, resp, err in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if err == nil, code == 200, let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let routes = json["routes"] as? [[String: Any]],
               let firstRoute = routes.first,
               let geom = firstRoute["geometry"] as? [String: Any],
               let coords = geom["coordinates"] as? [[Double]],
               coords.count >= 2 {

                let polyCoords = coords.compactMap { pair -> CLLocationCoordinate2D? in
                    guard pair.count >= 2 else { return nil }
                    return CLLocationCoordinate2D(latitude: pair[1], longitude: pair[0])
                }
                let dist = (firstRoute["distance"] as? Double) ?? (tongThang * 1.3)
                let durSec = firstRoute["duration"] as? Double
                var legDists = kcTungChang
                let legs = (firstRoute["legs"] as? [[String: Any]]) ?? []
                if legs.count == diemCoSoThuTu.count {
                    legDists = legs.map { ($0["distance"] as? Double) ?? 0 }
                }

                let dsDiemMucTieu = diemCoSoThuTu.map {
                    DiemMucTieuTuyen(id: $0.id, ten: $0.ten, diaChi: $0.diaChi, loaiRaw: $0.loai.tieuDe, viDo: $0.viDo, kinhDo: $0.kinhDo)
                }
                let chiDan = BoDanDuongTuyenThucTe.xayDungChiDanTuOSRM(
                    legs: legs,
                    tenDiemXuatPhat: tenDiemXuatPhat,
                    cacDiemDung: dsDiemMucTieu
                )
                let phutXeMay = BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: dist, durationOSRMGiay: durSec)
                let phutDiBo = BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: dist)
                let ketQua = KetQuaTuyenPhatToRoi(
                    cacDiemDung: diemCoSoThuTu,
                    toaDoDuongDi: polyCoords,
                    tongQuangDuongMet: dist,
                    thoiGianPhut: phutXeMay,
                    laDuongThucTe: true,
                    khoangCachTungChangMet: legDists,
                    chiDanTungBuoc: chiDan,
                    thoiGianXeMayPhut: phutXeMay,
                    thoiGianDiBoPhut: phutDiBo
                )
                DispatchQueue.main.async { hoanThanh(ketQua) }
            } else {
                let duPhong = self.taoKetQuaDuPhong(tam: tam, tenDiemXuatPhat: tenDiemXuatPhat, diem: diemCoSoThuTu, kcChang: kcTungChang, tongThang: tongThang)
                DispatchQueue.main.async { hoanThanh(duPhong) }
            }
        }.resume()
    }

    private func taoKetQuaDuPhong(
        tam: CLLocationCoordinate2D,
        tenDiemXuatPhat: String,
        diem: [DiaDiemQuet],
        kcChang: [Double],
        tongThang: Double
    ) -> KetQuaTuyenPhatToRoi {
        var coords = [tam]
        coords.append(contentsOf: diem.map { $0.toaDo })
        let uocLuongMet = tongThang * 1.32
        let phutXM = BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: uocLuongMet)
        let phutDB = BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: uocLuongMet)
        var buoc: [BuocChiDanTuyen] = [
            BuocChiDanTuyen(stt: 1, hanhDong: "🚩 Xuất phát", noiDung: "Bắt đầu từ \(tenDiemXuatPhat)", khoangCachMet: 0, laDiemDung: false)
        ]
        for (i, d) in diem.enumerated() {
            let seg = i < kcChang.count ? kcChang[i] * 1.32 : d.khoangCachMet
            buoc.append(BuocChiDanTuyen(
                stt: buoc.count + 1,
                hanhDong: "📍 Điểm #\(i + 1)",
                noiDung: "Đến \(d.ten) (\(d.loai.tieuDe)) • ước lượng \(BoDanDuongTuyenThucTe.dinhDangKhoangCach(seg))",
                khoangCachMet: seg,
                laDiemDung: true
            ))
        }
        return KetQuaTuyenPhatToRoi(
            cacDiemDung: diem,
            toaDoDuongDi: coords,
            tongQuangDuongMet: uocLuongMet,
            thoiGianPhut: phutXM,
            laDuongThucTe: false,
            khoangCachTungChangMet: kcChang.map { $0 * 1.32 },
            chiDanTungBuoc: buoc,
            thoiGianXeMayPhut: phutXM,
            thoiGianDiBoPhut: phutDB
        )
    }

    private func khoangCach(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    private func toiUuThuTuTSP(xuatPhat: CLLocationCoordinate2D, cacDiem: [DiaDiemQuet]) -> [DiaDiemQuet] {
        guard cacDiem.count > 1 else { return cacDiem }
        var conLai = cacDiem
        var loTrinh: [DiaDiemQuet] = []
        var hienTai = xuatPhat

        while !conLai.isEmpty {
            var chiSoTotNhat = 0
            var kcNhoNhat = Double.greatestFiniteMagnitude
            for (idx, d) in conLai.enumerated() {
                let kc = khoangCach(hienTai, d.toaDo)
                if kc < kcNhoNhat {
                    kcNhoNhat = kc
                    chiSoTotNhat = idx
                }
            }
            let chon = conLai.remove(at: chiSoTotNhat)
            loTrinh.append(chon)
            hienTai = chon.toaDo
        }

        func tongChieuDai(_ arr: [DiaDiemQuet]) -> Double {
            guard !arr.isEmpty else { return 0 }
            var sum = khoangCach(xuatPhat, arr[0].toaDo)
            for i in 0..<(arr.count - 1) {
                sum += khoangCach(arr[i].toaDo, arr[i + 1].toaDo)
            }
            return sum
        }

        var caiThien = true
        var vong = 0
        while caiThien && vong < 30 {
            caiThien = false
            vong += 1
            let n = loTrinh.count
            guard n >= 3 else { break }
            var bestLen = tongChieuDai(loTrinh)
            for i in 0..<(n - 1) {
                for j in (i + 1)..<n {
                    var thu = loTrinh
                    thu[i...j].reverse()
                    let len = tongChieuDai(thu)
                    if len + 1.0 < bestLen {
                        loTrinh = thu
                        bestLen = len
                        caiThien = true
                    }
                }
            }
        }

        return loTrinh
    }
}

// MARK: - Màn Hình Chính Tích Hợp Google Maps & Quét Bán Kính
