import UIKit
import Photos
import PhotosUI
import WebKit
import SafariServices
import AVFoundation
import AVKit
import UserNotifications

extension ManHinhTruyenThong {
    func bomPromptVaoWebViewFlow(_ prompt: String, tuDong: Bool, tuTaoDuAnMoi: Bool = false) {
        if tuDong && dangBomPromptFlow {
            return
        }
        dangBomPromptFlow = true
        congViecBomPromptTuDong?.cancel()

        let tt = thuThapThongTin()
        let laVideo = cheDoVideoFlowNen
        let anhB64: String
        if laVideo {
            if let anhMauTong = layAnhMauTongHopChoPoster() {
                anhB64 = autoreleasepool {
                    let g = thuGonAnhThamChieu(anhMauTong, canhToiDa: 1280)
                    return (g.jpegData(compressionQuality: 0.86) ?? g.pngData())?.base64EncodedString() ?? ""
                }
            } else if let anhKQ = anhKetQua {
                anhB64 = autoreleasepool {
                    let g = thuGonAnhThamChieu(anhKQ, canhToiDa: 1280)
                    return (g.jpegData(compressionQuality: 0.86) ?? g.pngData())?.base64EncodedString() ?? ""
                }
            } else {
                anhB64 = ""
            }
        } else {
            anhB64 = maHoaAnhMauBase64ChoFlow()
        }
        let tyLeFlow = laVideo ? ((tt.tyLeAnh == "16:9" || tt.tyLeAnh == "4:3") ? "16:9" : "9:16") : tt.tyLeAnh
        let modelFlowDung = laVideo ? "" : tt.modelFlow
        let args: [String: Any] = [
            "promptText": prompt,
            "imageBase64": anhB64,
            "targetAspect": tyLeFlow,
            "targetModel": modelFlowDung,
            "targetMode": laVideo ? "video" : "image",
            "autoNewProject": tuTaoDuAnMoi
        ]

        let asyncJS = #"""
        function sleep(ms) { return new Promise(r => setTimeout(r, ms)); }

        function collectDocs(doc, out) {
          if (!doc) return;
          out.push(doc);
          const frames = doc.querySelectorAll ? doc.querySelectorAll('iframe') : [];
          for (const f of frames) {
            try { if (f.contentDocument) collectDocs(f.contentDocument, out); } catch (_) {}
          }
        }

        function collectAllElements(root, out) {
          if (!root) return;
          const all = root.querySelectorAll ? root.querySelectorAll('*') : [];
          for (const el of all) {
            out.push(el);
            if (el.shadowRoot) collectAllElements(el.shadowRoot, out);
          }
        }

        function isVisible(el, minW = 16, minH = 12) {
          if (!el || !el.isConnected) return false;
          const st = window.getComputedStyle(el);
          if (!st || st.display === 'none' || st.visibility === 'hidden' || parseFloat(st.opacity) === 0) return false;
          const r = el.getBoundingClientRect();
          return r.width >= minW && r.height >= minH;
        }

        function findPromptBox() {
          const docs = [];
          collectDocs(document, docs);
          const allEls = [];
          for (const d of docs) collectAllElements(d, allEls);

          let best = null;
          let bestScore = -1;

          for (const el of allEls) {
            const tag = (el.tagName || '').toUpperCase();
            const ceAttr = (el.getAttribute && el.getAttribute('contenteditable')) || '';
            const role = (el.getAttribute && el.getAttribute('role')) || '';
            const isSlate = !!(el.hasAttribute && el.hasAttribute('data-slate-editor'));
            const isEditable = isSlate
              || tag === 'TEXTAREA'
              || el.isContentEditable === true
              || (ceAttr !== '' && ceAttr !== 'false')
              || role === 'textbox';

            if (!isEditable) continue;
            if (!isVisible(el, 30, 12)) continue;
            if (el.disabled || el.readOnly || el.getAttribute('aria-disabled') === 'true') continue;

            if (tag !== 'TEXTAREA' && el.querySelector && el.querySelector('[contenteditable="true"], [contenteditable="plaintext-only"], [data-slate-editor="true"], textarea')) {
              continue;
            }

            const meta = [
              el.getAttribute('placeholder') || '',
              el.getAttribute('aria-label') || '',
              el.getAttribute('data-placeholder') || '',
              el.id || '',
              typeof el.className === 'string' ? el.className : '',
              el.closest ? (el.closest('form, section, div')?.innerText || '').slice(0, 120) : ''
            ].join(' ').toLowerCase();

            if (/(^|\s)(search|tìm kiếm|rename|project name|tên dự án)(\s|$)/i.test(meta) && !/(tạo|create|prompt|những gì|describe)/i.test(meta)) {
              continue;
            }

            const r = el.getBoundingClientRect();
            let score = 0;
            if (isSlate) score += 90;
            if (el.isContentEditable || role === 'textbox') score += 50;
            if (tag === 'TEXTAREA') score += 35;
            if (/(bạn muốn tạo|what do you want|prompt|describe|create|imagine|generate|nhập|mô tả)/i.test(meta)) score += 80;
            if (r.top > window.innerHeight * 0.25) score += 35;
            if (r.width >= 150) score += 20;
            score += Math.min(r.width / 20, 20);

            if (score > bestScore) {
              bestScore = score;
              best = el;
            }
          }

          if (!best) {
            for (const el of allEls) {
              if (!isVisible(el, 30, 12)) continue;
              const txt = (el.textContent || '').trim().toLowerCase();
              if (txt.includes('bạn muốn tạo những gì') || txt.includes('what do you want to create')) {
                let p = el;
                for (let k = 0; k < 5 && p; k++) {
                  const ed = p.querySelector && p.querySelector('[data-slate-editor], [contenteditable="true"], [role="textbox"], textarea');
                  if (ed) { best = ed; break; }
                  p = p.parentElement;
                }
                if (best) break;
              }
            }
          }
          return best;
        }

        function getBoxText(el) {
          if (!el) return '';
          if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') return (el.value || '').trim();
          if (el.querySelector && el.querySelector('[data-slate-placeholder="true"]')) {
            const clone = el.cloneNode(true);
            for (const ph of clone.querySelectorAll('[data-slate-placeholder="true"]')) {
              ph.remove();
            }
            return (clone.innerText || clone.textContent || '').trim();
          }
          return (el.innerText || el.textContent || '').trim();
        }

        async function fillPromptBox(el, text) {
          if (!el || !text) return false;
          window.__dmxForceTrusted = true;
          try {
            el.scrollIntoView({ block: 'center' });
            el.click();
            el.focus();
            await sleep(80);

            if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') {
              const proto = el.tagName === 'TEXTAREA' ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
              const setter = Object.getOwnPropertyDescriptor(proto, 'value')?.set;
              if (setter) setter.call(el, text); else el.value = text;
              el.dispatchEvent(new InputEvent('input', { bubbles: true, cancelable: true, inputType: 'insertText', data: text }));
              el.dispatchEvent(new Event('change', { bubbles: true }));
              return true;
            }

            try {
              const sel = window.getSelection();
              const range = document.createRange();
              range.selectNodeContents(el);
              sel.removeAllRanges();
              sel.addRange(range);
            } catch (_) {}

            try {
              const dt = new DataTransfer();
              dt.setData('text/plain', text);
              const pasteEvt = new ClipboardEvent('paste', {
                clipboardData: dt,
                bubbles: true,
                cancelable: true
              });
              el.dispatchEvent(pasteEvt);
              await sleep(100);
              if (getBoxText(el).includes(text.slice(0, 12))) return true;
            } catch (_) {}

            try {
              el.focus();
              document.execCommand('selectAll', false, null);
              el.dispatchEvent(new InputEvent('beforeinput', { bubbles: true, cancelable: true, inputType: 'insertText', data: text }));
              document.execCommand('insertText', false, text);
              await sleep(90);
              if (getBoxText(el).includes(text.slice(0, 12))) return true;
            } catch (_) {}

            try {
              el.dispatchEvent(new InputEvent('beforeinput', { bubbles: true, cancelable: true, inputType: 'insertText', data: text }));
              el.textContent = text;
              el.dispatchEvent(new InputEvent('input', { bubbles: true, cancelable: true, inputType: 'insertText', data: text }));
              el.dispatchEvent(new Event('change', { bubbles: true }));
              return true;
            } catch (_) {
              return false;
            }
          } finally {
            window.__dmxForceTrusted = false;
          }
        }

        async function nudgePromptBox(el) {
          if (!el) return;
          window.__dmxForceTrusted = true;
          try {
            el.focus();
            await sleep(40);
            if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') {
              const cur = el.value || '';
              const proto = el.tagName === 'TEXTAREA' ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
              const setter = Object.getOwnPropertyDescriptor(proto, 'value')?.set;
              if (setter) setter.call(el, cur + ' '); else el.value = cur + ' ';
              el.dispatchEvent(new InputEvent('input', { bubbles: true, cancelable: true, inputType: 'insertText', data: ' ' }));
              el.dispatchEvent(new Event('change', { bubbles: true }));
            } else {
              try {
                const sel = window.getSelection();
                const range = document.createRange();
                range.selectNodeContents(el);
                range.collapse(false);
                sel.removeAllRanges();
                sel.addRange(range);
              } catch (_) {}
              el.dispatchEvent(new InputEvent('beforeinput', { bubbles: true, cancelable: true, inputType: 'insertText', data: ' ' }));
              document.execCommand('insertText', false, ' ');
              el.dispatchEvent(new InputEvent('input', { bubbles: true, cancelable: true, inputType: 'insertText', data: ' ' }));
            }
            await sleep(50);
          } catch (_) {
          } finally {
            window.__dmxForceTrusted = false;
          }
        }

        async function attachSampleImage(b64, promptBox) {
          if (!b64) return 'NO_IMAGE';
          window.__dmxForceTrusted = true;
          try {
            const bin = atob(b64);
            const bytes = new Uint8Array(bin.length);
            for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
            const file = new File([bytes], 'san-pham-dmx.jpg', { type: 'image/jpeg', lastModified: Date.now() });

            const docs = [];
            collectDocs(document, docs);
            const allEls = [];
            for (const d of docs) collectAllElements(d, allEls);
            const fileInputs = allEls.filter(el => (el.tagName || '').toUpperCase() === 'INPUT' && el.type === 'file');

            for (const inp of fileInputs) {
              const acc = (inp.accept || '').toLowerCase();
              if (acc && !acc.includes('image') && !acc.includes('*')) continue;
              const dt = new DataTransfer();
              dt.items.add(file);
              inp.files = dt.files;
              inp.dispatchEvent(new Event('input', { bubbles: true }));
              inp.dispatchEvent(new Event('change', { bubbles: true }));
              return 'ATTACHED_INPUT';
            }

            const dropTargets = [];
            if (promptBox) {
              dropTargets.push(promptBox);
              if (promptBox.parentElement) dropTargets.push(promptBox.parentElement);
            }
            const mainEl = document.querySelector('main') || document.body;
            if (mainEl) dropTargets.push(mainEl);

            for (const target of dropTargets) {
              const dt = new DataTransfer();
              dt.items.add(file);
              for (const evType of ['dragenter', 'dragover', 'drop']) {
                const ev = new DragEvent(evType, {
                  bubbles: true,
                  cancelable: true,
                  dataTransfer: dt
                });
                target.dispatchEvent(ev);
              }
            }

            if (promptBox) {
              const dtPaste = new DataTransfer();
              dtPaste.items.add(file);
              const pasteImg = new ClipboardEvent('paste', {
                clipboardData: dtPaste,
                bubbles: true,
                cancelable: true
              });
              promptBox.dispatchEvent(pasteImg);
            }
            return 'ATTACHED_DROP';
          } catch (e) {
            return 'IMG_ERR:' + String(e);
          } finally {
            window.__dmxForceTrusted = false;
          }
        }

        function humanClick(el) {
          if (!el) return;
          window.__dmxForceTrusted = true;
          try {
            const r = el.getBoundingClientRect();
            const cx = r.left + r.width / 2;
            const cy = r.top + r.height / 2;
            const opts = { bubbles: true, cancelable: true, composed: true, view: window, clientX: cx, clientY: cy, button: 0, buttons: 1 };
            try { el.dispatchEvent(new PointerEvent('pointerdown', { ...opts, pointerId: 1, pointerType: 'touch', isPrimary: true })); } catch (_) {}
            try { el.dispatchEvent(new MouseEvent('mousedown', opts)); } catch (_) {}
            try { el.dispatchEvent(new PointerEvent('pointerup', { ...opts, buttons: 0, pointerId: 1, pointerType: 'touch', isPrimary: true })); } catch (_) {}
            try { el.dispatchEvent(new MouseEvent('mouseup', { ...opts, buttons: 0 })); } catch (_) {}
            try { el.click(); } catch (_) {}
          } finally {
            window.__dmxForceTrusted = false;
          }
        }

        async function applyFlowSettings(aspect, modelName) {
          let aspectOk = false;
          let modelOk = false;
          try {
            const getAllVis = () => {
              const docs = [];
              collectDocs(document, docs);
              const out = [];
              for (const d of docs) collectAllElements(d, out);
              return out.filter(el => isVisible(el, 24, 12));
            };

            const norm = (s) => (s || '').replace(/\s+/g, ' ').trim();

            function findButtonByLabel(exactLabels, rolesSelector) {
              const targets = exactLabels.map(s => s.toLowerCase());
              const vis = getAllVis();
              for (const el of vis) {
                if (el.children && el.children.length > 0) continue;
                const t = norm(el.textContent).toLowerCase();
                if (!targets.includes(t)) continue;
                const clickable = el.closest ? el.closest(rolesSelector) : null;
                if (clickable && isVisible(clickable, 24, 12)) return clickable;
                return el;
              }
              for (const el of vis) {
                if (!el.matches || !el.matches(rolesSelector)) continue;
                const t = norm(el.innerText || el.textContent).toLowerCase();
                if (t.length > 45) continue;
                for (const tg of targets) {
                  if (t === tg || t.endsWith(' ' + tg) || t.includes('\n' + tg)) return el;
                }
              }
              return null;
            }

            const btnSelector = 'button, [role="button"], [role="tab"], [role="radio"]';
            const optSelector = '[role="option"], [role="menuitem"], [role="menuitemradio"], button, li';

            let openedByUs = false;
            let pillBtn = document.querySelector('.settings-trigger-button');
            if (!pillBtn || !isVisible(pillBtn, 40, 16)) {
              pillBtn = null;
              for (const el of getAllVis()) {
                if (!el.matches || !el.matches('button, [role="button"]')) continue;
                const t = norm(el.innerText || el.textContent);
                const r = el.getBoundingClientRect();
                if (r.top < window.innerHeight * 0.45) continue;
                if (r.width > 300 || r.height > 70) continue;
                if (/(nano banana|imagen|veo|banana)/i.test(t) || /\bx[1-4]\b/i.test(t)) {
                  pillBtn = el;
                  break;
                }
              }
            }
            if (!findButtonByLabel([aspect], btnSelector) && pillBtn) {
              humanClick(pillBtn);
              openedByUs = true;
              await sleep(320);
            }

            const desiredTabs = (targetMode === 'video')
              ? ['Video', 'Videos', 'Tạo video', 'Frames to Video', 'Text to Video']
              : ['Hình ảnh', 'Image', 'Images'];
            const modeTab = findButtonByLabel(desiredTabs, btnSelector);
            if (modeTab) {
              const alreadySelected = modeTab.getAttribute('aria-selected') === 'true' || modeTab.getAttribute('data-state') === 'active' || modeTab.getAttribute('aria-checked') === 'true';
              if (!alreadySelected) {
                humanClick(modeTab);
                await sleep(280);
              }
            }

            const aspectBtn = findButtonByLabel([aspect], btnSelector);
            if (aspectBtn) {
              humanClick(aspectBtn);
              aspectOk = true;
              await sleep(240);
            }

            if (modelName) {
              const targetLow = modelName.toLowerCase();
              let dropdownBtn = null;
              for (const el of getAllVis()) {
                if (!el.matches || !el.matches('button, [role="combobox"], [role="button"]')) continue;
                const t = norm(el.innerText || el.textContent);
                const r = el.getBoundingClientRect();
                if (r.width < 120 || r.height > 72) continue;
                if (r.top > window.innerHeight * 0.86) continue;
                if (/(nano banana|imagen|veo)/i.test(t) && !/\bx[1-4]\b/i.test(t)) {
                  dropdownBtn = el;
                  break;
                }
              }
              if (dropdownBtn) {
                const curModel = norm(dropdownBtn.innerText || dropdownBtn.textContent).toLowerCase();
                if (curModel.includes(targetLow)) {
                  modelOk = true;
                } else {
                  humanClick(dropdownBtn);
                  await sleep(280);
                  const opt = findButtonByLabel([modelName], optSelector);
                  if (opt) {
                    humanClick(opt);
                    modelOk = true;
                    await sleep(220);
                  }
                }
              }
            }

            if (openedByUs) {
              const backdrop = document.querySelector('.cdk-overlay-backdrop');
              if (backdrop) {
                humanClick(backdrop);
              } else {
                document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', keyCode: 27, bubbles: true }));
              }
              await sleep(160);
              if (findButtonByLabel([aspect], btnSelector) && pillBtn && isVisible(pillBtn, 40, 16)) {
                humanClick(pillBtn);
                await sleep(180);
              }
            }
          } catch (_) {}
          return { aspectOk, modelOk };
        }

        async function clickNewProjectIfNeeded() {
          const findNewProjBtn = () => {
            const docs = [];
            collectDocs(document, docs);
            const all = [];
            for (const d of docs) collectAllElements(d, all);
            for (const el of all) {
              if (!isVisible(el, 30, 14)) continue;
              if (!el.matches || !el.matches('button, a, [role="button"]')) continue;
              const t = (el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim().toLowerCase();
              if (t.length > 50) continue;
              if (t.includes('dự án mới') || t.includes('new project') || t === '+ dự án mới' || t === '+ new project') {
                return el;
              }
            }
            return null;
          };

          let boxNow = findPromptBox();
          if (!autoNewProject && boxNow) return false;

          let btn = null;
          for (let i = 0; i < 20; i++) {
            btn = findNewProjBtn();
            if (btn) break;
            if (!autoNewProject && findPromptBox()) return false;
            await sleep(250);
          }
          if (!btn) return false;

          humanClick(btn);

          for (let i = 0; i < 32; i++) {
            await sleep(250);
            if (findPromptBox()) {
              await sleep(350);
              return true;
            }
          }
          return true;
        }

        function snapshotImageSrcs() {
          const docs = [];
          collectDocs(document, docs);
          const all = [];
          for (const d of docs) collectAllElements(d, all);
          const srcs = [];
          for (const el of all) {
            const tag = (el.tagName || '').toUpperCase();
            if (tag === 'IMG' || tag === 'VIDEO') {
              const s = el.currentSrc || el.src || (el.querySelector && el.querySelector('source')?.src) || '';
              if (s) srcs.push(s);
            }
          }
          return [...new Set(srcs)];
        }

        function getBackgroundRGB(el) {
          let cur = el;
          for (let k = 0; k < 4 && cur && cur !== document.body; k++) {
            try {
              const bg = window.getComputedStyle(cur).backgroundColor || '';
              const m = bg.match(/rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)(?:\s*,\s*([0-9.]+))?\s*\)/i);
              if (m) {
                const r = parseInt(m[1], 10), g = parseInt(m[2], 10), b = parseInt(m[3], 10);
                const a = m[4] !== undefined ? parseFloat(m[4]) : 1.0;
                if (a >= 0.35 && (r + g + b) > 30) {
                  return { r, g, b, sum: r + g + b };
                }
              }
            } catch (_) {}
            cur = cur.parentElement;
          }
          return { r: 0, g: 0, b: 0, sum: 0 };
        }

        function isWhiteBackgroundButton(el) {
          const rgb = getBackgroundRGB(el);
          return rgb.r >= 135 && rgb.g >= 135 && rgb.b >= 135 && rgb.sum >= 420;
        }

        function findGenerateArrowButton(promptBox, requireWhiteOrEnabled = true) {
          const docs = [];
          collectDocs(document, docs);
          const all = [];
          for (const d of docs) collectAllElements(d, all);

          const curBox = promptBox || findPromptBox();
          const boxRect = curBox ? curBox.getBoundingClientRect() : null;

          let bottomRowY = null;
          const trig = document.querySelector('.settings-trigger-button');
          if (trig && isVisible(trig, 40, 16)) {
            const tr = trig.getBoundingClientRect();
            bottomRowY = tr.top + tr.height / 2;
          } else {
            for (const el of all) {
              if (!isVisible(el, 40, 16)) continue;
              const r = el.getBoundingClientRect();
              if (r.height > 68 || r.top < window.innerHeight * 0.45) continue;
              const t = (el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim();
              if (t.length >= 2 && t.length <= 50 && (/(nano banana|imagen|veo)/i.test(t) || /\bx[1-4]\b/i.test(t))) {
                bottomRowY = r.top + r.height / 2;
                break;
              }
            }
          }

          const candidateSet = new Set();
          const addCandidate = (node) => {
            if (!node || !node.isConnected) return;
            const btn = node.closest ? node.closest('button, [role="button"], [type="submit"]') : null;
            if (btn && isVisible(btn, 18, 18)) {
              const br = btn.getBoundingClientRect();
              if (br.width >= 20 && br.width <= 80 && br.height >= 20 && br.height <= 80) {
                candidateSet.add(btn);
              }
            }
            let cur = node;
            for (let k = 0; k < 5 && cur && cur !== document.body && cur !== document.documentElement; k++) {
              if (isVisible(cur, 20, 20)) {
                const r = cur.getBoundingClientRect();
                if (r.width >= 20 && r.width <= 80 && r.height >= 20 && r.height <= 80) {
                  candidateSet.add(cur);
                }
              }
              cur = cur.parentElement || (cur.getRootNode && cur.getRootNode().host) || null;
            }
          };

          for (const el of all) {
            if (!isVisible(el, 10, 10)) continue;
            const tag = (el.tagName || '').toUpperCase();
            if (tag === 'I' || tag === 'MAT-ICON' || tag === 'SPAN' || tag === 'MD-ICON' || tag === 'GOOGLE-SYMBOL' || tag === 'BUTTON') {
              const txt = (el.textContent || '').trim();
              if (/^(arrow_forward|arrow_upward|arrow_right_alt|east|send|north_east|→|➔|➜)$/i.test(txt)) {
                addCandidate(el);
              }
            }
          }

          for (const el of all) {
            if (!isVisible(el, 18, 18)) continue;
            const r = el.getBoundingClientRect();
            const cx = r.left + r.width / 2;
            const cy = r.top + r.height / 2;
            if (cx < window.innerWidth * 0.60) continue;
            if (cy < window.innerHeight * 0.45) continue;
            if (boxRect && cy < boxRect.top + 28) continue;
            addCandidate(el);
          }

          const probeYs = [];
          if (bottomRowY !== null) {
            probeYs.push(bottomRowY - 6, bottomRowY, bottomRowY + 6);
          }
          for (let py = Math.floor(window.innerHeight * 0.65); py <= window.innerHeight - 14; py += 14) {
            probeYs.push(py);
          }
          for (const py of probeYs) {
            if (py < 0 || py > window.innerHeight) continue;
            for (let px = Math.floor(window.innerWidth * 0.72); px <= window.innerWidth - 8; px += 8) {
              try {
                const hit = document.elementFromPoint(px, py);
                if (hit) addCandidate(hit);
              } catch (_) {}
            }
          }

          let best = null;
          let bestScore = -1;

          for (const el of candidateSet) {
            if (!isVisible(el, 20, 20)) continue;
            const r = el.getBoundingClientRect();
            if (r.width < 20 || r.width > 80 || r.height < 20 || r.height > 80) continue;
            if (Math.abs(r.width - r.height) > 24) continue;

            const cx = r.left + r.width / 2;
            const cy = r.top + r.height / 2;

            if (cx < window.innerWidth * 0.65) continue;
            if (cy < window.innerHeight * 0.45) continue;
            if (boxRect && cy < boxRect.top + 28) continue;

            const parentBtn = el.closest ? el.closest('button, [role="button"]') : null;
            if (parentBtn && parentBtn !== el) {
              const pr = parentBtn.getBoundingClientRect();
              const pTxt = (parentBtn.innerText || parentBtn.textContent || '').replace(/\s+/g, ' ').trim();
              const childBtns = parentBtn.querySelectorAll ? parentBtn.querySelectorAll('button, [role="button"]') : [];
              if (pr.width > 80 && childBtns.length <= 1 && (/(nano banana|imagen|veo)/i.test(pTxt) || /\bx[1-4]\b/i.test(pTxt))) {
                continue;
              }
            }

            const rawText = (el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim();
            if (/(nano banana|imagen|veo)/i.test(rawText) || /\bx[1-4]\b/i.test(rawText)) continue;
            if (/^(x|×|\u2715|\u2716|\+|close|đóng|add|thêm)$/i.test(rawText)) continue;

            const ariaLabel = ((el.getAttribute('aria-label') || '') + ' ' + (el.getAttribute('title') || '')).toLowerCase();
            if (/^(close|đóng|dismiss|cancel|hủy)$/i.test(ariaLabel.trim())) continue;

            const isDis = !!(el.disabled || el.getAttribute('aria-disabled') === 'true');
            const isWhite = isWhiteBackgroundButton(el);

            if (requireWhiteOrEnabled && isDis && !isWhite) continue;

            let hasArrowForwardIcon = /^(arrow_forward|arrow_upward|arrow_right_alt|east|send|north_east|→|➔|➜)$/i.test(rawText);
            if (!hasArrowForwardIcon && el.querySelectorAll) {
              for (const ic of el.querySelectorAll('i, mat-icon, span, md-icon, google-symbol')) {
                const it = (ic.textContent || '').trim();
                if (/^(arrow_forward|arrow_upward|arrow_right_alt|east|send|north_east|→|➔|➜)$/i.test(it)) {
                  hasArrowForwardIcon = true;
                  break;
                }
              }
            }

            let score = 0;
            if (hasArrowForwardIcon) score += 500;
            if (isWhite) score += 320;
            if (!isDis) score += 100;

            if (bottomRowY !== null) {
              const dy = Math.abs(cy - bottomRowY);
              if (dy <= 28) score += 220 - dy * 3;
            }

            if (el.matches && el.matches('button, [role="button"], [type="submit"]')) score += 120;
            if (el.querySelector && el.querySelector('svg, path, i, mat-icon')) score += 60;
            score += (r.right / Math.max(1, window.innerWidth)) * 100;

            if (score > bestScore) {
              bestScore = score;
              best = el;
            }
          }
          return best;
        }

        function hasActivePercentProgress() {
          const docs = [];
          collectDocs(document, docs);
          const all = [];
          for (const d of docs) collectAllElements(d, all);
          for (const el of all) {
            if (!isVisible(el, 8, 8)) continue;
            if (el.children && el.children.length > 0) continue;
            if (el.closest && el.closest('textarea, [contenteditable], [data-slate-editor], [role="textbox"]')) continue;
            const t = (el.textContent || '').trim();
            if (/^(?:[1-9]|[1-9][0-9])%$/.test(t)) return true;
          }
          return false;
        }

        function countNewUploadedMedia(excludeSet, promptBox) {
          const docs = [];
          collectDocs(document, docs);
          const all = [];
          for (const d of docs) collectAllElements(d, all);
          let cnt = 0;
          for (const el of all) {
            if ((el.tagName || '').toUpperCase() === 'IMG') {
              if (!el.complete) continue;
              const s = el.currentSrc || el.src || '';
              if (!s || excludeSet.has(s)) continue;
              if (/(avatar|profile|logo|icon|googleusercontent\.com\/a\/)/i.test(s)) continue;
              const r = el.getBoundingClientRect();
              const nw = el.naturalWidth || r.width || 0;
              const nh = el.naturalHeight || r.height || 0;
              if (nw >= 24 && nh >= 24 && r.width >= 20 && r.height >= 20) cnt++;
            }
          }
          if (promptBox) {
            const boxRect = promptBox.getBoundingClientRect();
            let card = promptBox.parentElement;
            for (let k = 0; k < 6 && card && card !== document.body; k++) {
              const cr = card.getBoundingClientRect();
              if (cr.top < boxRect.top - 25) break;
              card = card.parentElement;
            }
            if (card && card.querySelectorAll) {
              const mediaNodes = card.querySelectorAll('img, canvas, [style*="background-image"]');
              for (const m of mediaNodes) {
                if (!isVisible(m, 24, 24)) continue;
                const mr = m.getBoundingClientRect();
                if (mr.width >= 28 && mr.width <= 160 && mr.height >= 28 && mr.height <= 160 && mr.top <= boxRect.top + 30) {
                  cnt++;
                }
              }
            }
          }
          return cnt;
        }

        function isWhiteArrowStillWaiting(promptBox) {
          const curBox = findPromptBox() || promptBox;
          if (!curBox || !isVisible(curBox, 30, 12)) return false;
          if (getBoxText(curBox).length < 10) return false;
          const btn = findGenerateArrowButton(curBox, true);
          if (!btn || !isVisible(btn, 20, 20)) return false;
          if (btn.disabled || btn.getAttribute('aria-disabled') === 'true') return false;
          const txt = (btn.innerText || btn.textContent || '').toLowerCase();
          if (/(stop|pause|dừng|hourglass|progress_activity|autorenew)/i.test(txt)) return false;
          if (!hasActivePercentProgress()) {
            return true;
          }
          return false;
        }

        function triggerFrameworkClick(targetEl, hitEl, cx, cy) {
          if (!targetEl) return false;
          window.__dmxForceTrusted = true;
          let called = false;
          try {
            const wrapTrusted = window.__dmxWrapTrustedEvent || ((e) => e);
            const chain = [];
            let cur = hitEl || targetEl;
            for (let k = 0; k < 7 && cur && cur !== document.body; k++) {
              if (!chain.includes(cur)) chain.push(cur);
              cur = cur.parentElement;
            }
            if (!chain.includes(targetEl)) chain.unshift(targetEl);
            if (targetEl.querySelectorAll) {
              for (const ch of targetEl.querySelectorAll('*')) {
                if (!chain.includes(ch)) chain.push(ch);
              }
            }

            const makeSynthEvt = (type, currentEl) => {
              const rawNative = new MouseEvent(type, {
                bubbles: true,
                cancelable: true,
                composed: true,
                view: window,
                clientX: cx,
                clientY: cy,
                button: 0,
                buttons: 1,
                detail: 1
              });
              const trustedNative = wrapTrusted(rawNative);
              return {
                type,
                nativeEvent: trustedNative,
                currentTarget: currentEl,
                target: hitEl || currentEl,
                bubbles: true,
                cancelable: true,
                defaultPrevented: false,
                isTrusted: true,
                clientX: cx,
                clientY: cy,
                pageX: cx,
                pageY: cy,
                screenX: cx,
                screenY: cy,
                button: 0,
                buttons: 1,
                detail: 1,
                pointerId: 1,
                pointerType: 'touch',
                isPrimary: true,
                preventDefault() { this.defaultPrevented = true; try { rawNative.preventDefault(); } catch (_) {} },
                stopPropagation() { try { rawNative.stopPropagation(); } catch (_) {} },
                stopImmediatePropagation() { try { rawNative.stopImmediatePropagation(); } catch (_) {} },
                persist() {},
                isDefaultPrevented() { return this.defaultPrevented; },
                isPropagationStopped() { return false; }
              };
            };

            for (const el of chain) {
              try {
                const keys = Object.keys(el);
                const propsKey = keys.find(k => k.startsWith('__reactProps$'));
                const fiberKey = keys.find(k => k.startsWith('__reactFiber$') || k.startsWith('__reactInternalInstance$'));
                const propsList = [];
                if (propsKey && el[propsKey]) propsList.push({ props: el[propsKey], node: el });
                if (fiberKey && el[fiberKey]) {
                  let f = el[fiberKey];
                  for (let depth = 0; depth < 8 && f; depth++) {
                    if (f.memoizedProps) propsList.push({ props: f.memoizedProps, node: el });
                    if (f.pendingProps && f.pendingProps !== f.memoizedProps) propsList.push({ props: f.pendingProps, node: el });
                    f = f.return;
                  }
                }

                for (const item of propsList) {
                  const props = item.props;
                  if (!props) continue;
                  if (typeof props.onPointerDown === 'function') {
                    try { props.onPointerDown(makeSynthEvt('pointerdown', item.node)); } catch (_) {}
                  }
                  if (typeof props.onMouseDown === 'function') {
                    try { props.onMouseDown(makeSynthEvt('mousedown', item.node)); } catch (_) {}
                  }
                  if (typeof props.onPointerUp === 'function') {
                    try { props.onPointerUp(makeSynthEvt('pointerup', item.node)); } catch (_) {}
                  }
                  if (typeof props.onMouseUp === 'function') {
                    try { props.onMouseUp(makeSynthEvt('mouseup', item.node)); } catch (_) {}
                  }
                  if (typeof props.onTouchEnd === 'function') {
                    try { props.onTouchEnd(makeSynthEvt('touchend', item.node)); } catch (_) {}
                  }
                  if (typeof props.onPressStart === 'function') {
                    try { props.onPressStart({ type: 'pressstart', pointerType: 'touch', target: item.node, currentTarget: item.node, clientX: cx, clientY: cy, continuePropagation() {} }); } catch (_) {}
                  }
                  if (typeof props.onPressEnd === 'function') {
                    try { props.onPressEnd({ type: 'pressend', pointerType: 'touch', target: item.node, currentTarget: item.node, clientX: cx, clientY: cy, continuePropagation() {} }); } catch (_) {}
                  }
                  if (typeof props.onPress === 'function') {
                    try {
                      props.onPress({ type: 'press', pointerType: 'touch', target: item.node, currentTarget: item.node, clientX: cx, clientY: cy, continuePropagation() {} });
                      called = true;
                    } catch (_) {}
                  }
                  if (typeof props.onClick === 'function') {
                    try {
                      props.onClick(makeSynthEvt('click', item.node));
                      called = true;
                    } catch (_) {}
                  }
                }

                for (const zk of keys.filter(k => k.includes('__zone_symbol__click') || k.includes('__zone_symbol__pointerup'))) {
                  const tasks = el[zk];
                  if (Array.isArray(tasks)) {
                    for (const t of tasks) {
                      const fn = (t && (t.callback || t.invoke || t)) || null;
                      if (typeof fn === 'function') {
                        try { fn.call(el, makeSynthEvt('click', el).nativeEvent); called = true; } catch (_) {}
                      }
                    }
                  }
                }
              } catch (_) {}
            }
          } finally {
            window.__dmxForceTrusted = false;
          }
          return called;
        }

        async function dispatchTrustedClickSequence(targetEl, hitEl, cx, cy, pointerType = 'touch') {
          window.__dmxForceTrusted = true;
          try {
            const iconEl = (targetEl && targetEl.querySelector && targetEl.querySelector('i, mat-icon, svg, span')) || hitEl || targetEl;
            const nodes = [];
            if (iconEl) nodes.push(iconEl);
            if (hitEl && !nodes.includes(hitEl)) nodes.push(hitEl);
            if (targetEl && !nodes.includes(targetEl)) nodes.push(targetEl);

            const opts = {
              bubbles: true,
              cancelable: true,
              composed: true,
              view: window,
              clientX: cx,
              clientY: cy,
              screenX: cx,
              screenY: cy,
              button: 0,
              buttons: 1,
              detail: 1
            };
            const ptrOpts = {
              ...opts,
              pointerId: 1,
              width: 10,
              height: 10,
              pressure: 0.5,
              pointerType,
              isPrimary: true
            };

            const leaf = iconEl || hitEl || targetEl;
            if (!leaf) return;

            try { leaf.dispatchEvent(new PointerEvent('pointerover', ptrOpts)); } catch (_) {}
            try { leaf.dispatchEvent(new MouseEvent('mouseover', opts)); } catch (_) {}
            try { leaf.dispatchEvent(new PointerEvent('pointerdown', ptrOpts)); } catch (_) {}

            if (pointerType === 'touch') {
              try {
                if (typeof Touch !== 'undefined' && typeof TouchEvent !== 'undefined') {
                  const touchObj = new Touch({
                    identifier: 1,
                    target: leaf,
                    clientX: cx,
                    clientY: cy,
                    pageX: cx,
                    pageY: cy,
                    screenX: cx,
                    screenY: cy,
                    radiusX: 5,
                    radiusY: 5,
                    force: 0.5
                  });
                  leaf.dispatchEvent(new TouchEvent('touchstart', {
                    bubbles: true,
                    cancelable: true,
                    composed: true,
                    view: window,
                    touches: [touchObj],
                    targetTouches: [touchObj],
                    changedTouches: [touchObj]
                  }));
                }
              } catch (_) {}
            }

            try { leaf.dispatchEvent(new MouseEvent('mousedown', opts)); } catch (_) {}
            await sleep(45);

            if (pointerType === 'touch') {
              try {
                if (typeof Touch !== 'undefined' && typeof TouchEvent !== 'undefined') {
                  const touchObj = new Touch({
                    identifier: 1,
                    target: leaf,
                    clientX: cx,
                    clientY: cy,
                    pageX: cx,
                    pageY: cy,
                    screenX: cx,
                    screenY: cy,
                    radiusX: 5,
                    radiusY: 5,
                    force: 0.0
                  });
                  leaf.dispatchEvent(new TouchEvent('touchend', {
                    bubbles: true,
                    cancelable: true,
                    composed: true,
                    view: window,
                    touches: [],
                    targetTouches: [],
                    changedTouches: [touchObj]
                  }));
                }
              } catch (_) {}
            }

            try { leaf.dispatchEvent(new PointerEvent('pointerup', { ...ptrOpts, buttons: 0, pressure: 0 })); } catch (_) {}
            try { leaf.dispatchEvent(new MouseEvent('mouseup', { ...opts, buttons: 0 })); } catch (_) {}
            try { leaf.dispatchEvent(new MouseEvent('click', { ...opts, buttons: 0 })); } catch (_) {}
            for (const n of nodes) {
              try { if (typeof n.click === 'function') n.click(); } catch (_) {}
            }
          } finally {
            window.__dmxForceTrusted = false;
          }
        }

        function checkGenerationStarted(arrowBtn, promptBox) {
          if (hasActivePercentProgress()) return true;
          if (isWhiteArrowStillWaiting(promptBox)) return false;
          if (!arrowBtn || !arrowBtn.isConnected || !isVisible(arrowBtn, 16, 16)) return true;
          if (arrowBtn.disabled || arrowBtn.getAttribute('aria-disabled') === 'true') return true;
          if (!isWhiteBackgroundButton(arrowBtn)) return true;
          const curBox = (promptBox && promptBox.isConnected) ? promptBox : findPromptBox();
          if (!curBox || !isVisible(curBox, 24, 12) || getBoxText(curBox).length === 0) return true;
          return false;
        }

        async function clickArrowButtonAndVerify(arrowBtn, promptBox) {
          if (!arrowBtn) return false;
          const r = arrowBtn.getBoundingClientRect();
          const cx = r.left + r.width / 2;
          const cy = r.top + r.height / 2;
          const hitEl = document.elementFromPoint(cx, cy) || arrowBtn;
          const primaryBtn = (hitEl.closest && hitEl.closest('button, [role="button"], [type="submit"]'))
            || (arrowBtn.closest && arrowBtn.closest('button, [role="button"], [type="submit"]'))
            || arrowBtn;

          await dispatchTrustedClickSequence(primaryBtn, hitEl, cx, cy, 'touch');
          await sleep(650);
          if (checkGenerationStarted(primaryBtn, promptBox)) return true;

          triggerFrameworkClick(primaryBtn, hitEl, cx, cy);
          await sleep(650);
          if (checkGenerationStarted(primaryBtn, promptBox)) return true;

          window.__dmxForceTrusted = true;
          try {
            const frm = primaryBtn.closest && primaryBtn.closest('form');
            if (frm) {
              try {
                if (frm.requestSubmit) frm.requestSubmit(primaryBtn);
                else frm.dispatchEvent(new Event('submit', { bubbles: true, cancelable: true }));
              } catch (_) {}
            }
          } finally {
            window.__dmxForceTrusted = false;
          }
          await dispatchTrustedClickSequence(primaryBtn, hitEl, cx, cy, 'mouse');
          await sleep(600);
          if (checkGenerationStarted(primaryBtn, promptBox)) return true;

          window.__dmxForceTrusted = true;
          try {
            primaryBtn.focus();
            for (const k of [{ key: 'Enter', code: 'Enter', kc: 13 }, { key: ' ', code: 'Space', kc: 32 }]) {
              primaryBtn.dispatchEvent(new KeyboardEvent('keydown', { key: k.key, code: k.code, keyCode: k.kc, which: k.kc, bubbles: true, cancelable: true }));
              primaryBtn.dispatchEvent(new KeyboardEvent('keypress', { key: k.key, code: k.code, keyCode: k.kc, which: k.kc, bubbles: true, cancelable: true }));
              primaryBtn.dispatchEvent(new KeyboardEvent('keyup', { key: k.key, code: k.code, keyCode: k.kc, which: k.kc, bubbles: true, cancelable: true }));
            }
            if (promptBox) {
              promptBox.focus();
              promptBox.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true, cancelable: true }));
              promptBox.dispatchEvent(new KeyboardEvent('keypress', { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true, cancelable: true }));
              promptBox.dispatchEvent(new KeyboardEvent('keyup', { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true, cancelable: true }));
            }
          } catch (_) {
          } finally {
            window.__dmxForceTrusted = false;
          }
          await sleep(600);
          return checkGenerationStarted(primaryBtn, promptBox);
        }

        function hasUploadSpinnerOrBusy(promptBox) {
          const docs = [];
          collectDocs(document, docs);
          const all = [];
          for (const d of docs) collectAllElements(d, all);
          const boxRect = promptBox ? promptBox.getBoundingClientRect() : null;
          for (const el of all) {
            if (!isVisible(el, 8, 8)) continue;
            const r = el.getBoundingClientRect();
            if (boxRect && r.top < boxRect.top - 120) continue;
            const tag = (el.tagName || '').toUpperCase();
            const role = (el.getAttribute && el.getAttribute('role')) || '';
            const cls = (typeof el.className === 'string' ? el.className : '').toLowerCase();
            if (tag === 'MAT-PROGRESS-SPINNER' || tag === 'MAT-SPINNER' || role === 'progressbar' || el.getAttribute('aria-busy') === 'true' || cls.includes('progress-spinner') || cls.includes('loading-spinner')) {
              return true;
            }
          }
          return false;
        }

        // Khóa bắt ảnh trong suốt quá trình chuẩn bị, điền prompt và upload ảnh mẫu
        window.__dmxUploadingSample = true;
        window.__dmxInterceptingDownload = false;
        window.__dmxDownloadWindowUntil = 0;
        window.__dmxHighResDataUrl = '';
        window.__dmxHighResWidth = 0;
        window.__dmxCapturedSignedUrls = [];

        const createdNewProject = await clickNewProjectIfNeeded();
        const cfgRes = await applyFlowSettings(targetAspect, targetModel);
        let box = findPromptBox();

        let promptOk = false;
        if (box && promptText) {
          promptOk = await fillPromptBox(box, promptText);
          await sleep(250);
        }

        let imgStatus = 'NO_IMAGE';
        if (imageBase64) {
          const beforeUploadSrcs = new Set(snapshotImageSrcs());
          for (const s of beforeUploadSrcs) window.__dmxBaselineSrcs.add(s);

          imgStatus = await attachSampleImage(imageBase64, box);

          // Chờ ảnh mẫu upload hoàn tất lên máy chủ Google Flow:
          // Khi ảnh đang upload, nút mũi tên (→) sẽ bị khóa/nền đen hoặc có vòng xoay tiến trình.
          // Chỉ khi ảnh đã xuất hiện VÀ không còn spinner VÀ nút (→) đã sáng trắng/mở khóa ổn định mới kết thúc chờ upload.
          let readyWhiteTicks = 0;
          let mediaSeenTicks = 0;
          for (let i = 0; i < 90; i++) {
            await sleep(320);
            box = findPromptBox() || box;
            const curSrcs = snapshotImageSrcs();
            for (const s of curSrcs) window.__dmxBaselineSrcs.add(s);

            if (hasActivePercentProgress() || hasUploadSpinnerOrBusy(box)) {
              readyWhiteTicks = 0;
              continue;
            }

            const newMediaCount = countNewUploadedMedia(beforeUploadSrcs, box);
            if (newMediaCount > 0) {
              mediaSeenTicks += 1;
            }

            const arrowCandidate = findGenerateArrowButton(box, false);
            const arrowWhiteAndEnabled = !!(
              arrowCandidate &&
              isWhiteBackgroundButton(arrowCandidate) &&
              !arrowCandidate.disabled &&
              arrowCandidate.getAttribute('aria-disabled') !== 'true'
            );

            if (newMediaCount > 0 && arrowWhiteAndEnabled && i >= 5) {
              readyWhiteTicks += 1;
              if (readyWhiteTicks >= 4) {
                break;
              }
            } else if (mediaSeenTicks >= 14 && arrowWhiteAndEnabled) {
              break;
            }
          }
          await sleep(500);
        } else {
          await sleep(300);
        }

        box = findPromptBox() || box;
        if (box && promptText) {
          const curTxt = getBoxText(box);
          if (!curTxt || !curTxt.includes(promptText.slice(0, 15))) {
            promptOk = await fillPromptBox(box, promptText);
          } else {
            promptOk = true;
            await nudgePromptBox(box);
          }
          await sleep(320);
        }

        // Chụp lại toàn bộ URL ảnh hiện có (bao gồm cả URL ảnh mẫu vừa upload xong) để loại trừ tuyệt đối khi lấy ảnh kết quả
        const existingSrcs = snapshotImageSrcs();
        for (const s of existingSrcs) window.__dmxBaselineSrcs.add(s);

        let clickedGenerate = false;
        let arrowInfo = 'NONE';
        if (promptOk || (box && getBoxText(box).length > 0)) {
          for (let i = 0; i < 32; i++) {
            if (hasActivePercentProgress()) {
              clickedGenerate = true;
              break;
            }
            box = findPromptBox() || box;
            if (box && promptText && getBoxText(box).length < 10) {
              if (i > 0 && arrowInfo !== 'NONE') {
                clickedGenerate = true;
                break;
              }
              await fillPromptBox(box, promptText);
              await sleep(250);
            }

            const arrowBtn = findGenerateArrowButton(box, true) || (i >= 5 ? findGenerateArrowButton(box, false) : null);
            if (arrowBtn) {
              const r = arrowBtn.getBoundingClientRect();
              const rgb = getBackgroundRGB(arrowBtn);
              arrowInfo = `${arrowBtn.tagName}(${Math.round(r.left)},${Math.round(r.top)},${Math.round(r.width)}x${Math.round(r.height)},rgb=${rgb.r}/${rgb.g}/${rgb.b})`;
              const isWhite = isWhiteBackgroundButton(arrowBtn);
              const isDis = !!(arrowBtn.disabled || arrowBtn.getAttribute('aria-disabled') === 'true');

              if ((!isWhite || isDis) && i < 10) {
                await nudgePromptBox(box);
                await sleep(380);
                continue;
              }

              const started = await clickArrowButtonAndVerify(arrowBtn, box);
              if (started) {
                clickedGenerate = true;
                break;
              }
              await nudgePromptBox(box);
            } else if (i === 2 || i === 6) {
              if (box) {
                try { box.click(); box.focus(); } catch (_) {}
              }
            }
            await sleep(380);
          }
        }

        window.__dmxGenerationStartTime = Date.now();
        window.__dmxSawGenerationProgress = false;
        window.__dmxUploadingSample = false;

        return JSON.stringify({
          promptOk,
          imgStatus,
          aspectOk: cfgRes.aspectOk,
          modelOk: cfgRes.modelOk,
          clickedGenerate,
          arrowInfo,
          existingSrcs,
          foundBox: !!box
        });
        """#

        webViewFlow.callAsyncJavaScript(asyncJS, arguments: args, in: nil, in: .page) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.dangBomPromptFlow = false
                switch result {
                case .success(let val):
                    let raw = (val as? String) ?? ""
                    guard let d = raw.data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else {
                        if !tuDong {
                            self.hienToastFlow("Đã copy prompt — chạm ô nhập trên Flow rồi bấm Dán.", mauNen: UIColor.systemOrange.withAlphaComponent(0.92))
                        }
                        return
                    }
                    let promptOk = (obj["promptOk"] as? Bool) ?? false
                    let imgStatus = (obj["imgStatus"] as? String) ?? "NO_IMAGE"
                    let aspectOk = (obj["aspectOk"] as? Bool) ?? false
                    let modelOk = (obj["modelOk"] as? Bool) ?? false
                    let daGanAnh = imgStatus.hasPrefix("ATTACHED_")
                    let moTaCauHinh = (aspectOk || modelOk) ? " (\(tt.modelFlow) · \(tt.tyLeAnh))" : ""

                    let clickedGenerate = (obj["clickedGenerate"] as? Bool) ?? false
                    let existingSrcs = (obj["existingSrcs"] as? [String]) ?? []
                    let foundBox = (obj["foundBox"] as? Bool) ?? false

                    if clickedGenerate {
                        self.soLanThuLaiTimOFlow = 0
                        self.hienToastFlow("Đã bấm tạo ảnh (→)\(moTaCauHinh) — đang chờ ảnh xong để tự tải bản 1K về app...", mauNen: BangMauBCTD.xanhChuDao.withAlphaComponent(0.92), giuLau: 5.0)
                        if self.dangChayFlowNen {
                            if self.cheDoVideoFlowNen {
                                self.nhanTrangThai.text = "🎬 [Video nền 3/4] Google Flow đang dựng video (1–3 phút) — bạn có thể tắt màn hình, app tự tải MP4 về..."
                            } else {
                                self.nhanTrangThai.text = "🌊 [Chạy nền 3/4] Google Flow đang vẽ ảnh\(moTaCauHinh) — bạn có thể tắt màn hình, app tự lấy bản 1K về..."
                            }
                            self.nhanTrangThai.textColor = BangMauBCTD.xanhChuDao
                        }
                        self.batDauChoVaTuLayAnhFlow(cacSrcCu: existingSrcs)
                    } else if promptOk {
                        self.soLanThuLaiTimOFlow = 0
                        self.hienToastFlow("Đã điền xong\(moTaCauHinh) — đang tự kích hoạt tạo và chờ kết quả...", mauNen: BangMauBCTD.xanhLaDam.withAlphaComponent(0.92), giuLau: 4.5)
                        if self.dangChayFlowNen {
                            if self.cheDoVideoFlowNen {
                                self.nhanTrangThai.text = "🎬 [Video nền 3/4] Đã điền prompt video — đang kích hoạt dựng video & chờ tải MP4..."
                            } else {
                                self.nhanTrangThai.text = "🌊 [Chạy nền 3/4] Đã điền prompt\(moTaCauHinh) — đang kích hoạt vẽ ảnh & chờ lấy bản 1K..."
                            }
                            self.nhanTrangThai.textColor = BangMauBCTD.xanhChuDao
                        }
                        self.batDauChoVaTuLayAnhFlow(cacSrcCu: existingSrcs)
                    } else if self.dangChayFlowNen && !foundBox && self.soLanThuLaiTimOFlow < 2 {
                        self.soLanThuLaiTimOFlow += 1
                        self.nhanTrangThai.text = "🌊 [Chạy nền 2/4] Đang đợi giao diện Google Flow sẵn sàng (thử lại \(self.soLanThuLaiTimOFlow)/2)..."
                        self.nhanTrangThai.textColor = BangMauBCTD.xanhChuDao
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                            guard let self, self.dangChayFlowNen else { return }
                            self.bomPromptVaoWebViewFlow(prompt, tuDong: true, tuTaoDuAnMoi: tuTaoDuAnMoi)
                        }
                    } else if self.dangChayFlowNen {
                        self.ketThucFlowNenDoLoi("Chưa thấy ô nhập trên Google Flow (có thể cần đăng nhập Google). Bấm tab 🌊 Google Flow ở trên để kiểm tra.")
                    } else if daGanAnh {
                        self.hienToastFlow("Đã gửi ảnh mẫu — chạm ô nhập rồi bấm Dán prompt.", mauNen: UIColor.systemOrange.withAlphaComponent(0.92))
                    } else if !tuDong {
                        self.hienToastFlow("Chưa thấy ô nhập Flow (đã copy sẵn prompt để Dán).", mauNen: UIColor.systemOrange.withAlphaComponent(0.92))
                    }
                case .failure(_):
                    if self.dangChayFlowNen && self.soLanThuLaiTimOFlow < 2 {
                        self.soLanThuLaiTimOFlow += 1
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                            guard let self, self.dangChayFlowNen else { return }
                            self.bomPromptVaoWebViewFlow(prompt, tuDong: true, tuTaoDuAnMoi: tuTaoDuAnMoi)
                        }
                    } else if self.dangChayFlowNen {
                        self.ketThucFlowNenDoLoi("Không kết nối được phiên Google Flow chạy nền — hãy kiểm tra mạng hoặc mở tab 🌊 Google Flow.")
                    } else if !tuDong {
                        self.hienToastFlow("Đã copy sẵn prompt — chạm ô nhập trên Flow rồi bấm Dán.", mauNen: UIColor.systemOrange.withAlphaComponent(0.92))
                    }
                }
            }
        }
    }

    func batDauChoVaTuLayAnhFlow(cacSrcCu: [String]) {
        maPhienChoAnhFlow += 1
        let phienHienTai = maPhienChoAnhFlow
        vongQuayFlow.startAnimating()
        let laVideo = cheDoVideoFlowNen
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            if laVideo {
                self?.kiemTraVideoMoiTuFlow(phien: phienHienTai, cacSrcCu: cacSrcCu, lanThu: 0)
            } else {
                self?.kiemTraAnhMoiTuFlow(phien: phienHienTai, cacSrcCu: cacSrcCu, lanThu: 0)
            }
        }
    }

    func kiemTraVideoMoiTuFlow(phien: Int, cacSrcCu: [String], lanThu: Int) {
        guard phien == maPhienChoAnhFlow else { return }
        guard lanThu < 140 else {
            vongQuayFlow.stopAnimating()
            if dangChayFlowNen {
                ketThucFlowNenDoLoi("Google Flow dựng video quá lâu — bạn có thể bấm tab 🌊 Google Flow để kiểm tra tiến trình.")
            }
            return
        }

        let pollVideoJS = #"""
        function collectAllElements(root, out) {
          if (!root) return;
          const all = root.querySelectorAll ? root.querySelectorAll('*') : [];
          for (const el of all) {
            out.push(el);
            if (el.shadowRoot) collectAllElements(el.shadowRoot, out);
          }
        }
        function isVisible(el, minW = 12, minH = 12) {
          if (!el || !el.isConnected) return false;
          const st = window.getComputedStyle(el);
          if (!st || st.display === 'none' || st.visibility === 'hidden' || parseFloat(st.opacity) === 0) return false;
          const r = el.getBoundingClientRect();
          return r.width >= minW && r.height >= minH;
        }
        const all = [];
        collectAllElements(document, all);
        for (const el of all) {
          if (el.children && el.children.length > 0) continue;
          if (el.closest && el.closest('textarea, [contenteditable], [data-slate-editor], [role="textbox"]')) continue;
          if (!isVisible(el, 8, 8)) continue;
          const t = (el.textContent || '').trim();
          if (/^(?:[1-9]|[1-9][0-9])%$/.test(t)) {
            window.__dmxSawGenerationProgress = true;
            return "WAITING";
          }
        }
        const elapsed = Date.now() - (window.__dmxGenerationStartTime || 0);
        if (!window.__dmxSawGenerationProgress && elapsed < 6000) {
          return "WAITING";
        }

        const oldSet = new Set(oldSrcs || []);
        for (const el of all) {
          if ((el.tagName || '').toUpperCase() !== 'VIDEO') continue;
          const src = el.currentSrc || el.src || (el.querySelector && el.querySelector('source')?.src) || '';
          if (!src || oldSet.has(src)) continue;
          if (src.startsWith('http://') || src.startsWith('https://')) {
            return 'VIDEO_URL:' + src;
          }
          if (src.startsWith('blob:')) {
            return (async () => {
              try {
                const r = await fetch(src);
                const b = await r.blob();
                if (!b || b.size < 20000) return 'WAITING';
                return await new Promise((resolve) => {
                  const fr = new FileReader();
                  fr.onloadend = () => resolve(typeof fr.result === 'string' ? 'VIDEO_DATA:' + fr.result : 'WAITING');
                  fr.onerror = () => resolve('WAITING');
                  fr.readAsDataURL(b);
                });
              } catch (_) { return 'WAITING'; }
            })();
          }
        }

        if (Array.isArray(window.__dmxCapturedVideoUrls) && window.__dmxCapturedVideoUrls.length > 0) {
          const latest = window.__dmxCapturedVideoUrls[window.__dmxCapturedVideoUrls.length - 1];
          if (latest && !oldSet.has(latest)) {
            return 'VIDEO_URL:' + latest;
          }
        }
        return "WAITING";
        """#

        webViewFlow.callAsyncJavaScript(pollVideoJS, arguments: ["oldSrcs": cacSrcCu], in: nil, in: .page) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, phien == self.maPhienChoAnhFlow else { return }
                if case .success(let val) = result, let str = val as? String {
                    if str.hasPrefix("VIDEO_URL:") {
                        let urlStr = String(str.dropFirst("VIDEO_URL:".count))
                        if let url = URL(string: urlStr) {
                            self.nhanTrangThai.text = "🎬 [Video nền 4/4] Video đã dựng xong — đang tải file MP4 về ứng dụng..."
                            self.nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
                            self.taiVideoTrucTiepTuURLFlow(url)
                            return
                        }
                    } else if str.hasPrefix("VIDEO_DATA:") {
                        let dataUrl = String(str.dropFirst("VIDEO_DATA:".count))
                        if let comma = dataUrl.firstIndex(of: ","),
                           let data = Data(base64Encoded: String(dataUrl[dataUrl.index(after: comma)...])) {
                            self.luuVaHienThiVideoTuFlow(data)
                            return
                        }
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                    self?.kiemTraVideoMoiTuFlow(phien: phien, cacSrcCu: cacSrcCu, lanThu: lanThu + 1)
                }
            }
        }
    }

    func taiVideoTrucTiepTuURLFlow(_ url: URL) {
        let host = (url.host ?? "").lowercased()
        let laHostGoogleHopLe = url.scheme?.lowercased() == "https" && (
            host == "labs.google" || host.hasSuffix(".labs.google") ||
            host == "google.com" || host.hasSuffix(".google.com") ||
            host.hasSuffix(".googleusercontent.com") ||
            host.hasSuffix(".googleapis.com") ||
            host.hasSuffix(".gstatic.com")
        )
        guard laHostGoogleHopLe else { return }
        webViewFlow.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
            let config = URLSessionConfiguration.ephemeral
            let storage = HTTPCookieStorage()
            for c in cookies { storage.setCookie(c) }
            config.httpCookieStorage = storage
            var req = URLRequest(url: url, timeoutInterval: 90)
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
            let session = URLSession(configuration: config)
            session.dataTask(with: req) { [weak self] data, _, err in
                DispatchQueue.main.async {
                    guard let self else { return }
                    guard let data, data.count > 10000 else {
                        if self.dangChayFlowNen {
                            self.ketThucFlowNenDoLoi("Không tải được file video từ Google Flow: \(err?.localizedDescription ?? "Dữ liệu trống")")
                        }
                        return
                    }
                    self.luuVaHienThiVideoTuFlow(data)
                }
            }.resume()
        }
    }

    func luuVaHienThiVideoTuFlow(_ data: Data) {
        let vuaHoanTatFlowNen = dangChayFlowNen
        maPhienChoAnhFlow += 1
        dangChayFlowNen = false
        cheDoVideoFlowNen = false
        vongQuayFlow.stopAnimating()
        capNhatTrangThaiNutChayNen()

        let destURL = KhoPhienTruyenThong.dungChung.tepVideoKetQua
        do {
            try data.write(to: destURL, options: .atomic)
            videoKetQuaURL = destURL
            capNhatGiaoDienVideoKetQua(url: destURL)
            dongBoXemTruocDangBaiFB()
            if thanhChuyenCheDo.selectedSegmentIndex == 1 {
                thanhChuyenCheDo.selectedSegmentIndex = 0
                doiCheDoTab()
            }
            if !dangVietBaiNen {
                vongQuay.stopAnimating()
            }
            let mb = String(format: "%.1f", Double(data.count) / (1024.0 * 1024.0))
            nhanTrangThai.text = "✅ Đã nhận Video MP4 (\(mb) MB) từ Google Flow & tự lưu phiên làm việc!"
            nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
            luuPhienLamViec(ngayLapTuc: true)
            if vuaHoanTatFlowNen {
                kiemTraKetThucGiuNen(
                    tieuDeThongBao: "🎬 Đã tạo xong Video Truyền thông",
                    noiDungThongBao: "Video MP4 (\(mb) MB) từ Google Flow đã tải xong về ứng dụng."
                )
            }
            if UIApplication.shared.applicationState == .active {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    let rect = self.theVideoKetQua.convert(self.theVideoKetQua.bounds, to: self.cuon)
                    self.cuon.scrollRectToVisible(rect, animated: true)
                }
            }
        } catch {
            ketThucFlowNenDoLoi("Không lưu được file video: \(error.localizedDescription)")
        }
    }

    func capNhatGiaoDienVideoKetQua(url: URL?) {
        guard let url, FileManager.default.fileExists(atPath: url.path) else {
            theVideoKetQua.isHidden = true
            anhThuNhoVideoView.image = nil
            return
        }
        theVideoKetQua.isHidden = false
        DispatchQueue.global(qos: .userInitiated).async {
            let asset = AVURLAsset(url: url)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            let thumb: UIImage?
            if let cg = try? gen.copyCGImage(at: CMTime(seconds: 0.3, preferredTimescale: 600), actualTime: nil) {
                thumb = UIImage(cgImage: cg)
            } else {
                thumb = nil
            }
            DispatchQueue.main.async { [weak self] in
                self?.anhThuNhoVideoView.image = thumb
            }
        }
    }

    func kiemTraAnhMoiTuFlow(phien: Int, cacSrcCu: [String], lanThu: Int) {
        guard phien == maPhienChoAnhFlow else { return }
        guard lanThu < 72 else {
            vongQuayFlow.stopAnimating()
            hienToastFlow("Chờ ảnh hơi lâu — khi thấy ảnh vẽ xong bạn bấm nút 📥 Lấy ảnh nhé.", mauNen: UIColor.systemOrange.withAlphaComponent(0.92), giuLau: 4.0)
            if dangChayFlowNen {
                ketThucFlowNenDoLoi("Google Flow vẽ ảnh quá 3 phút — bạn có thể bấm tab 🌊 Google Flow để kiểm tra hoặc lấy ảnh thủ công.")
            }
            return
        }

        let pollJS = #"""
        function collectAllElements(root, out) {
          if (!root) return;
          const all = root.querySelectorAll ? root.querySelectorAll('*') : [];
          for (const el of all) {
            out.push(el);
            if (el.shadowRoot) collectAllElements(el.shadowRoot, out);
          }
        }

        function collectImgs(root, out) {
          if (!root) return;
          const imgs = root.querySelectorAll ? root.querySelectorAll('img') : [];
          for (const el of imgs) out.push(el);
          const all = root.querySelectorAll ? root.querySelectorAll('*') : [];
          for (const el of all) { if (el.shadowRoot) collectImgs(el.shadowRoot, out); }
        }

        function isVisible(el, minW = 16, minH = 12) {
          if (!el || !el.isConnected) return false;
          const st = window.getComputedStyle(el);
          if (!st || st.display === 'none' || st.visibility === 'hidden' || parseFloat(st.opacity) === 0) return false;
          const r = el.getBoundingClientRect();
          return r.width >= minW && r.height >= minH;
        }

        function getBackgroundRGB(el) {
          let cur = el;
          for (let k = 0; k < 4 && cur && cur !== document.body; k++) {
            try {
              const bg = window.getComputedStyle(cur).backgroundColor || '';
              const m = bg.match(/rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)(?:\s*,\s*([0-9.]+))?\s*\)/i);
              if (m) {
                const r = parseInt(m[1], 10), g = parseInt(m[2], 10), b = parseInt(m[3], 10);
                const a = m[4] !== undefined ? parseFloat(m[4]) : 1.0;
                if (a >= 0.35 && (r + g + b) > 30) return { r, g, b, sum: r + g + b };
              }
            } catch (_) {}
            cur = cur.parentElement;
          }
          return { r: 0, g: 0, b: 0, sum: 0 };
        }

        function isWhiteBackgroundButton(el) {
          const rgb = getBackgroundRGB(el);
          return rgb.r >= 135 && rgb.g >= 135 && rgb.b >= 135 && rgb.sum >= 420;
        }

        function hasStandalonePercentBadge() {
          const all = [];
          collectAllElements(document, all);
          for (const el of all) {
            if (el.children && el.children.length > 0) continue;
            if (el.closest && el.closest('textarea, [contenteditable], [data-slate-editor], [role="textbox"]')) continue;
            if (!isVisible(el, 8, 8)) continue;
            const t = (el.textContent || '').trim();
            if (/^(?:[1-9]|[1-9][0-9])%$/.test(t)) return true;
          }
          return false;
        }
        if (window.__dmxUploadingSample) {
          return "WAITING";
        }
        const elapsedSinceGen = Date.now() - (window.__dmxGenerationStartTime || 0);
        if (elapsedSinceGen < 75000 && hasStandalonePercentBadge()) {
          window.__dmxSawGenerationProgress = true;
          return "WAITING";
        }

        // Không nhận kết quả giả nếu mới bấm nút tạo chưa đầy 4.5 giây và chưa từng thấy badge % tiến trình
        if (!window.__dmxSawGenerationProgress && elapsedSinceGen < 4500) {
          return "WAITING";
        }

        function tryClickPendingArrowIfStillOpen() {
          const all = [];
          collectAllElements(document, all);
          let activeBox = null;
          for (const ed of all) {
            const tag = (ed.tagName || '').toUpperCase();
            const isEd = (ed.hasAttribute && ed.hasAttribute('data-slate-editor')) || tag === 'TEXTAREA' || ed.isContentEditable || (ed.getAttribute && ed.getAttribute('role') === 'textbox');
            if (!isEd || !isVisible(ed, 100, 20)) continue;
            const txt = (ed.value || ed.innerText || ed.textContent || '').trim();
            if (txt.length >= 15) { activeBox = ed; break; }
          }
          if (!activeBox) return false;
          const boxRect = activeBox.getBoundingClientRect();

          let best = null;
          let bestScore = -1;
          for (const rawEl of all) {
            if (!isVisible(rawEl, 14, 14)) continue;
            const el = (rawEl.closest && rawEl.closest('button, [role="button"], [type="submit"]')) || rawEl;
            if (!isVisible(el, 20, 20)) continue;
            const r = el.getBoundingClientRect();
            if (r.width < 20 || r.width > 80 || r.height < 20 || r.height > 80) continue;
            if (Math.abs(r.width - r.height) > 24) continue;
            const cx = r.left + r.width / 2, cy = r.top + r.height / 2;
            if (cx < window.innerWidth * 0.65) continue;
            if (cy < window.innerHeight * 0.45) continue;
            if (cy < boxRect.top + 28) continue;

            const rawText = (el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim();
            if (/(nano banana|imagen|veo)/i.test(rawText) || /\bx[1-4]\b/i.test(rawText)) continue;
            if (/^(x|×|\u2715|\u2716|\+|close|đóng|add|thêm)$/i.test(rawText)) continue;

            const isWhite = isWhiteBackgroundButton(el);
            const isDis = !!(el.disabled || el.getAttribute('aria-disabled') === 'true');
            if (isDis && !isWhite) continue;

            let hasArrowIcon = /^(arrow_forward|arrow_upward|arrow_right_alt|east|send|north_east|→|➔|➜)$/i.test(rawText);
            if (!hasArrowIcon && el.querySelectorAll) {
              for (const ic of el.querySelectorAll('i, mat-icon, span, md-icon, google-symbol')) {
                if (/^(arrow_forward|arrow_upward|arrow_right_alt|east|send|north_east|→|➔|➜)$/i.test((ic.textContent || '').trim())) {
                  hasArrowIcon = true;
                  break;
                }
              }
            }

            let score = (r.right / Math.max(1, window.innerWidth)) * 100;
            if (hasArrowIcon) score += 500;
            if (isWhite) score += 320;
            if (el.matches && el.matches('button, [role="button"], [type="submit"]')) score += 120;
            if (score > bestScore) { bestScore = score; best = el; }
          }
          if (!best) return false;

          window.__dmxForceTrusted = true;
          try {
            const ar = best.getBoundingClientRect();
            const cx = ar.left + ar.width / 2, cy = ar.top + ar.height / 2;
            const hitEl = document.elementFromPoint(cx, cy) || best;
            const iconEl = (best.querySelector && best.querySelector('i, mat-icon, svg, span')) || hitEl;
            const opts = { bubbles: true, cancelable: true, composed: true, view: window, clientX: cx, clientY: cy, button: 0, buttons: 1 };
            try { iconEl.dispatchEvent(new PointerEvent('pointerdown', { ...opts, pointerId: 1, pointerType: 'touch', isPrimary: true })); } catch (_) {}
            try { iconEl.dispatchEvent(new MouseEvent('mousedown', opts)); } catch (_) {}
            try { iconEl.dispatchEvent(new PointerEvent('pointerup', { ...opts, buttons: 0, pointerId: 1, pointerType: 'touch', isPrimary: true })); } catch (_) {}
            try { iconEl.dispatchEvent(new MouseEvent('mouseup', { ...opts, buttons: 0 })); } catch (_) {}
            try { iconEl.click(); } catch (_) {}
            try { best.click(); } catch (_) {}
            try {
              const wrapTrusted = window.__dmxWrapTrustedEvent || ((e) => e);
              const keys = Object.keys(best);
              const propsKey = keys.find(k => k.startsWith('__reactProps$'));
              if (propsKey && best[propsKey] && typeof best[propsKey].onClick === 'function') {
                best[propsKey].onClick({
                  type: 'click',
                  nativeEvent: wrapTrusted(new MouseEvent('click', opts)),
                  currentTarget: best,
                  target: iconEl,
                  bubbles: true,
                  cancelable: true,
                  isTrusted: true,
                  clientX: cx,
                  clientY: cy,
                  button: 0,
                  preventDefault() {},
                  stopPropagation() {},
                  stopImmediatePropagation() {},
                  persist() {},
                  isDefaultPrevented() { return false; },
                  isPropagationStopped() { return false; }
                });
              }
            } catch (_) {}
          } finally {
            window.__dmxForceTrusted = false;
          }
          return true;
        }

        function isSampleUploadCard(imgEl) {
          if (!imgEl) return true;
          const src = imgEl.currentSrc || imgEl.src || '';
          if (src && ((window.__dmxBaselineSrcs && window.__dmxBaselineSrcs.has(src)) || (window.__dmxSampleBlobUrls && window.__dmxSampleBlobUrls.has(src)))) {
            return true;
          }
          const r = imgEl.getBoundingClientRect();
          if (r.width < 80 || r.height < 60) return true;
          let p = imgEl;
          for (let k = 0; k < 5 && p && p !== document.body; k++) {
            const pr = p.getBoundingClientRect();
            // Chỉ kiểm tra trong phạm vi thẻ ảnh hoặc ô nhập prompt (< 420px), tuyệt đối không duyệt lên container toàn trang
            if (pr.height > 420) break;
            const t = (p.innerText || p.textContent || '').toLowerCase();
            if (t.includes('san-pham-dmx')) return true;
            if (pr.height < 360 && p.querySelector && p.querySelector('[data-slate-editor="true"], textarea')) {
              return true;
            }
            p = p.parentElement;
          }
          return false;
        }

        const oldSet = new Set(oldSrcs || []);
        const imgs = [];
        collectImgs(document, imgs);
        let newest = null;
        let bestArea = 0;

        for (const el of imgs) {
          if (!el.complete) continue;
          const r = el.getBoundingClientRect();
          if (r.width < 80 || r.height < 60 || Math.max(r.width, r.height) < 100) continue;
          const src = el.currentSrc || el.src || '';
          if (!src || oldSet.has(src)) continue;
          if (/^data:image\/svg/i.test(src)) continue;
          if (/(avatar|profile|logo|icon|googleusercontent\.com\/a\/)/i.test(src)) continue;
          if (isSampleUploadCard(el)) continue;
          const nw = el.naturalWidth || r.width || 0;
          const nh = el.naturalHeight || r.height || 0;
          if (Math.max(nw, nh) < 300 || Math.min(nw, nh) < 180) continue;
          const area = nw * nh;
          if (area >= bestArea) {
            bestArea = area;
            newest = el;
          }
        }

        if (!newest) {
          tryClickPendingArrowIfStillOpen();
          return "WAITING";
        }

        return "READY_FOR_1K";
        """#

        webViewFlow.callAsyncJavaScript(pollJS, arguments: ["oldSrcs": cacSrcCu], in: nil, in: .page) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, phien == self.maPhienChoAnhFlow else { return }
                if case .success(let value) = result,
                   let str = value as? String,
                   str == "READY_FOR_1K" {
                    // Khi phát hiện ảnh mới đã tạo xong trên Flow -> gọi quy trình lấy bản 1K (1024px+) qua URL gốc hoặc menu Tải nội dung 1K
                    self.hienToastFlow("Ảnh đã vẽ xong — đang tự tải bản 1K (1024px+) về mục 4...", mauNen: BangMauBCTD.xanhLaDam.withAlphaComponent(0.92), giuLau: 4.0)
                    if self.dangChayFlowNen {
                        self.nhanTrangThai.text = "🌊 [Chạy nền 4/4] Ảnh đã vẽ xong — đang tự tải bản gốc 1K/2K về ứng dụng..."
                        self.nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
                    }
                    self.thucThiLayAnh1KTuFlow(cacSrcCu: cacSrcCu, tuDong: true, phien: phien, lanThu: lanThu)
                    return
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                    self?.kiemTraAnhMoiTuFlow(phien: phien, cacSrcCu: cacSrcCu, lanThu: lanThu + 1)
                }
            }
        }
    }

    // MARK: - WKNavigationDelegate & WKUIDelegate cho Google Flow

    func taiAnhTrucTiepTuURLFlow(_ url: URL) {
        webViewFlow.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
            let config = URLSessionConfiguration.ephemeral
            let storage = HTTPCookieStorage()
            for c in cookies { storage.setCookie(c) }
            config.httpCookieStorage = storage
            var req = URLRequest(url: url, timeoutInterval: 30)
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
            let session = URLSession(configuration: config)
            session.dataTask(with: req) { [weak self] data, _, _ in
                guard let self, let data, let rawImg = UIImage(data: data) else { return }
                DispatchQueue.main.async {
                    let img = self.nangCapLen1KNeuCan(rawImg)
                    let pxW = Int((img.size.width * img.scale).rounded())
                    let pxH = Int((img.size.height * img.scale).rounded())
                    self.nhanAnhChatLuongCaoTuFlow(img, nguon: (pxW >= 1800 || pxH >= 1800) ? "2K" : "1K")
                }
            }.resume()
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url {
            let urlStr = url.absoluteString
            if navigationAction.shouldPerformDownload || urlStr.contains("flow-content.google") {
                if !urlStr.hasPrefix("blob:") && !urlStr.hasPrefix("data:") {
                    taiAnhTrucTiepTuURLFlow(url)
                }
                decisionHandler(.cancel)
                return
            }
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let mime = (navigationResponse.response.mimeType ?? "").lowercased()
        let isAttachment = ((navigationResponse.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition") ?? "").lowercased().contains("attachment")
        if (mime.hasPrefix("image/") && !navigationResponse.isForMainFrame) || isAttachment || !navigationResponse.canShowMIMEType {
            if let url = navigationResponse.response.url, !url.absoluteString.hasPrefix("blob:") {
                taiAnhTrucTiepTuURLFlow(url)
                decisionHandler(.cancel)
                return
            }
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        vongQuayFlow.startAnimating()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        vongQuayFlow.stopAnimating()
        webView.evaluateJavaScript("document.body ? document.body.innerText : ''") { [weak self] res, _ in
            guard let self else { return }
            let bodyText = (res as? String) ?? ""
            let host = (webView.url?.host ?? "").lowercased()
            if bodyText.localizedCaseInsensitiveContains("disallowed_useragent") {
                self.hienToastFlow("Google chặn đăng nhập — bấm nút ⋯ góc trên phải → Mở bằng Safari trong app.", mauNen: UIColor.systemRed.withAlphaComponent(0.92), giuLau: 5.0)
                if self.dangChayFlowNen {
                    self.ketThucFlowNenDoLoi("Google Flow yêu cầu đăng nhập — bấm tab 🌊 Google Flow → nút ⋯ → Mở bằng Safari trong app để đăng nhập 1 lần.")
                }
                return
            }
            if host.contains("accounts.google.com") {
                if self.dangChayFlowNen {
                    self.ketThucFlowNenDoLoi("Google Flow cần đăng nhập tài khoản Google — hãy bấm tab 🌊 Google Flow ở trên để đăng nhập 1 lần rồi chạy lại.")
                }
                return
            }
            if !self.promptChoDienFlow.isEmpty && (host.contains("flow.google.com") || host.contains("labs.google")) {
                if self.dangChayFlowNen {
                    self.nhanTrangThai.text = "🌊 [Chạy nền 2/4] Đang tạo dự án mới, gửi ảnh mẫu & điền prompt vào Google Flow..."
                    self.nhanTrangThai.textColor = BangMauBCTD.xanhChuDao
                }
                self.congViecBomPromptTuDong?.cancel()
                let congViec = DispatchWorkItem { [weak self] in
                    guard let self, !self.promptChoDienFlow.isEmpty, !self.dangBomPromptFlow else { return }
                    let taoMoi = self.canTaoDuAnMoiFlow
                    self.canTaoDuAnMoiFlow = false
                    self.bomPromptVaoWebViewFlow(self.promptChoDienFlow, tuDong: true, tuTaoDuAnMoi: taoMoi)
                }
                self.congViecBomPromptTuDong = congViec
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: congViec)
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        vongQuayFlow.stopAnimating()
        dangBomPromptFlow = false
        if dangChayFlowNen {
            ketThucFlowNenDoLoi("Không tải được Google Flow chạy nền: \(error.localizedDescription)")
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        daTaiTrangFlow = false
        dangBomPromptFlow = false
        vongQuayFlow.stopAnimating()
        if dangChayFlowNen {
            ketThucFlowNenDoLoi("Tiến trình nền Google Flow bị hệ thống tạm dừng — vui lòng bấm chạy lại.")
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            if url.absoluteString.contains("flow-content.google") {
                taiAnhTrucTiepTuURLFlow(url)
                return nil
            }
            webView.load(URLRequest(url: url))
        }
        return nil
    }
}
