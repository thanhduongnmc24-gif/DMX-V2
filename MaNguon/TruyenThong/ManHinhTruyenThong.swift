import UIKit
import Photos
import PhotosUI
import WebKit
import SafariServices
import AVFoundation
import AVKit
import UserNotifications

final class ManHinhTruyenThong: UIViewController, PHPickerViewControllerDelegate, UITextViewDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    let thanhChuyenCheDo = UISegmentedControl(items: ["📝 Tạo bài", "🌊 Flow", "📘 Đăng bài", "🤖 AI Mess"])
    let khungTaoNoiDung = UIView()
    let khungGoogleFlow = UIView()
    let khungDangBaiFB = UIView()
    let cuonDangBaiFB = UIScrollView()
    let nganDangBaiFB = UIStackView()
    let khungAIMessenger = UIView()
    lazy var manHinhAIMessengerNhung = ManHinhCauHinhAIMessenger(laTabNhung: true)
    var daNhungAIMessenger = false
    let cuon = UIScrollView()
    let ngan = UIStackView()

    // Trình duyệt Google Flow nhúng ngay trong tab Truyền thông (gọn 1 hàng tối đa diện tích)
    var webViewFlow: WKWebView!
    var daTaiTrangFlow = false
    var canTaoDuAnMoiFlow = false
    var dangBomPromptFlow = false
    var congViecBomPromptTuDong: DispatchWorkItem?
    var maPhienChoAnhFlow: Int = 0
    var dangChayFlowNen = false
    var cheDoVideoFlowNen = false
    var dangVietBaiNen = false
    var soLanThuLaiTimOFlow = 0
    var videoKetQuaURL: URL?
    let theVideoKetQua = UIView()
    let anhThuNhoVideoView = UIImageView()
    let nutXemVideo = UIButton(type: .system)
    let nutLuuVideo = UIButton(type: .system)
    let nutChiaSeVideo = UIButton(type: .system)
    let nutTaoVideoFlow = UIButton(type: .system)
    var congViecLuuPhien: DispatchWorkItem?
    let nutHuyChayNen = UIButton(type: .system)
    let nutPhienMoi = UIButton(type: .system)

    // Quản lý nhiều tab sản phẩm để gộp chung vào 1 poster
    var danhSachSanPham: [MucSanPhamPoster] = [MucSanPhamPoster()]
    var chiSoSanPhamHienTai: Int = 0
    let cuonTabSanPham = UIScrollView()
    let nganTabSanPham = UIStackView()
    let nutThemSanPham = UIButton(type: .system)
    let nutXoaTabSanPham = UIButton(type: .system)
    let nhanTomTatNhieuSP = UILabel()
    let cuonThuNhoAnh = UIScrollView()
    let nganThuNhoAnh = UIStackView()
    var promptChoDienFlow: String = ""
    let khungToastFlow = UIView()
    let nhanTrangThaiFlow = UILabel()
    let vongQuayFlow = UIActivityIndicatorView(style: .medium)
    var congViecAnToastFlow: DispatchWorkItem?
    let nutFlowDienPrompt = UIButton(type: .system)
    let nutFlowLayAnh = UIButton(type: .system)
    let nutFlowMenuPhu = UIButton(type: .system)

    // Ảnh mẫu
    var anhMau: UIImage?
    let anhMauView = UIImageView()
    let nhanChuaCoAnhMau = UILabel()
    let nutNhapAnhMau = UIButton(type: .system)
    let nutXoaAnhMau = UIButton(type: .system)

    // Ô nhập thông tin sản phẩm
    let oTenSanPham = UITextField()
    let oGiaNiemYet = UITextField()
    let oGiaKhuyenMai = UITextField()
    let oUuDai = UITextField()
    let oDiemNoiBat = UITextView()
    let oLienHe = UITextField()
    let danhSachTyLe = ["1:1", "3:4", "4:3", "9:16", "16:9"]
    let danhSachModelFlow = ["Nano Banana 2.1", "Nano Banana 2 Lite", "Nano Banana Pro"]
    var chiSoTyLeDangChon: Int = 0
    var chiSoModelFlowDangChon: Int = 0
    let nutChonTyLe = UIButton(type: .system)
    let nutChonModelFlow = UIButton(type: .system)
    var danhSachPhongCach: [PhongCachThietKe] = KhoPhongCachThietKe.dungChung.layTatCaPhongCach()
    var idPhongCachDangChon: String = "don_gian"
    var dangChonAnhChoPhongCach = false
    var dangChonAnhDangFB = false
    let nutChonPhongCach = UIButton(type: .system)
    let nutThemPhongCachTuAnh = UIButton(type: .system)
    let nutXoaPhongCachTuyChinh = UIButton(type: .system)
    let oToneMauChuDe = UITextField()

    // Hành động & Trạng thái
    let nutMoGoogleFlow = UIButton(type: .system)
    let nutCopyPromptFlow = UIButton(type: .system)
    let nutHuongDanFlow = UIButton(type: .system)
    let oPromptFlow = UITextView()
    var promptFlowTuTaoGanNhat: String = ""
    let nutTaoTatCa = UIButton(type: .system)
    let nutChiTaoAnh = UIButton(type: .system)
    let nutChiVietBai = UIButton(type: .system)
    let vongQuay = UIActivityIndicatorView(style: .medium)
    let nhanTrangThai = UILabel()

    // Kết quả ảnh truyền thông
    var anhKetQua: UIImage?
    let theAnhKetQua = UIView()
    let anhKetQuaView = UIImageView()
    let nutLuuAnh = UIButton(type: .system)
    let nutChiaSeAnh = UIButton(type: .system)

    // Kết quả 3 phong cách bài đăng Facebook
    static let goiYMacDinhBaiDangFB = "Nội dung bài đăng Facebook theo 3 phong cách (Hài hước, Chuyên nghiệp, Chốt sale) sẽ hiển thị ở đây sau khi tạo."
    var baiDang = KetQua3BaiDangFacebook()
    let chonPhongCachBai = UISegmentedControl(items: ["😄 Hài hước", "💼 Chuyên nghiệp", "🔥 Chốt sale"])
    let oBaiDangFB = UITextView()
    let nutCopyBaiDang = UIButton(type: .system)
    var chiSoPhongCachHienTai = 0

    // Tự đăng bài lên Fanpage Facebook (ưu tiên dùng chung Token AI Messenger trên Cloudflare + Keychain dự phòng)
    struct MucFanpageDangBai {
        let pageId: String
        let tenFanpage: String
        let tokenCuoi: String
        let dungTokenMessengerCloud: Bool
        let coTrongKeychain: Bool
        let batAiMessenger: Bool

        var moTaNguon: String {
            let duoi = tokenCuoi.isEmpty ? "••••" : "••••\(tokenCuoi)"
            return dungTokenMessengerCloud ? "Token Messenger \(duoi)" : "Keychain \(duoi)"
        }
    }

    var danhSachPageMessengerCloud: [CauHinhAIMessengerPage] = []
    var danhSachFanpageFB: [ThongTinFanpageFacebook] = []
    var danhSachFanpageHopNhat: [MucFanpageDangBai] = []
    var dangTaiFanpageMessengerCloud = false
    var pageIdFBDangChon: String = ""
    let anhXemTruocDangFB = UIImageView()
    let nhanTomTatMediaDangFB = UILabel()
    let oNoiDungDangFB = UITextView()
    let nutChonAnhDangFB = UIButton(type: .system)
    let nutMoTabAIMessengerTuDangBai = UIButton(type: .system)
    var dangDongBoTextFB = false
    let nhanTaiKhoanFB = UILabel()
    let nutChonFanpageFB = UIButton(type: .system)
    let nutQuanLyKhoaFB = UIButton(type: .system)
    let chonLoaiDinhKemFB = UISegmentedControl(items: ["🖼️ Ảnh + Bài", "🎬 Video + Bài", "📝 Chỉ chữ"])
    let chonCheDoDangFB = UISegmentedControl(items: ["🔒 Test (Nháp)", "🌍 Công khai", "⏰ Hẹn giờ"])
    let nhanMoTaCheDoDangFB = UILabel()
    let nganHenGioFB = UIStackView()
    let chonThoiGianHenGioFB = UIDatePicker()
    let nutDangLenFanpageFB = UIButton(type: .system)
    let vongQuayDangFB = UIActivityIndicatorView(style: .medium)
    let nhanTrangThaiDangFB = UILabel()
    var dangDangBaiFB = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        dungGiaoDien()
        khoiPhucPhienLamViec()
        napLaiDanhSachFanpageFB()
        let chamAnBanPhim = UITapGestureRecognizer(target: self, action: #selector(anBanPhim))
        chamAnBanPhim.cancelsTouchesInView = false
        view.addGestureRecognizer(chamAnBanPhim)
        NotificationCenter.default.addObserver(self, selector: #selector(luuPhienKhiVaoNen), name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(luuPhienKhiVaoNen), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(napLaiDanhSachFanpageFB), name: .duLieuDMXDaDongBo, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(napLaiDanhSachFanpageFB), name: .taiKhoanDMXBiDangXuat, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(napLaiDanhSachFanpageFB), name: .cauHinhAIMessengerDaCapNhat, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        napLaiDanhSachFanpageFB()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        BoGiuChayNenTruyenThong.dungChung.ketThucGiuNen()
    }

    @objc func luuPhienKhiVaoNen() {
        luuPhienLamViec(ngayLapTuc: true)
    }

    @objc func anBanPhim() {
        view.endEditing(true)
    }

    func dungGiaoDien() {
        thanhChuyenCheDo.selectedSegmentIndex = 0
        thanhChuyenCheDo.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11.5, weight: .semibold)], for: .normal)
        thanhChuyenCheDo.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11.5, weight: .bold)], for: .selected)
        thanhChuyenCheDo.translatesAutoresizingMaskIntoConstraints = false
        thanhChuyenCheDo.addTarget(self, action: #selector(doiCheDoTab), for: .valueChanged)
        view.addSubview(thanhChuyenCheDo)

        khungTaoNoiDung.translatesAutoresizingMaskIntoConstraints = false
        khungTaoNoiDung.backgroundColor = BangMauBCTD.nenTrang
        khungGoogleFlow.translatesAutoresizingMaskIntoConstraints = false
        // Luôn giữ khungGoogleFlow không ẩn phía sau các tab khác để WKWebView chạy JS/layout/tải ảnh 100% ngầm mà không cần mở tab Flow
        khungGoogleFlow.isHidden = false
        khungGoogleFlow.isUserInteractionEnabled = false

        khungDangBaiFB.translatesAutoresizingMaskIntoConstraints = false
        khungDangBaiFB.backgroundColor = BangMauBCTD.nenThePhu
        khungDangBaiFB.isHidden = true

        khungAIMessenger.translatesAutoresizingMaskIntoConstraints = false
        khungAIMessenger.backgroundColor = BangMauBCTD.nenThePhu
        khungAIMessenger.isHidden = true

        view.addSubview(khungGoogleFlow)
        view.addSubview(khungDangBaiFB)
        view.addSubview(khungAIMessenger)
        view.addSubview(khungTaoNoiDung)
        view.bringSubviewToFront(thanhChuyenCheDo)

        NSLayoutConstraint.activate([
            thanhChuyenCheDo.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            thanhChuyenCheDo.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            thanhChuyenCheDo.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            thanhChuyenCheDo.heightAnchor.constraint(equalToConstant: 32),

            khungTaoNoiDung.topAnchor.constraint(equalTo: thanhChuyenCheDo.bottomAnchor, constant: 6),
            khungTaoNoiDung.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungTaoNoiDung.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khungTaoNoiDung.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            khungGoogleFlow.topAnchor.constraint(equalTo: thanhChuyenCheDo.bottomAnchor, constant: 4),
            khungGoogleFlow.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungGoogleFlow.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khungGoogleFlow.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            khungDangBaiFB.topAnchor.constraint(equalTo: thanhChuyenCheDo.bottomAnchor, constant: 6),
            khungDangBaiFB.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungDangBaiFB.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khungDangBaiFB.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            khungAIMessenger.topAnchor.constraint(equalTo: thanhChuyenCheDo.bottomAnchor, constant: 6),
            khungAIMessenger.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungAIMessenger.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khungAIMessenger.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        cuon.translatesAutoresizingMaskIntoConstraints = false
        cuon.keyboardDismissMode = .interactive
        cuon.alwaysBounceVertical = true
        khungTaoNoiDung.addSubview(cuon)

        ngan.axis = .vertical
        ngan.spacing = 14
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: khungTaoNoiDung.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: khungTaoNoiDung.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: khungTaoNoiDung.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: khungTaoNoiDung.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 8),
            ngan.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 14),
            ngan.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -14),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -28)
        ])

        ngan.addArrangedSubview(taoTheAnhMau())
        ngan.addArrangedSubview(taoTheThongTinSanPham())
        ngan.addArrangedSubview(taoTheHanhDong())
        ngan.addArrangedSubview(taoTheAnhKetQua())
        ngan.addArrangedSubview(taoTheVideoKetQua())
        ngan.addArrangedSubview(taoTheBaiDangFacebook())

        dungKhungGoogleFlow()
        dungKhungDangBaiFB()
    }

    func dungKhungGoogleFlow() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        let flowHookJS = #"""
        (function() {
          if (window.__dmxTrustedHookInstalled) return;
          window.__dmxTrustedHookInstalled = true;
          window.__dmxForceTrusted = false;
          window.__dmxUploadingSample = false;
          window.__dmxInterceptingDownload = false;
          window.__dmxDownloadWindowUntil = 0;
          window.__dmxHighResDataUrl = '';
          window.__dmxHighResWidth = 0;
          window.__dmxHighResHeight = 0;
          window.__dmxCapturedSignedUrls = [];
          window.__dmxCapturedVideoUrls = [];
          window.__dmxSampleBlobUrls = new Set();
          window.__dmxBaselineSrcs = new Set();

          function isDownloadCaptureAllowed() {
            if (window.__dmxUploadingSample) return false;
            if (window.__dmxInterceptingDownload) return true;
            if (Date.now() < (window.__dmxDownloadWindowUntil || 0)) return true;
            return false;
          }

          // Tự động mở cửa sổ bắt file tải 1K/2K trong 15 giây khi người dùng hoặc script bấm vào nút "1K", "2K", "Tải nội dung xuống"
          document.addEventListener('click', function(ev) {
            try {
              if (window.__dmxUploadingSample) return;
              const el = ev.target;
              if (!el) return;
              const container = (el.closest && el.closest('[role="menuitem"], [role="option"], button, [role="button"], li, a')) || el;
              const txt = ((container.innerText || container.textContent || '') + ' ' + (el.innerText || el.textContent || '')).replace(/\s+/g, ' ').trim().toLowerCase();
              if (/(^|\s)(1k|2k)(\s|$)|kích thước gốc|đã tăng độ phân giải|tải nội dung|tải xuống|download|file_download|save_alt/i.test(txt)) {
                window.__dmxDownloadWindowUntil = Date.now() + 15000;
              }
            } catch (_) {}
          }, true);

          function notifyNativeHighRes(dataUrl, w, h) {
            if (!isDownloadCaptureAllowed()) return;
            if (!dataUrl || !dataUrl.startsWith('data:image/')) return;
            if ((w || 0) >= window.__dmxHighResWidth) {
              window.__dmxHighResDataUrl = dataUrl;
              window.__dmxHighResWidth = w || 1024;
              window.__dmxHighResHeight = h || 1024;
            }
            try {
              if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.dmxFlowImage) {
                window.webkit.messageHandlers.dmxFlowImage.postMessage({
                  dataUrl: dataUrl,
                  width: w || 0,
                  height: h || 0
                });
              }
            } catch (_) {}
          }

          function inspectAndStoreBlob(blob, forceNotify = false) {
            if (!isDownloadCaptureAllowed()) return;
            if (!blob || !(blob instanceof Blob)) return;
            if (blob.name && /san-pham-dmx|dmx_sample/i.test(blob.name)) return;
            const t = (blob.type || '').toLowerCase();
            if (t && !t.startsWith('image/') && !t.includes('octet-stream')) return;
            if (blob.size < 18000) return;
            try {
              const fr = new FileReader();
              fr.onloadend = () => {
                if (!isDownloadCaptureAllowed()) return;
                const res = typeof fr.result === 'string' ? fr.result : '';
                if (!res.startsWith('data:image/') && !res.startsWith('data:application/octet-stream')) return;
                const dataUrl = res.startsWith('data:application/octet-stream')
                  ? res.replace(/^data:application\/octet-stream/, 'data:image/png')
                  : res;
                const img = new Image();
                img.onload = () => {
                  if (!isDownloadCaptureAllowed()) return;
                  const nw = img.naturalWidth || img.width || 0;
                  const nh = img.naturalHeight || img.height || 0;
                  if (nw >= 800 || nh >= 800 || (forceNotify && nw >= 512)) {
                    notifyNativeHighRes(dataUrl, nw, nh);
                  }
                };
                img.src = dataUrl;
              };
              fr.readAsDataURL(blob);
            } catch (_) {}
          }

          window.__dmxInspectAndStoreBlob = inspectAndStoreBlob;
          window.__dmxNotifyNativeHighRes = notifyNativeHighRes;

          // 1. Hook URL.createObjectURL: loại trừ hoàn toàn ảnh mẫu upload, chỉ bắt Blob khi đang thực hiện Tải xuống 1K/2K
          try {
            const origCreateObjURL = URL.createObjectURL.bind(URL);
            URL.createObjectURL = function(obj) {
              const url = origCreateObjURL(obj);
              try {
                if (window.__dmxUploadingSample || (obj && obj.name && /san-pham-dmx|dmx_sample/i.test(obj.name))) {
                  window.__dmxSampleBlobUrls.add(url);
                  window.__dmxBaselineSrcs.add(url);
                  return url;
                }
                if (isDownloadCaptureAllowed() && (obj instanceof Blob) && obj.size >= 25000) {
                  inspectAndStoreBlob(obj, false);
                }
              } catch (_) {}
              return url;
            };
          } catch (_) {}

          // 2. Hook HTMLAnchorElement.prototype.click để bắt ngay sự kiện bấm tải <a download href="..."> của nút 1K / 2K
          try {
            const origAnchorClick = HTMLAnchorElement.prototype.click;
            HTMLAnchorElement.prototype.click = function() {
              try {
                const href = this.href || this.getAttribute('href') || '';
                if (href && !window.__dmxUploadingSample && !window.__dmxSampleBlobUrls.has(href)) {
                  const hasDl = this.hasAttribute('download') || /flow-content\.google|googleusercontent\.com|getMediaUrlRedirect/i.test(href);
                  if (hasDl) {
                    window.__dmxDownloadWindowUntil = Date.now() + 15000;
                    if (href.startsWith('data:image/')) {
                      const img = new Image();
                      img.onload = () => notifyNativeHighRes(href, img.naturalWidth || 1024, img.naturalHeight || 1024);
                      img.src = href;
                      return;
                    }
                    if (href.startsWith('blob:') || /^https?:\/\//i.test(href)) {
                      fetch(href, { credentials: 'include' })
                        .then(r => r.ok ? r.blob() : null)
                        .then(b => { if (b) inspectAndStoreBlob(b, true); })
                        .catch(() => {});
                      if (window.__dmxInterceptingDownload) {
                        return;
                      }
                    }
                  }
                }
              } catch (_) {}
              return origAnchorClick.apply(this, arguments);
            };
          } catch (_) {}

          // 3. Hook window.fetch: chỉ bắt ảnh tải về khi đang ở chế độ tải 1K/2K (không bao giờ bắt nhầm ảnh mẫu đang upload)
          try {
            const origFetch = window.fetch.bind(window);
            window.fetch = async function(...args) {
              const resp = await origFetch(...args);
              try {
                if (!isDownloadCaptureAllowed()) return resp;
                const url = (resp && resp.url) || (typeof args[0] === 'string' ? args[0] : '') || '';
                if (window.__dmxBaselineSrcs.has(url) || window.__dmxSampleBlobUrls.has(url)) return resp;
                const ct = (resp.headers && resp.headers.get && (resp.headers.get('content-type') || '')).toLowerCase();
                if (ct.startsWith('video/') || (/\.mp4(\?|$)/i.test(url) && !window.__dmxBaselineSrcs.has(url))) {
                  if (url && !window.__dmxCapturedVideoUrls.includes(url)) {
                    window.__dmxCapturedVideoUrls.push(url);
                  }
                } else if (ct.startsWith('image/') || (/flow-content\.google/i.test(url) && !ct.includes('video'))) {
                  resp.clone().blob().then(b => inspectAndStoreBlob(b, /flow-content\.google/i.test(url))).catch(() => {});
                } else if (/batchexecute|flowCreationAgent|getMedia/i.test(url)) {
                  resp.clone().text().then(txt => {
                    const matches = txt.match(/https:\/\/(?:flow-content\.google|lh3\.googleusercontent\.com)\/[^\s"'\\<>]+/g) || [];
                    for (const rawM of matches) {
                      const clean = rawM.replace(/\\u003d/gi, '=').replace(/\\u0026/gi, '&').replace(/\\\//g, '/');
                      if (!window.__dmxBaselineSrcs.has(clean) && !window.__dmxCapturedSignedUrls.includes(clean)) {
                        window.__dmxCapturedSignedUrls.push(clean);
                      }
                    }
                  }).catch(() => {});
                }
              } catch (_) {}
              return resp;
            };
          } catch (_) {}

          // 4. Hook isTrusted = true cho các sự kiện click tự động trên nút arrow_forward và menu tải 1K
          function wrapTrustedEvent(e) {
            if (!e || typeof e !== 'object') return e;
            try {
              return new Proxy(e, {
                get(target, prop) {
                  if (prop === 'isTrusted') return true;
                  if (prop === 'nativeEvent') {
                    const ne = Reflect.get(target, prop, target);
                    return ne ? wrapTrustedEvent(ne) : wrapTrustedEvent(target);
                  }
                  const val = Reflect.get(target, prop, target);
                  return typeof val === 'function' ? val.bind(target) : val;
                }
              });
            } catch (_) {
              return e;
            }
          }
          window.__dmxWrapTrustedEvent = wrapTrustedEvent;

          try {
            const desc = Object.getOwnPropertyDescriptor(Event.prototype, 'isTrusted');
            if (desc && desc.get) {
              const origGet = desc.get;
              Object.defineProperty(Event.prototype, 'isTrusted', {
                get: function() {
                  if (window.__dmxForceTrusted) return true;
                  try { return origGet.call(this); } catch (_) { return true; }
                },
                configurable: true,
                enumerable: true
              });
            }
          } catch (_) {}

          const origAdd = EventTarget.prototype.addEventListener;
          const origRemove = EventTarget.prototype.removeEventListener;
          const wrapMap = new WeakMap();

          EventTarget.prototype.addEventListener = function(type, listener, options) {
            if (!listener) return origAdd.call(this, type, listener, options);
            let byType = wrapMap.get(listener);
            if (!byType) {
              byType = new Map();
              wrapMap.set(listener, byType);
            }
            let wrapped = byType.get(type);
            if (!wrapped) {
              if (typeof listener === 'function') {
                wrapped = function(e) {
                  const arg = (window.__dmxForceTrusted && e) ? wrapTrustedEvent(e) : e;
                  return listener.call(this, arg);
                };
              } else if (typeof listener === 'object' && typeof listener.handleEvent === 'function') {
                wrapped = {
                  handleEvent: function(e) {
                    const arg = (window.__dmxForceTrusted && e) ? wrapTrustedEvent(e) : e;
                    return listener.handleEvent(arg);
                  }
                };
              } else {
                wrapped = listener;
              }
              byType.set(type, wrapped);
            }
            return origAdd.call(this, type, wrapped, options);
          };

          EventTarget.prototype.removeEventListener = function(type, listener, options) {
            const byType = listener ? wrapMap.get(listener) : null;
            const wrapped = byType ? byType.get(type) : null;
            return origRemove.call(this, type, wrapped || listener, options);
          };
        })();
        """#
        let userScript = WKUserScript(source: flowHookJS, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        config.userContentController.addUserScript(userScript)
        config.userContentController.add(self, name: "dmxFlowImage")
        config.userContentController.add(self, name: "dmxFlowVideo")

        webViewFlow = WKWebView(frame: .zero, configuration: config)
        webViewFlow.navigationDelegate = self
        webViewFlow.uiDelegate = self
        webViewFlow.allowsBackForwardNavigationGestures = true
        webViewFlow.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
        webViewFlow.translatesAutoresizingMaskIntoConstraints = false

        nutFlowDienPrompt.setTitle("✨ Điền + Ảnh", for: .normal)
        nutFlowDienPrompt.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutFlowDienPrompt.backgroundColor = BangMauBCTD.xanhLaDam
        nutFlowDienPrompt.setTitleColor(.white, for: .normal)
        nutFlowDienPrompt.layer.cornerRadius = 8
        nutFlowDienPrompt.heightAnchor.constraint(equalToConstant: 32).isActive = true
        nutFlowDienPrompt.addTarget(self, action: #selector(bamDienPromptVaoFlow), for: .touchUpInside)

        nutFlowLayAnh.setTitle("📥 Lấy ảnh", for: .normal)
        nutFlowLayAnh.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutFlowLayAnh.backgroundColor = BangMauBCTD.xanhChuDao
        nutFlowLayAnh.setTitleColor(.white, for: .normal)
        nutFlowLayAnh.layer.cornerRadius = 8
        nutFlowLayAnh.heightAnchor.constraint(equalToConstant: 32).isActive = true
        nutFlowLayAnh.addTarget(self, action: #selector(bamLayAnhTuFlow), for: .touchUpInside)

        nutFlowMenuPhu.setImage(UIImage(systemName: "ellipsis.circle.fill"), for: .normal)
        nutFlowMenuPhu.tintColor = BangMauBCTD.xanhChuDao
        nutFlowMenuPhu.backgroundColor = BangMauBCTD.nenTrang
        nutFlowMenuPhu.layer.cornerRadius = 8
        nutFlowMenuPhu.layer.borderWidth = 1
        nutFlowMenuPhu.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutFlowMenuPhu.widthAnchor.constraint(equalToConstant: 34).isActive = true
        nutFlowMenuPhu.heightAnchor.constraint(equalToConstant: 32).isActive = true
        nutFlowMenuPhu.showsMenuAsPrimaryAction = true
        nutFlowMenuPhu.menu = taoMenuPhuFlow()

        vongQuayFlow.hidesWhenStopped = true
        vongQuayFlow.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)

        let hangGom = UIStackView(arrangedSubviews: [nutFlowDienPrompt, nutFlowLayAnh, vongQuayFlow, nutFlowMenuPhu])
        hangGom.axis = .horizontal
        hangGom.spacing = 6
        hangGom.alignment = .center
        hangGom.translatesAutoresizingMaskIntoConstraints = false
        nutFlowDienPrompt.widthAnchor.constraint(equalTo: nutFlowLayAnh.widthAnchor).isActive = true

        let nenCongCu = UIView()
        nenCongCu.backgroundColor = BangMauBCTD.nenThePhu
        nenCongCu.translatesAutoresizingMaskIntoConstraints = false
        nenCongCu.addSubview(hangGom)

        // Toast nổi bán trong suốt ở mép trên WebView, tự ẩn sau vài giây để không che diện tích Flow
        khungToastFlow.backgroundColor = UIColor.black.withAlphaComponent(0.78)
        khungToastFlow.layer.cornerRadius = 10
        khungToastFlow.clipsToBounds = true
        khungToastFlow.alpha = 0
        khungToastFlow.isUserInteractionEnabled = false
        khungToastFlow.translatesAutoresizingMaskIntoConstraints = false

        nhanTrangThaiFlow.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTrangThaiFlow.textColor = .white
        nhanTrangThaiFlow.numberOfLines = 2
        nhanTrangThaiFlow.textAlignment = .center
        nhanTrangThaiFlow.translatesAutoresizingMaskIntoConstraints = false
        khungToastFlow.addSubview(nhanTrangThaiFlow)

        khungGoogleFlow.addSubview(nenCongCu)
        khungGoogleFlow.addSubview(webViewFlow)
        khungGoogleFlow.addSubview(khungToastFlow)

        NSLayoutConstraint.activate([
            nenCongCu.topAnchor.constraint(equalTo: khungGoogleFlow.topAnchor),
            nenCongCu.leadingAnchor.constraint(equalTo: khungGoogleFlow.leadingAnchor),
            nenCongCu.trailingAnchor.constraint(equalTo: khungGoogleFlow.trailingAnchor),

            hangGom.topAnchor.constraint(equalTo: nenCongCu.topAnchor, constant: 4),
            hangGom.leadingAnchor.constraint(equalTo: nenCongCu.leadingAnchor, constant: 10),
            hangGom.trailingAnchor.constraint(equalTo: nenCongCu.trailingAnchor, constant: -10),
            hangGom.bottomAnchor.constraint(equalTo: nenCongCu.bottomAnchor, constant: -4),

            webViewFlow.topAnchor.constraint(equalTo: nenCongCu.bottomAnchor),
            webViewFlow.leadingAnchor.constraint(equalTo: khungGoogleFlow.leadingAnchor),
            webViewFlow.trailingAnchor.constraint(equalTo: khungGoogleFlow.trailingAnchor),
            webViewFlow.bottomAnchor.constraint(equalTo: khungGoogleFlow.bottomAnchor),

            khungToastFlow.topAnchor.constraint(equalTo: webViewFlow.topAnchor, constant: 8),
            khungToastFlow.leadingAnchor.constraint(greaterThanOrEqualTo: khungGoogleFlow.leadingAnchor, constant: 14),
            khungToastFlow.trailingAnchor.constraint(lessThanOrEqualTo: khungGoogleFlow.trailingAnchor, constant: -14),
            khungToastFlow.centerXAnchor.constraint(equalTo: khungGoogleFlow.centerXAnchor),

            nhanTrangThaiFlow.topAnchor.constraint(equalTo: khungToastFlow.topAnchor, constant: 6),
            nhanTrangThaiFlow.leadingAnchor.constraint(equalTo: khungToastFlow.leadingAnchor, constant: 12),
            nhanTrangThaiFlow.trailingAnchor.constraint(equalTo: khungToastFlow.trailingAnchor, constant: -12),
            nhanTrangThaiFlow.bottomAnchor.constraint(equalTo: khungToastFlow.bottomAnchor, constant: -6)
        ])
    }

    func taoMenuPhuFlow() -> UIMenu {
        return UIMenu(title: "Tùy chọn Google Flow", children: [
            UIAction(title: "Tạo dự án mới & Điền ngay", image: UIImage(systemName: "plus.square.on.square")) { [weak self] _ in
                self?.bamTaoDuAnMoiVaDien()
            },
            UIAction(title: "Copy Prompt dự phòng", image: UIImage(systemName: "doc.on.doc")) { [weak self] _ in
                self?.bamCopyPromptTrongFlow()
            },
            UIAction(title: "Tải lại trang", image: UIImage(systemName: "arrow.clockwise")) { [weak self] _ in
                self?.webViewFlow.reload()
            },
            UIAction(title: "Trang chủ Flow", image: UIImage(systemName: "house")) { [weak self] _ in
                self?.taiTrangGoogleFlow()
            },
            UIAction(title: "Quay lại trang trước", image: UIImage(systemName: "chevron.left")) { [weak self] _ in
                if self?.webViewFlow.canGoBack == true { self?.webViewFlow.goBack() }
            },
            UIAction(title: "Mở bằng Safari trong app", image: UIImage(systemName: "safari")) { [weak self] _ in
                self?.bamMoSafariTrongApp()
            }
        ])
    }

    func hienToastFlow(_ thongDiep: String, mauNen: UIColor = UIColor.black.withAlphaComponent(0.8), giuLau: TimeInterval = 3.0) {
        congViecAnToastFlow?.cancel()
        nhanTrangThaiFlow.text = thongDiep
        nhanTrangThaiFlow.textColor = .white
        khungToastFlow.backgroundColor = mauNen
        UIView.animate(withDuration: 0.2) {
            self.khungToastFlow.alpha = 1
        }
        let congViec = DispatchWorkItem { [weak self] in
            UIView.animate(withDuration: 0.3) {
                self?.khungToastFlow.alpha = 0
            }
        }
        congViecAnToastFlow = congViec
        DispatchQueue.main.asyncAfter(deadline: .now() + giuLau, execute: congViec)
    }

    @objc func doiCheDoTab() {
        view.endEditing(true)
        let idx = thanhChuyenCheDo.selectedSegmentIndex
        khungTaoNoiDung.isHidden = (idx != 0)
        khungDangBaiFB.isHidden = (idx != 2)
        khungAIMessenger.isHidden = (idx != 3)

        // Luôn giữ khungGoogleFlow không ẩn để WKWebView chạy nền ổn định
        khungGoogleFlow.isHidden = false
        khungGoogleFlow.isUserInteractionEnabled = (idx == 1)

        switch idx {
        case 1:
            view.bringSubviewToFront(khungGoogleFlow)
            if !daTaiTrangFlow {
                taiTrangGoogleFlow()
            }
        case 2:
            view.bringSubviewToFront(khungDangBaiFB)
            dongBoXemTruocDangBaiFB()
            napLaiDanhSachFanpageFB()
        case 3:
            nhungManHinhAIMessengerNeuCan()
            view.bringSubviewToFront(khungAIMessenger)
        default:
            view.bringSubviewToFront(khungTaoNoiDung)
        }
        view.bringSubviewToFront(thanhChuyenCheDo)
    }

    func nhungManHinhAIMessengerNeuCan() {
        guard !daNhungAIMessenger else { return }
        daNhungAIMessenger = true
        let child = manHinhAIMessengerNhung
        addChild(child)
        child.view.translatesAutoresizingMaskIntoConstraints = false
        khungAIMessenger.addSubview(child.view)
        NSLayoutConstraint.activate([
            child.view.topAnchor.constraint(equalTo: khungAIMessenger.topAnchor),
            child.view.leadingAnchor.constraint(equalTo: khungAIMessenger.leadingAnchor),
            child.view.trailingAnchor.constraint(equalTo: khungAIMessenger.trailingAnchor),
            child.view.bottomAnchor.constraint(equalTo: khungAIMessenger.bottomAnchor)
        ])
        child.didMove(toParent: self)
    }

    func dungKhungDangBaiFB() {
        cuonDangBaiFB.translatesAutoresizingMaskIntoConstraints = false
        cuonDangBaiFB.keyboardDismissMode = .interactive
        cuonDangBaiFB.alwaysBounceVertical = true
        khungDangBaiFB.addSubview(cuonDangBaiFB)

        nganDangBaiFB.axis = .vertical
        nganDangBaiFB.spacing = 14
        nganDangBaiFB.translatesAutoresizingMaskIntoConstraints = false
        cuonDangBaiFB.addSubview(nganDangBaiFB)

        NSLayoutConstraint.activate([
            cuonDangBaiFB.topAnchor.constraint(equalTo: khungDangBaiFB.topAnchor),
            cuonDangBaiFB.leadingAnchor.constraint(equalTo: khungDangBaiFB.leadingAnchor),
            cuonDangBaiFB.trailingAnchor.constraint(equalTo: khungDangBaiFB.trailingAnchor),
            cuonDangBaiFB.bottomAnchor.constraint(equalTo: khungDangBaiFB.bottomAnchor),

            nganDangBaiFB.topAnchor.constraint(equalTo: cuonDangBaiFB.contentLayoutGuide.topAnchor, constant: 8),
            nganDangBaiFB.leadingAnchor.constraint(equalTo: cuonDangBaiFB.frameLayoutGuide.leadingAnchor, constant: 14),
            nganDangBaiFB.trailingAnchor.constraint(equalTo: cuonDangBaiFB.frameLayoutGuide.trailingAnchor, constant: -14),
            nganDangBaiFB.bottomAnchor.constraint(equalTo: cuonDangBaiFB.contentLayoutGuide.bottomAnchor, constant: -28)
        ])

        nganDangBaiFB.addArrangedSubview(taoTheXemTruocNoiDungDangFB())
        nganDangBaiFB.addArrangedSubview(taoTheDangFanpageFacebook())
        dongBoXemTruocDangBaiFB()
    }
}
