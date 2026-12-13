/* ============================================================================
 * DMX Product Scraper — Popup Controller + Bộ xuất Excel (.xlsx) chuẩn OOXML
 * ============================================================================ */
(() => {
  const $ = (id) => document.getElementById(id);
  const btnAuto = $('btn-auto');
  const btnNow = $('btn-now');
  const btnStop = $('btn-stop');
  const btnXlsx = $('btn-xlsx');
  const btnCsv = $('btn-csv');
  const maxClicksInput = $('max-clicks');
  const statusEl = $('status');
  const previewEl = $('preview');
  const exportRow = $('export-row');

  let scrapedProducts = [];
  let scrapedPageTitle = 'DienMayXanh';
  let activeTabId = null;

  function setStatus(text, kind = '') {
    statusEl.className = `status-box${kind ? ' ' + kind : ''}`;
    statusEl.textContent = text;
  }

  function formatMoney(n) {
    const v = Math.max(0, Math.round(Number(n) || 0));
    return v > 0 ? v.toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.') + ' đ' : '-';
  }

  function escapeHtml(s) {
    return String(s || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function renderPreview(products) {
    if (!products || products.length === 0) {
      previewEl.classList.add('hidden');
      exportRow.classList.add('hidden');
      return;
    }
    previewEl.innerHTML = products
      .slice(0, 8)
      .map(
        (p, idx) => `
          <div class="preview-item">
            <div class="preview-name">${idx + 1}. ${escapeHtml(p.name)}</div>
            <div class="preview-meta">
              <span class="preview-price">${formatMoney(p.price)}</span>
              ${p.oldPrice > p.price ? ` · Gốc: ${formatMoney(p.oldPrice)} (-${p.discountPct}%)` : ''}
              ${p.promo ? ` · ${escapeHtml(p.promo)}` : ''}
            </div>
          </div>
        `
      )
      .join('');
    if (products.length > 8) {
      previewEl.innerHTML += `<div class="preview-meta" style="text-align:center; padding-top:4px;">... và ${products.length - 8} sản phẩm khác (sẽ xuất đầy đủ vào Excel)</div>`;
    }
    previewEl.classList.remove('hidden');
    exportRow.classList.remove('hidden');
  }

  function setRunningUI(running) {
    btnAuto.disabled = running;
    btnNow.disabled = running;
    btnStop.classList.toggle('hidden', !running);
  }

  async function ensureContentScriptOnActiveTab() {
    const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
    if (!tab || !tab.id || !tab.url) {
      throw new Error('Không tìm thấy tab đang mở.');
    }
    if (!/^https?:\/\/(www\.)?dienmayxanh\.com/i.test(tab.url)) {
      throw new Error('Hãy mở một trang sản phẩm trên dienmayxanh.com trước khi cào.');
    }
    activeTabId = tab.id;
    await chrome.scripting.executeScript({
      target: { tabId: tab.id },
      files: ['content.js'],
    });
    return tab;
  }

  chrome.runtime.onMessage.addListener((msg) => {
    if (msg && msg.type === 'DMX_SCRAPE_PROGRESS') {
      setStatus(`⏳ ${msg.statusText || `Đã tải ${msg.count} sản phẩm...`}`);
    }
  });

  async function runScrape(mode) {
    try {
      setRunningUI(true);
      setStatus(mode === 'auto' ? '⏳ Đang kết nối trang ĐMX và tự bấm Xem thêm...' : '⏳ Đang cào các sản phẩm đang hiển thị...');
      await ensureContentScriptOnActiveTab();

      const maxClicks = Math.max(0, Math.min(200, Number(maxClicksInput.value) || 0));
      const payload =
        mode === 'auto'
          ? { type: 'DMX_SCRAPE_AUTO', maxClicks, delayMs: 1800 }
          : { type: 'DMX_SCRAPE_NOW' };

      const resp = await chrome.tabs.sendMessage(activeTabId, payload);
      if (!resp || !resp.ok) {
        throw new Error(resp?.error || 'Không nhận được dữ liệu từ trang.');
      }

      scrapedProducts = Array.isArray(resp.products) ? resp.products : [];
      scrapedPageTitle = resp.pageTitle || 'DienMayXanh';
      renderPreview(scrapedProducts);

      if (scrapedProducts.length === 0) {
        setStatus('Không tìm thấy sản phẩm nào trên trang hiện tại.', 'error');
      } else {
        setStatus(`✅ Đã cào thành công ${scrapedProducts.length} sản phẩm! Bấm "Xuất Excel (.xlsx)" để tải về.`, 'ok');
      }
    } catch (err) {
      setStatus(`❌ ${err?.message || 'Có lỗi xảy ra.'}`, 'error');
    } finally {
      setRunningUI(false);
    }
  }

  btnAuto.addEventListener('click', () => runScrape('auto'));
  btnNow.addEventListener('click', () => runScrape('now'));
  btnStop.addEventListener('click', async () => {
    if (activeTabId) {
      chrome.tabs.sendMessage(activeTabId, { type: 'DMX_SCRAPE_STOP' }).catch(() => {});
      setStatus('⏹ Đang dừng và tổng hợp các sản phẩm đã tải...');
    }
  });

  /* ==================== BỘ TẠO FILE EXCEL (.XLSX) THUẦN JS ==================== */
  function xmlEsc(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&apos;');
  }

  function makeCrc32Table() {
    const tbl = new Uint32Array(256);
    for (let i = 0; i < 256; i++) {
      let c = i;
      for (let j = 0; j < 8; j++) {
        c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      }
      tbl[i] = c >>> 0;
    }
    return tbl;
  }
  const CRC_TABLE = makeCrc32Table();

  function crc32(bytes) {
    let crc = 0xffffffff;
    for (let i = 0; i < bytes.length; i++) {
      crc = CRC_TABLE[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8);
    }
    return (crc ^ 0xffffffff) >>> 0;
  }

  function buildZipStore(entries) {
    const enc = new TextEncoder();
    const localParts = [];
    const centralParts = [];
    let offset = 0;

    for (const entry of entries) {
      const nameBytes = enc.encode(entry.name);
      const dataBytes = entry.data instanceof Uint8Array ? entry.data : enc.encode(String(entry.data));
      const crc = crc32(dataBytes);
      const size = dataBytes.length;

      const localHeader = new Uint8Array(30 + nameBytes.length);
      const lv = new DataView(localHeader.buffer);
      lv.setUint32(0, 0x04034b50, true);
      lv.setUint16(4, 20, true);
      lv.setUint16(6, 0x0800, true); // UTF-8
      lv.setUint16(8, 0, true); // Store
      lv.setUint32(14, crc, true);
      lv.setUint32(18, size, true);
      lv.setUint32(22, size, true);
      lv.setUint16(26, nameBytes.length, true);
      localHeader.set(nameBytes, 30);

      localParts.push(localHeader, dataBytes);

      const centralHeader = new Uint8Array(46 + nameBytes.length);
      const cv = new DataView(centralHeader.buffer);
      cv.setUint32(0, 0x02014b50, true);
      cv.setUint16(4, 20, true);
      cv.setUint16(6, 20, true);
      cv.setUint16(8, 0x0800, true);
      cv.setUint16(10, 0, true);
      cv.setUint32(16, crc, true);
      cv.setUint32(20, size, true);
      cv.setUint32(24, size, true);
      cv.setUint16(28, nameBytes.length, true);
      cv.setUint32(42, offset, true);
      centralHeader.set(nameBytes, 46);

      centralParts.push(centralHeader);
      offset += localHeader.length + size;
    }

    const centralSize = centralParts.reduce((s, b) => s + b.length, 0);
    const eocd = new Uint8Array(22);
    const ev = new DataView(eocd.buffer);
    ev.setUint32(0, 0x06054b50, true);
    ev.setUint16(8, entries.length, true);
    ev.setUint16(10, entries.length, true);
    ev.setUint32(12, centralSize, true);
    ev.setUint32(16, offset, true);

    const totalLen = offset + centralSize + eocd.length;
    const out = new Uint8Array(totalLen);
    let pos = 0;
    for (const p of localParts) {
      out.set(p, pos);
      pos += p.length;
    }
    for (const p of centralParts) {
      out.set(p, pos);
      pos += p.length;
    }
    out.set(eocd, pos);
    return out;
  }

  function buildProductsXlsx(products) {
    const cellStr = (ref, text, style = 0) =>
      `<c r="${ref}" t="inlineStr" s="${style}"><is><t>${xmlEsc(text)}</t></is></c>`;
    const cellNum = (ref, val, style = 0) =>
      `<c r="${ref}" s="${style}"><v>${Number.isFinite(Number(val)) ? Number(val) : 0}</v></c>`;

    const rows = [];
    rows.push(
      `<row r="1" ht="26" customHeight="1">` +
        cellStr('A1', 'STT', 1) +
        cellStr('B1', 'Tên sản phẩm', 1) +
        cellStr('C1', 'Giá bán (VNĐ)', 1) +
        cellStr('D1', 'Giá gốc (VNĐ)', 1) +
        cellStr('E1', 'Giảm (%)', 1) +
        cellStr('F1', 'Khuyến mãi / Quà tặng', 1) +
        cellStr('G1', 'Link sản phẩm', 1) +
        cellStr('H1', 'Link ảnh', 1) +
        `</row>`
    );

    products.forEach((p, idx) => {
      const r = idx + 2;
      rows.push(
        `<row r="${r}" ht="20" customHeight="1">` +
          cellNum(`A${r}`, idx + 1, 2) +
          cellStr(`B${r}`, p.name, 0) +
          cellNum(`C${r}`, p.price, 3) +
          cellNum(`D${r}`, p.oldPrice, 3) +
          cellNum(`E${r}`, p.discountPct, 2) +
          cellStr(`F${r}`, p.promo || '', 0) +
          cellStr(`G${r}`, p.url || '', 0) +
          cellStr(`H${r}`, p.imageUrl || '', 0) +
          `</row>`
      );
    });

    const sheetXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">` +
      `<cols>` +
      `<col min="1" max="1" width="7" customWidth="1"/>` +
      `<col min="2" max="2" width="46" customWidth="1"/>` +
      `<col min="3" max="3" width="16" customWidth="1"/>` +
      `<col min="4" max="4" width="16" customWidth="1"/>` +
      `<col min="5" max="5" width="11" customWidth="1"/>` +
      `<col min="6" max="6" width="28" customWidth="1"/>` +
      `<col min="7" max="7" width="48" customWidth="1"/>` +
      `<col min="8" max="8" width="48" customWidth="1"/>` +
      `</cols>` +
      `<sheetData>${rows.join('')}</sheetData>` +
      `</worksheet>`;

    const stylesXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">` +
      `<numFmts count="1"><numFmt numFmtId="164" formatCode="#,##0"/></numFmts>` +
      `<fonts count="2">` +
      `<font><sz val="11"/><name val="Segoe UI"/></font>` +
      `<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Segoe UI"/></font>` +
      `</fonts>` +
      `<fills count="3">` +
      `<fill><patternFill patternType="none"/></fill>` +
      `<fill><patternFill patternType="gray125"/></fill>` +
      `<fill><patternFill patternType="solid"><fgColor rgb="FF0B4EA2"/><bgColor indexed="64"/></patternFill></fill>` +
      `</fills>` +
      `<borders count="2">` +
      `<border><left/><right/><top/><bottom/><diagonal/></border>` +
      `<border><left style="thin"><color rgb="FFCBD5E1"/></left><right style="thin"><color rgb="FFCBD5E1"/></right><top style="thin"><color rgb="FFCBD5E1"/></top><bottom style="thin"><color rgb="FFCBD5E1"/></bottom><diagonal/></border>` +
      `</borders>` +
      `<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>` +
      `<cellXfs count="4">` +
      `<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1"><alignment vertical="center"/></xf>` +
      `<xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>` +
      `<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>` +
      `<xf numFmtId="164" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>` +
      `</cellXfs>` +
      `</styleSheet>`;

    const workbookXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">` +
      `<sheets><sheet name="SanPhamDMX" sheetId="1" r:id="rId1"/></sheets>` +
      `</workbook>`;

    const wbRelsXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">` +
      `<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>` +
      `<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>` +
      `</Relationships>`;

    const rootRelsXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">` +
      `<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>` +
      `</Relationships>`;

    const contentTypesXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">` +
      `<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>` +
      `<Default Extension="xml" ContentType="application/xml"/>` +
      `<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>` +
      `<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>` +
      `<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>` +
      `</Types>`;

    return buildZipStore([
      { name: '[Content_Types].xml', data: contentTypesXml },
      { name: '_rels/.rels', data: rootRelsXml },
      { name: 'xl/workbook.xml', data: workbookXml },
      { name: 'xl/_rels/workbook.xml.rels', data: wbRelsXml },
      { name: 'xl/styles.xml', data: stylesXml },
      { name: 'xl/worksheets/sheet1.xml', data: sheetXml },
    ]);
  }

  function makeFileName(ext) {
    const slug = String(scrapedPageTitle || 'DienMayXanh')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-zA-Z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 40) || 'DienMayXanh';
    const d = new Date();
    const stamp = `${d.getFullYear()}${String(d.getMonth() + 1).padStart(2, '0')}${String(d.getDate()).padStart(2, '0')}_${String(d.getHours()).padStart(2, '0')}${String(d.getMinutes()).padStart(2, '0')}`;
    return `DMX_${slug}_${stamp}.${ext}`;
  }

  function triggerDownload(blob, filename) {
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 5000);
  }

  btnXlsx.addEventListener('click', () => {
    if (!scrapedProducts.length) return;
    const bytes = buildProductsXlsx(scrapedProducts);
    const blob = new Blob([bytes], {
      type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    });
    triggerDownload(blob, makeFileName('xlsx'));
    setStatus(`✅ Đã xuất ${scrapedProducts.length} sản phẩm ra file Excel (.xlsx)!`, 'ok');
  });

  btnCsv.addEventListener('click', () => {
    if (!scrapedProducts.length) return;
    const csvEsc = (v) => `"${String(v ?? '').replace(/"/g, '""')}"`;
    const lines = [
      ['STT', 'Tên sản phẩm', 'Giá bán (VNĐ)', 'Giá gốc (VNĐ)', 'Giảm (%)', 'Khuyến mãi', 'Link sản phẩm', 'Link ảnh'].map(csvEsc).join(','),
      ...scrapedProducts.map((p, idx) =>
        [idx + 1, p.name, p.price, p.oldPrice, p.discountPct, p.promo, p.url, p.imageUrl].map(csvEsc).join(',')
      ),
    ];
    const blob = new Blob(['\uFEFF' + lines.join('\r\n')], { type: 'text/csv;charset=utf-8;' });
    triggerDownload(blob, makeFileName('csv'));
    setStatus(`✅ Đã xuất ${scrapedProducts.length} sản phẩm ra file CSV!`, 'ok');
  });
})();
