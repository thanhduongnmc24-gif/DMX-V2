import UIKit
import Photos
import PhotosUI
import WebKit
import SafariServices
import AVFoundation
import AVKit
import UserNotifications

extension ManHinhTruyenThong {
    func taiTrangGoogleFlow() {
        daTaiTrangFlow = true
        guard let url = URL(string: "https://flow.google.com/") else { return }
        webViewFlow.load(URLRequest(url: url))
    }

    func bamTaoDuAnMoiVaDien() {
        let p = layPromptHienCoChoFlow()
        canTaoDuAnMoiFlow = true
        hienToastFlow("Đang tạo dự án mới trên Google Flow...", mauNen: BangMauBCTD.xanhChuDao.withAlphaComponent(0.92), giuLau: 4.5)
        taiTrangGoogleFlow()
        if !p.isEmpty {
            promptChoDienFlow = p
        }
    }

    @objc func bamCopyPromptTrongFlow() {
        let p = layPromptHienCoChoFlow()
        guard !p.isEmpty else {
            hienToastFlow("Chưa có prompt — nhập thông tin ở tab Tạo nội dung trước.", mauNen: UIColor.systemOrange.withAlphaComponent(0.92))
            return
        }
        UIPasteboard.general.string = p
        hienToastFlow("Đã sao chép prompt vào bộ nhớ tạm ✓", mauNen: BangMauBCTD.xanhLaDam.withAlphaComponent(0.92))
    }

    @objc func bamMoSafariTrongApp() {
        let p = layPromptHienCoChoFlow()
        if !p.isEmpty {
            UIPasteboard.general.string = p
        }
        guard let url = URL(string: "https://flow.google.com/") else { return }
        let sf = SFSafariViewController(url: url)
        sf.modalPresentationStyle = .pageSheet
        present(sf, animated: true)
    }

    func layPromptHienCoChoFlow() -> String {
        if !promptChoDienFlow.isEmpty { return promptChoDienFlow }
        let p = oPromptFlow.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !p.isEmpty {
            promptChoDienFlow = p
            return p
        }
        return ""
    }

    @objc func bamDienPromptVaoFlow() {
        let p = layPromptHienCoChoFlow()
        guard !p.isEmpty else {
            hienToastFlow("Chưa có prompt — nhập sản phẩm ở tab Tạo nội dung trước.", mauNen: UIColor.systemOrange.withAlphaComponent(0.92))
            return
        }
        UIPasteboard.general.string = p
        bomPromptVaoWebViewFlow(p, tuDong: false, tuTaoDuAnMoi: false)
    }

    func nhanAnhChatLuongCaoTuFlow(_ img: UIImage, nguon: String = "1K/2K") {
        let vuaHoanTatFlowNen = dangChayFlowNen
        maPhienChoAnhFlow += 1
        dangChayFlowNen = false
        vongQuayFlow.stopAnimating()
        capNhatTrangThaiNutChayNen()

        let anhDaCatVien = nangCapLen1KNeuCan(catVienTrangTuDong(img))
        let pxW = Int((anhDaCatVien.size.width * anhDaCatVien.scale).rounded())
        let pxH = Int((anhDaCatVien.size.height * anhDaCatVien.scale).rounded())
        anhKetQua = anhDaCatVien
        anhKetQuaView.image = anhDaCatVien
        theAnhKetQua.isHidden = false
        dongBoXemTruocDangBaiFB()
        hienToastFlow("Đã lấy ảnh gốc \(nguon) (\(pxW)×\(pxH) px) về mục 4 ✓", mauNen: BangMauBCTD.xanhLaDam.withAlphaComponent(0.92))

        if thanhChuyenCheDo.selectedSegmentIndex == 1 {
            thanhChuyenCheDo.selectedSegmentIndex = 0
            doiCheDoTab()
        }

        if dangVietBaiNen {
            nhanTrangThai.text = "✅ Đã nhận ảnh gốc \(nguon) (\(pxW)×\(pxH) px) từ Google Flow — đang hoàn tất 3 bài viết mẫu..."
            nhanTrangThai.textColor = BangMauBCTD.xanhChuDao
        } else {
            vongQuay.stopAnimating()
            nhanTrangThai.text = "✅ Đã nhận ảnh gốc \(nguon) (\(pxW)×\(pxH) px) từ Google Flow & tự lưu phiên làm việc!"
            nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
        }

        luuPhienLamViec(ngayLapTuc: true)
        if vuaHoanTatFlowNen {
            kiemTraKetThucGiuNen(
                tieuDeThongBao: "✅ Đã tạo xong ảnh Truyền thông",
                noiDungThongBao: "Ảnh gốc \(nguon) (\(pxW)×\(pxH) px) và các bài viết mẫu đã sẵn sàng trong ứng dụng."
            )
        }

        if UIApplication.shared.applicationState == .active {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                let rect = self.theAnhKetQua.convert(self.theAnhKetQua.bounds, to: self.cuon)
                self.cuon.scrollRectToVisible(rect, animated: true)
            }
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "dmxFlowVideo", let body = message.body as? [String: Any] {
            if let urlStr = body["videoUrl"] as? String, let url = URL(string: urlStr) {
                taiVideoTrucTiepTuURLFlow(url)
                return
            }
            if let dataUrl = body["dataUrl"] as? String,
               let comma = dataUrl.firstIndex(of: ","),
               let data = Data(base64Encoded: String(dataUrl[dataUrl.index(after: comma)...])) {
                luuVaHienThiVideoTuFlow(data)
                return
            }
            return
        }
        guard message.name == "dmxFlowImage",
              let body = message.body as? [String: Any],
              let str = body["dataUrl"] as? String,
              str.hasPrefix("data:image/"),
              let comma = str.firstIndex(of: ","),
              let data = Data(base64Encoded: String(str[str.index(after: comma)...])),
              let img = UIImage(data: data) else { return }
        let pxW = Int((img.size.width * img.scale).rounded())
        let pxH = Int((img.size.height * img.scale).rounded())
        // Chỉ tự động chuyển tab khi nhận được ảnh chất lượng cao >= 800px (1K = 1024px / 2K = 2048px)
        if pxW >= 800 || pxH >= 800 {
            nhanAnhChatLuongCaoTuFlow(img, nguon: (pxW >= 1800 || pxH >= 1800) ? "2K" : "1K")
        }
    }

    @objc func bamLayAnhTuFlow() {
        maPhienChoAnhFlow += 1
        hienToastFlow("Đang kích hoạt Tải nội dung 1K (1024px+) từ Google Flow...", mauNen: BangMauBCTD.xanhChuDao.withAlphaComponent(0.92), giuLau: 4.5)
        vongQuayFlow.startAnimating()
        thucThiLayAnh1KTuFlow(cacSrcCu: [], tuDong: false)
    }

    func thucThiLayAnh1KTuFlow(cacSrcCu: [String], tuDong: Bool, phien: Int = -1, lanThu: Int = 0) {
        let asyncJS = #"""
        function sleep(ms) { return new Promise(r => setTimeout(r, ms)); }

        function collectAllElements(root, out) {
          if (!root) return;
          const all = root.querySelectorAll ? root.querySelectorAll('*') : [];
          for (const el of all) {
            out.push(el);
            if (el.shadowRoot) collectAllElements(el.shadowRoot, out);
          }
        }

        function collectMedia(root, out) {
          if (!root) return;
          const imgs = root.querySelectorAll ? root.querySelectorAll('img, canvas') : [];
          for (const el of imgs) out.push(el);
          const all = root.querySelectorAll ? root.querySelectorAll('*') : [];
          for (const el of all) { if (el.shadowRoot) collectMedia(el.shadowRoot, out); }
        }

        function isVisible(el, minW = 14, minH = 12) {
          if (!el || !el.isConnected) return false;
          const st = window.getComputedStyle(el);
          if (!st || st.display === 'none' || st.visibility === 'hidden' || parseFloat(st.opacity) === 0) return false;
          const r = el.getBoundingClientRect();
          return r.width >= minW && r.height >= minH;
        }

        function humanClick(el) {
          if (!el) return;
          window.__dmxForceTrusted = true;
          try {
            const r = el.getBoundingClientRect();
            const cx = r.left + r.width / 2;
            const cy = r.top + r.height / 2;
            const opts = { bubbles: true, cancelable: true, composed: true, view: window, clientX: cx, clientY: cy, button: 0, buttons: 1 };
            try { el.dispatchEvent(new PointerEvent('pointerover', { ...opts, pointerId: 1, pointerType: 'touch', isPrimary: true })); } catch (_) {}
            try { el.dispatchEvent(new MouseEvent('mouseover', opts)); } catch (_) {}
            try { el.dispatchEvent(new PointerEvent('pointerdown', { ...opts, pointerId: 1, pointerType: 'touch', isPrimary: true })); } catch (_) {}
            try { el.dispatchEvent(new MouseEvent('mousedown', opts)); } catch (_) {}
            try { el.dispatchEvent(new PointerEvent('pointerup', { ...opts, buttons: 0, pointerId: 1, pointerType: 'touch', isPrimary: true })); } catch (_) {}
            try { el.dispatchEvent(new MouseEvent('mouseup', { ...opts, buttons: 0 })); } catch (_) {}
            try { el.click(); } catch (_) {}
          } finally {
            window.__dmxForceTrusted = false;
          }
        }

        function isInsidePromptComposer(el) {
          if (!el) return false;
          let p = el;
          for (let k = 0; k < 6 && p && p !== document.body; k++) {
            const pr = p.getBoundingClientRect();
            // Khung nhập prompt ở đáy màn hình có chiều cao < 360px; không bao giờ duyệt lên container toàn trang
            if (pr.height > 380) break;
            if (p.hasAttribute && p.hasAttribute('data-slate-editor')) return true;
            if (p.querySelector && p.querySelector('[data-slate-editor="true"], textarea')) return true;
            p = p.parentElement;
          }
          return false;
        }

        function isUploadedAssetTile(el) {
          if (!el) return false;
          if (isInsidePromptComposer(el)) return true;
          let p = el;
          for (let k = 0; k < 5 && p && p !== document.body; k++) {
            const pr = p.getBoundingClientRect();
            if (pr.height > 420) break;
            const t = (p.innerText || p.textContent || '').toLowerCase();
            if (t.includes('san-pham-dmx')) return true;
            p = p.parentElement;
          }
          return false;
        }

        function bestSrcFromSrcset(el) {
          const ss = el.getAttribute && el.getAttribute('srcset');
          if (!ss) return '';
          let bestUrl = '';
          let bestW = 0;
          for (const part of ss.split(',')) {
            const segs = part.trim().split(/\s+/);
            if (!segs[0]) continue;
            const wMatch = (segs[1] || '').match(/(\d+)(w|x)/i);
            const score = wMatch ? parseInt(wMatch[1], 10) : 1;
            if (score >= bestW) { bestW = score; bestUrl = segs[0]; }
          }
          return bestUrl;
        }

        function buildHighResCandidateUrls(rawUrl) {
          const urls = [];
          if (Array.isArray(window.__dmxCapturedSignedUrls)) {
            for (let i = window.__dmxCapturedSignedUrls.length - 1; i >= 0; i--) {
              urls.push(window.__dmxCapturedSignedUrls[i]);
            }
          }
          if (!rawUrl) return [...new Set(urls)];
          if (/googleusercontent\.com/i.test(rawUrl)) {
            const base = rawUrl.replace(/=[a-zA-Z0-9\-_,]+(\?.*)?$/, '');
            if (base && base !== rawUrl) {
              urls.push(base + '=s0');
              urls.push(base + '=s2048');
              urls.push(base + '=w2048-h2048');
              urls.push(base + '=s1024');
              urls.push(base + '=w1024-h1024');
            } else if (!/=[a-zA-Z0-9\-_,]+$/.test(rawUrl) && !/\?/.test(rawUrl)) {
              urls.push(rawUrl + '=s0');
              urls.push(rawUrl + '=s2048');
            }
          }
          if (/[?&](w|width|sz|s)=\d+/i.test(rawUrl)) {
            urls.push(rawUrl.replace(/([?&](?:w|width|sz|s)=)\d+/ig, '$12048'));
            urls.push(rawUrl.replace(/([?&](?:w|width|sz|s)=)\d+/ig, '$11024'));
          }
          urls.push(rawUrl);
          return [...new Set(urls)];
        }

        async function fetchImageWithSize(url) {
          try {
            const resp = await fetch(url, { credentials: 'include' });
            if (!resp.ok) return null;
            const blob = await resp.blob();
            if (!blob || (!blob.type.startsWith('image/') && blob.size < 15000)) return null;
            const dataUrl = await new Promise((resolve) => {
              const fr = new FileReader();
              fr.onloadend = () => resolve(typeof fr.result === 'string' ? fr.result : null);
              fr.onerror = () => resolve(null);
              fr.readAsDataURL(blob);
            });
            if (!dataUrl) return null;
            const fixedUrl = dataUrl.startsWith('data:application/octet-stream')
              ? dataUrl.replace(/^data:application\/octet-stream/, 'data:image/png')
              : dataUrl;
            if (!fixedUrl.startsWith('data:image/')) return null;
            const dims = await new Promise((resolve) => {
              const img = new Image();
              img.onload = () => resolve({ w: img.naturalWidth || img.width || 0, h: img.naturalHeight || img.height || 0 });
              img.onerror = () => resolve({ w: 0, h: 0 });
              img.src = fixedUrl;
            });
            return { dataUrl: fixedUrl, w: dims.w, h: dims.h };
          } catch (_) {
            return null;
          }
        }

        function captureElementViaCanvas(el) {
          if (!el) return null;
          try {
            if (el.tagName === 'IMG') {
              const c = document.createElement('canvas');
              c.width = el.naturalWidth || el.width || 512;
              c.height = el.naturalHeight || el.height || 512;
              const ctx = c.getContext('2d');
              ctx.drawImage(el, 0, 0);
              const d = c.toDataURL('image/png');
              return (d && d.startsWith('data:image/')) ? d : null;
            } else if (el.tagName === 'CANVAS') {
              const d = el.toDataURL('image/png');
              return (d && d.startsWith('data:image/')) ? d : null;
            }
          } catch (_) {}
          return null;
        }

        function find1KSubmenuItem() {
          const all = [];
          collectAllElements(document, all);
          let best = null;
          let bestScore = -1;
          for (const el of all) {
            if (!isVisible(el, 24, 16)) continue;
            const r = el.getBoundingClientRect();
            if (r.width > 340 || r.height > 105) continue;
            const t = (el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim();
            if (!t || t.length > 80) continue;
            if (/nâng cấp|upgrade/i.test(t) && /4k/i.test(t)) continue;

            const is1K = /(^|\s)1k(\s|$)/i.test(t) || /kích thước gốc|original size/i.test(t);
            const is2K = /(^|\s)2k(\s|$)/i.test(t) && !/nâng cấp|upgrade/i.test(t);
            if (!is1K && !is2K) continue;

            const clickable = (el.closest && el.closest('[role="menuitem"], [role="option"], button, [role="button"], li, a')) || el;
            const cr = clickable.getBoundingClientRect();
            const target = (cr.width <= 340 && cr.height <= 105) ? clickable : el;

            let score = is1K ? 200 : 150;
            if (/kích thước gốc|original/i.test(t)) score += 80;
            if (target.matches && target.matches('[role="menuitem"], button, [role="button"], li, a')) score += 60;
            score -= Math.abs(target.getBoundingClientRect().height - 48);

            if (score > bestScore) {
              bestScore = score;
              best = target;
            }
          }
          return best;
        }

        function findDownloadMenuItem() {
          const all = [];
          collectAllElements(document, all);
          let best = null;
          let bestScore = -1;
          for (const el of all) {
            if (!isVisible(el, 24, 16)) continue;
            const r = el.getBoundingClientRect();
            if (r.width > 360 || r.height > 90) continue;
            const t = (el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim();
            if (!t || t.length > 90) continue;

            const hasDlText = /tải nội dung|tải xuống|download/i.test(t);
            let hasDlIcon = /^(download|file_download|save_alt)$/i.test(t);
            if (!hasDlIcon && el.querySelectorAll) {
              for (const ic of el.querySelectorAll('i, mat-icon, span, md-icon, google-symbol')) {
                if (/^(download|file_download|save_alt)$/i.test((ic.textContent || '').trim())) {
                  hasDlIcon = true;
                  break;
                }
              }
            }
            if (!hasDlText && !hasDlIcon) continue;

            const clickable = (el.closest && el.closest('[role="menuitem"], [role="option"], button, [role="button"], li, a')) || el;
            const cr = clickable.getBoundingClientRect();
            const target = (cr.width <= 360 && cr.height <= 90) ? clickable : el;

            let score = 0;
            if (hasDlText) score += 180;
            if (hasDlIcon) score += 120;
            if (target.matches && target.matches('[role="menuitem"], button, [role="button"], li, a')) score += 60;
            if (score > bestScore) {
              bestScore = score;
              best = target;
            }
          }
          return best;
        }

        function findImageMoreVertButton(targetImg) {
          const all = [];
          collectAllElements(document, all);

          let detailHeaderY = null;
          for (const el of all) {
            if (!isVisible(el, 14, 14)) continue;
            const t = (el.textContent || '').trim();
            if (/^(arrow_back|check|info)$/i.test(t)) {
              const r = el.getBoundingClientRect();
              if (r.top < window.innerHeight * 0.32) {
                detailHeaderY = r.top + r.height / 2;
                break;
              }
            }
          }

          let best = null;
          let bestScore = -1;
          for (const el of all) {
            if (!isVisible(el, 14, 14)) continue;
            const t = (el.textContent || '').trim();
            const aria = ((el.getAttribute && (el.getAttribute('aria-label') || el.getAttribute('title'))) || '').toLowerCase();
            const isMore = /^(more_vert|more_horiz)$/i.test(t) || /(more options|tùy chọn khác|thêm tùy chọn)/i.test(aria);
            if (!isMore) continue;

            const btn = (el.closest && el.closest('button, [role="button"]')) || el;
            if (!isVisible(btn, 18, 18)) continue;
            const r = btn.getBoundingClientRect();
            if (r.width > 76 || r.height > 76) continue;
            const cy = r.top + r.height / 2;

            let score = 100;
            if (detailHeaderY !== null && Math.abs(cy - detailHeaderY) <= 28) {
              score += 250;
            } else if (targetImg && targetImg.isConnected) {
              const ir = targetImg.getBoundingClientRect();
              if (r.left >= ir.left - 40 && r.right <= ir.right + 40 && r.top >= ir.top - 70 && r.bottom <= ir.bottom + 70) {
                score += 220;
              }
            }
            if (score > bestScore) {
              bestScore = score;
              best = btn;
            }
          }
          return { btn: best, inDetailView: detailHeaderY !== null };
        }

        async function triggerFlow1KDownloadMenu(targetImg) {
          window.__dmxUploadingSample = false;
          window.__dmxInterceptingDownload = true;
          window.__dmxDownloadWindowUntil = Date.now() + 18000;
          try {
            if (window.__dmxHighResDataUrl && window.__dmxHighResWidth >= 900) {
              return window.__dmxHighResDataUrl;
            }

            let item1K = find1KSubmenuItem();
            if (!item1K) {
              let dlItem = findDownloadMenuItem();
              if (!dlItem) {
                let moreInfo = findImageMoreVertButton(targetImg);
                if (!moreInfo.inDetailView && targetImg) {
                  humanClick(targetImg);
                  await sleep(650);
                  moreInfo = findImageMoreVertButton(targetImg);
                }
                if (moreInfo.btn) {
                  humanClick(moreInfo.btn);
                  await sleep(450);
                }
                dlItem = findDownloadMenuItem();
              }
              if (dlItem) {
                humanClick(dlItem);
                await sleep(450);
              }
              item1K = find1KSubmenuItem();
            }

            if (item1K) {
              window.__dmxHighResDataUrl = '';
              window.__dmxHighResWidth = 0;
              window.__dmxDownloadWindowUntil = Date.now() + 18000;
              humanClick(item1K);

              for (let k = 0; k < 12; k++) {
                await sleep(300);
                if (window.__dmxHighResDataUrl && window.__dmxHighResWidth >= 800) {
                  return window.__dmxHighResDataUrl;
                }
                if (Array.isArray(window.__dmxCapturedSignedUrls) && window.__dmxCapturedSignedUrls.length > 0) {
                  const latestUrl = window.__dmxCapturedSignedUrls[window.__dmxCapturedSignedUrls.length - 1];
                  const fetched = await fetchImageWithSize(latestUrl);
                  if (fetched && (fetched.w >= 800 || fetched.h >= 800)) {
                    return fetched.dataUrl;
                  }
                }
              }
            }
          } catch (_) {
          } finally {
            window.__dmxInterceptingDownload = false;
          }
          return null;
        }

        const oldSet = new Set(oldSrcs || []);
        const nodes = [];
        collectMedia(document, nodes);
        let best = null;
        let bestArea = 0;

        for (const el of nodes) {
          const r = el.getBoundingClientRect();
          if (r.width < 80 || r.height < 60 || Math.max(r.width, r.height) < 100) continue;
          const nw = el.tagName === 'IMG' ? (el.naturalWidth || r.width) : (el.width || r.width);
          const nh = el.tagName === 'IMG' ? (el.naturalHeight || r.height) : (el.height || r.height);
          if (Math.max(nw, nh) < 256 || Math.min(nw, nh) < 160) continue;
          const src = el.tagName === 'IMG' ? (el.currentSrc || el.src || '') : '';
          if (src && (oldSet.has(src) || (window.__dmxBaselineSrcs && window.__dmxBaselineSrcs.has(src)) || (window.__dmxSampleBlobUrls && window.__dmxSampleBlobUrls.has(src)))) continue;
          if (el.tagName === 'IMG' && /(avatar|profile|logo|icon|googleusercontent\.com\/a\/)/i.test(src)) continue;
          if (isUploadedAssetTile(el)) continue;

          const area = nw * nh;
          if (area >= bestArea) {
            bestArea = area;
            best = el;
          }
        }

        if (!window.__dmxUploadingSample && window.__dmxHighResDataUrl && window.__dmxHighResWidth >= 900) {
          return window.__dmxHighResDataUrl;
        }

        if (!best) {
          const fromOpenMenu = await triggerFlow1KDownloadMenu(null);
          if (fromOpenMenu) return fromOpenMenu;
          return "NOT_FOUND";
        }

        // Lưu ngay bản chụp dự phòng của ảnh mới tạo trước khi thao tác mở menu 1K (để không bao giờ bị mất ảnh nếu DOM chuyển trang chi tiết)
        let fallback512DataUrl = captureElementViaCanvas(best);

        if (best.tagName === 'IMG') {
          const rawSrc = bestSrcFromSrcset(best) || best.currentSrc || best.src || '';
          const candidates = buildHighResCandidateUrls(rawSrc);
          for (const u of candidates) {
            const res = await fetchImageWithSize(u);
            if (res && res.dataUrl) {
              if (res.w >= 900 || res.h >= 900) {
                return res.dataUrl;
              }
              if (!fallback512DataUrl) {
                fallback512DataUrl = res.dataUrl;
              }
            }
          }
        }

        // Thử tự động bấm mở menu ⋮ -> Tải nội dung xuống -> 1K (1024px)
        const menu1KDataUrl = await triggerFlow1KDownloadMenu(best);
        if (menu1KDataUrl && menu1KDataUrl.startsWith('data:image/')) {
          return menu1KDataUrl;
        }

        // Kiểm tra xem trên màn hình chi tiết có thẻ <img> nào mới xuất hiện không
        const afterNodes = [];
        collectMedia(document, afterNodes);
        for (const el of afterNodes) {
          if (el.tagName !== 'IMG') continue;
          if (isUploadedAssetTile(el)) continue;
          const s = bestSrcFromSrcset(el) || el.currentSrc || el.src || '';
          if (!s || oldSet.has(s) || (window.__dmxBaselineSrcs && window.__dmxBaselineSrcs.has(s))) continue;
          const nw = el.naturalWidth || 0, nh = el.naturalHeight || 0;
          if (nw >= 900 || nh >= 900) {
            const res = await fetchImageWithSize(s);
            if (res && res.dataUrl) return res.dataUrl;
            const cUrl = captureElementViaCanvas(el);
            if (cUrl) return cUrl;
          } else if (!fallback512DataUrl && nw >= 400 && nh >= 400) {
            const res = await fetchImageWithSize(s);
            if (res && res.dataUrl) fallback512DataUrl = res.dataUrl;
            else fallback512DataUrl = captureElementViaCanvas(el);
          }
        }

        if (fallback512DataUrl) return fallback512DataUrl;
        return "NOT_FOUND";
        """#

        webViewFlow.callAsyncJavaScript(asyncJS, arguments: ["oldSrcs": cacSrcCu], in: nil, in: .page) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let value):
                    let str = (value as? String) ?? ""
                    if str == "NOT_FOUND" || str.isEmpty || str == "CORS_BLOCKED" || !str.hasPrefix("data:image/") {
                        if tuDong && phien == self.maPhienChoAnhFlow && lanThu < 72 {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                                self?.kiemTraAnhMoiTuFlow(phien: phien, cacSrcCu: cacSrcCu, lanThu: lanThu + 1)
                            }
                            return
                        }
                        self.vongQuayFlow.stopAnimating()
                        if tuDong && self.dangChayFlowNen {
                            self.ketThucFlowNenDoLoi("Chưa lấy được ảnh từ Google Flow — bạn có thể mở tab 🌊 Google Flow để kiểm tra hoặc bấm chạy lại.")
                        } else if !tuDong {
                            self.hienToastFlow("Chưa thấy ảnh kết quả mới — hãy chờ ảnh vẽ xong hoặc bấm ⋮ → Tải nội dung → 1K.", mauNen: UIColor.systemOrange.withAlphaComponent(0.92))
                        }
                        return
                    }
                    guard let comma = str.firstIndex(of: ",") else { return }
                    let b64 = String(str[str.index(after: comma)...])
                    guard let data = Data(base64Encoded: b64), let rawImg = UIImage(data: data) else {
                        if tuDong && phien == self.maPhienChoAnhFlow && lanThu < 72 {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                                self?.kiemTraAnhMoiTuFlow(phien: phien, cacSrcCu: cacSrcCu, lanThu: lanThu + 1)
                            }
                            return
                        }
                        self.vongQuayFlow.stopAnimating()
                        if tuDong && self.dangChayFlowNen {
                            self.ketThucFlowNenDoLoi("Không giải mã được dữ liệu ảnh từ Google Flow — vui lòng thử lại.")
                        }
                        return
                    }
                    let img = self.nangCapLen1KNeuCan(rawImg)
                    let pxW = Int((img.size.width * img.scale).rounded())
                    let pxH = Int((img.size.height * img.scale).rounded())
                    self.nhanAnhChatLuongCaoTuFlow(img, nguon: (pxW >= 1800 || pxH >= 1800) ? "2K" : "1K")
                case .failure(_):
                    if tuDong && phien == self.maPhienChoAnhFlow && lanThu < 72 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                            self?.kiemTraAnhMoiTuFlow(phien: phien, cacSrcCu: cacSrcCu, lanThu: lanThu + 1)
                        }
                        return
                    }
                    self.vongQuayFlow.stopAnimating()
                    if tuDong && self.dangChayFlowNen {
                        self.ketThucFlowNenDoLoi("Kết nối Google Flow chạy nền bị gián đoạn — vui lòng thử lại.")
                    }
                }
            }
        }
    }

    /// Giữ nguyên ảnh gốc (không xóa watermark, không cắt viền).
    func catVienTrangTuDong(_ img: UIImage) -> UIImage {
        return img
    }

    /// Đảm bảo ảnh lấy về luôn đạt chuẩn tối thiểu 1K (1024px cạnh lớn) sắc nét nếu Flow chỉ trả về bản preview 512px.
    func nangCapLen1KNeuCan(_ img: UIImage) -> UIImage {
        let pxW = img.size.width * img.scale
        let pxH = img.size.height * img.scale
        let maxSide = max(pxW, pxH)
        guard maxSide > 10, maxSide < 1024 else { return img }
        let tiLe: CGFloat = 1024.0 / maxSide
        let newSize = CGSize(width: (pxW * tiLe).rounded(), height: (pxH * tiLe).rounded())
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: newSize, format: fmt).image { ctx in
            ctx.cgContext.interpolationQuality = .high
            img.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    /// Gộp tất cả ảnh mẫu của các tab sản phẩm thành 1 ảnh tham chiếu sạch (TUYỆT ĐỐI KHÔNG chèn chữ "SẢN PHẨM 1/2" hay khung viền thô lên ảnh)
    func layAnhMauTongHopChoPoster() -> UIImage? {
        luuDuLieuTabHienTai()
        let cacAnh = danhSachSanPham.compactMap { $0.anhMau }
        guard !cacAnh.isEmpty else { return nil }
        if cacAnh.count == 1 {
            return thuGonAnhThamChieu(cacAnh[0], canhToiDa: 1200)
        }

        return autoreleasepool {
            let soLuong = cacAnh.count
            let soCot: Int = (soLuong == 2) ? 2 : ((soLuong <= 4) ? 2 : 3)
            let soHang: Int = Int(ceil(Double(soLuong) / Double(soCot)))
            let cellW: CGFloat = 600
            let cellH: CGFloat = 600
            let pad: CGFloat = 20
            let canvasW = CGFloat(soCot) * cellW + CGFloat(soCot + 1) * pad
            let canvasH = CGFloat(soHang) * cellH + CGFloat(soHang + 1) * pad

            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1.0
            fmt.opaque = true
            return UIGraphicsImageRenderer(size: CGSize(width: canvasW, height: canvasH), format: fmt).image { ctx in
                ctx.cgContext.interpolationQuality = .high
                UIColor.white.setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

                for (i, anh) in cacAnh.enumerated() {
                    let col = i % soCot
                    let row = i / soCot
                    let x = pad + CGFloat(col) * (cellW + pad)
                    let y = pad + CGFloat(row) * (cellH + pad)
                    let imgArea = CGRect(x: x + 8, y: y + 8, width: cellW - 16, height: cellH - 16)

                    let iw = max(1, anh.size.width)
                    let ih = max(1, anh.size.height)
                    let scale = min(imgArea.width / iw, imgArea.height / ih)
                    let dw = iw * scale
                    let dh = ih * scale
                    let dx = imgArea.midX - dw / 2
                    let dy = imgArea.midY - dh / 2
                    anh.draw(in: CGRect(x: dx, y: dy, width: dw, height: dh))
                }
            }
        }
    }

    func thuGonAnhThamChieu(_ img: UIImage, canhToiDa: CGFloat = 1200) -> UIImage {
        let w = img.size.width
        let h = img.size.height
        let maxSide = max(w, h)
        guard maxSide > canhToiDa else { return img }
        let tiLe = canhToiDa / maxSide
        let newSize = CGSize(width: (w * tiLe).rounded(), height: (h * tiLe).rounded())
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: newSize, format: fmt).image { ctx in
            ctx.cgContext.interpolationQuality = .high
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: newSize))
            img.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    func maHoaAnhMauBase64ChoFlow() -> String {
        guard let anh = layAnhMauTongHopChoPoster() else { return "" }
        return autoreleasepool {
            let anhGon = thuGonAnhThamChieu(anh, canhToiDa: 1280)
            let data = anhGon.jpegData(compressionQuality: 0.86) ?? anhGon.pngData()
            return data?.base64EncodedString() ?? ""
        }
    }
}
