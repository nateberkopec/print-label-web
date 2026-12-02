(() => {
  const RECENT_KEY = "print-label-web.recent.v1";
  const MAX_RECENT = 8;

  const state = {
    mode: "text",
    imageFile: null,
    previewTimer: null,
    previewController: null,
    hasValidPreview: false,
    labelCount: 0,
  };

  const els = {
    form: document.getElementById("label-form"),
    modeButtons: document.querySelectorAll(".mode-btn"),
    panelText: document.getElementById("panel-text"),
    panelImage: document.getElementById("panel-image"),
    textarea: document.getElementById("label-text"),
    fontRadios: document.querySelectorAll('input[name="font"]'),
    tapeRadios: document.querySelectorAll('input[name="tape_width"]'),
    imageInput: document.getElementById("image-input"),
    dropzone: document.getElementById("dropzone"),
    dropzoneCopy: document.getElementById("dropzone-copy"),
    ditherSelect: document.getElementById("dither-select"),
    thresholdRange: document.getElementById("threshold-range"),
    thresholdValue: document.getElementById("threshold-value"),
    invertCheck: document.getElementById("invert-check"),
    tapeEmpty: document.getElementById("tape-empty"),
    tapeList: document.getElementById("tape-list"),
    previewMeta: document.getElementById("preview-meta"),
    previewSpinner: document.getElementById("preview-spinner"),
    previewError: document.getElementById("preview-error"),
    cartridgeNote: document.getElementById("cartridge-note"),
    printBtn: document.getElementById("print-btn"),
    printFeedback: document.getElementById("print-feedback"),
    printerStatus: document.getElementById("printer-status"),
    recentSection: document.getElementById("recent-section"),
    recentList: document.getElementById("recent-list"),
    clearRecent: document.getElementById("clear-recent"),
  };

  function selectedTapeWidth() {
    const checked = document.querySelector('input[name="tape_width"]:checked');
    return checked ? checked.value : "12";
  }

  function formatTapeLabel(width) {
    const num = Number(width);
    return `${Number.isInteger(num) ? num : width}mm`;
  }

  function selectedFont() {
    const checked = document.querySelector('input[name="font"]:checked');
    return checked ? checked.value : "sans";
  }

  function updateCartridgeNote() {
    const label = formatTapeLabel(selectedTapeWidth());
    els.cartridgeNote.innerHTML = `Check that <strong>${label}</strong> tape is loaded — the printer does not report its cartridge size.`;
  }

  function updatePrintButton() {
    els.printBtn.disabled = !state.hasValidPreview;
    if (state.labelCount > 1) {
      els.printBtn.textContent = `Print ${state.labelCount} labels`;
    } else {
      els.printBtn.textContent = "Print label";
    }
  }

  function setFeedback(kind, message) {
    if (!message) {
      els.printFeedback.hidden = true;
      return;
    }
    els.printFeedback.className = `feedback is-${kind}`;
    els.printFeedback.textContent = message;
    els.printFeedback.hidden = false;
  }

  function setPreviewError(message) {
    if (!message) {
      els.previewError.hidden = true;
      return;
    }
    els.previewError.textContent = message;
    els.previewError.hidden = false;
  }

  function clearPreview() {
    state.hasValidPreview = false;
    state.labelCount = 0;
    els.tapeList.innerHTML = "";
    els.tapeList.hidden = true;
    els.tapeEmpty.hidden = false;
    els.previewMeta.textContent = `${formatTapeLabel(selectedTapeWidth())} tape`;
    setPreviewError(null);
    updatePrintButton();
  }

  function buildFormData() {
    const fd = new FormData();
    fd.append("mode", state.mode);
    fd.append("tape_width", selectedTapeWidth());
    if (state.mode === "text") {
      fd.append("text", els.textarea.value);
      fd.append("font", selectedFont());
    } else {
      if (state.imageFile) {
        fd.append("image", state.imageFile);
      }
      fd.append("dither", els.ditherSelect.value);
      fd.append("threshold", els.thresholdRange.value);
      fd.append("invert", els.invertCheck.checked ? "1" : "0");
    }
    return fd;
  }

  function hasInput() {
    if (state.mode === "text") {
      return els.textarea.value.trim().length > 0;
    }
    return state.imageFile !== null;
  }

  function schedulePreview(delayMs = 180) {
    clearTimeout(state.previewTimer);
    if (!hasInput()) {
      clearPreview();
      return;
    }
    state.previewTimer = setTimeout(fetchPreview, delayMs);
  }

  async function fetchPreview() {
    if (!hasInput()) {
      clearPreview();
      return;
    }
    if (state.previewController) {
      state.previewController.abort();
    }
    state.previewController = new AbortController();
    els.previewSpinner.hidden = false;
    setPreviewError(null);

    try {
      const resp = await fetch("/api/preview", {
        method: "POST",
        body: buildFormData(),
        signal: state.previewController.signal,
      });
      const data = await resp.json();
      if (!resp.ok) {
        throw new Error(data.error || "Could not render preview");
      }
      renderPreview(data);
    } catch (err) {
      if (err.name === "AbortError") return;
      state.hasValidPreview = false;
      state.labelCount = 0;
      setPreviewError(err.message);
      updatePrintButton();
    } finally {
      els.previewSpinner.hidden = true;
    }
  }

  function renderPreview(data) {
    els.tapeList.innerHTML = "";
    data.labels.forEach((label) => {
      const wrap = document.createElement("div");
      wrap.className = "tape-strip-wrap";

      const strip = document.createElement("div");
      strip.className = "tape-strip";

      const img = document.createElement("img");
      img.src = `data:image/png;base64,${label.png_base64}`;
      img.alt = `Label ${label.index + 1} preview (${label.length_mm}mm long)`;
      strip.appendChild(img);

      const dim = document.createElement("span");
      dim.className = "tape-dim";
      dim.textContent = `${label.length_mm} mm long (${label.width_px} × ${label.height_px} px)`;

      wrap.appendChild(strip);
      wrap.appendChild(dim);
      els.tapeList.appendChild(wrap);
    });

    const totalMm = data.labels.reduce((sum, l) => sum + l.length_mm, 0).toFixed(1);
    const countText = data.labels.length === 1 ? "1 label" : `${data.labels.length} labels`;
    els.previewMeta.textContent = `${data.tape.label} tape, ${countText}, ${totalMm} mm total`;
    els.tapeEmpty.hidden = true;
    els.tapeList.hidden = false;
    state.hasValidPreview = true;
    state.labelCount = data.labels.length;
    updatePrintButton();
  }

  async function handlePrint(event) {
    event.preventDefault();
    if (!state.hasValidPreview) return;

    els.printBtn.disabled = true;
    els.printBtn.textContent = "Printing…";
    setFeedback(null, null);

    try {
      const resp = await fetch("/api/print", {
        method: "POST",
        body: buildFormData(),
      });
      const data = await resp.json();
      if (!resp.ok) {
        throw new Error(data.error || "Print failed");
      }

      const noun = data.labels === 1 ? "label" : "labels";
      const suffix = data.dry_run ? " (dry run — not sent to printer)" : "";
      setFeedback("success", `Printed ${data.labels} ${noun} on ${formatTapeLabel(data.tape_width)} tape${suffix}.`);

      if (state.mode === "text") {
        saveRecent(els.textarea.value.trim(), selectedFont(), selectedTapeWidth());
      }
    } catch (err) {
      setFeedback("error", err.message);
    } finally {
      updatePrintButton();
    }
  }

  function loadRecent() {
    try {
      const items = JSON.parse(localStorage.getItem(RECENT_KEY) || "[]");
      return Array.isArray(items) ? items : [];
    } catch {
      return [];
    }
  }

  function saveRecent(text, font, tapeWidth) {
    if (!text) return;
    const existing = loadRecent().filter((item) => item.text !== text);
    existing.unshift({ text, font, tapeWidth });
    try {
      localStorage.setItem(RECENT_KEY, JSON.stringify(existing.slice(0, MAX_RECENT)));
    } catch {
      // Ignore storage quota errors
    }
    renderRecent();
  }

  function renderRecent() {
    const items = loadRecent();
    els.recentList.innerHTML = "";
    if (items.length === 0) {
      els.recentSection.hidden = true;
      return;
    }
    items.forEach((item) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "recent-chip";
      btn.textContent = item.text.replace(/\n+/g, " / ");
      btn.title = item.text;
      btn.addEventListener("click", () => {
        switchMode("text");
        els.textarea.value = item.text;
        const fontRadio = document.querySelector(`input[name="font"][value="${item.font}"]`);
        if (fontRadio) fontRadio.checked = true;
        const tapeRadio = document.querySelector(`input[name="tape_width"][value="${item.tapeWidth}"]`);
        if (tapeRadio) tapeRadio.checked = true;
        updateCartridgeNote();
        schedulePreview(0);
      });
      els.recentList.appendChild(btn);
    });
    els.recentSection.hidden = false;
  }

  function switchMode(mode) {
    state.mode = mode;
    els.modeButtons.forEach((btn) => {
      const active = btn.dataset.mode === mode;
      btn.classList.toggle("is-active", active);
      btn.setAttribute("aria-selected", active ? "true" : "false");
    });
    els.panelText.hidden = mode !== "text";
    els.panelImage.hidden = mode !== "image";
    setFeedback(null, null);
    schedulePreview(0);
  }

  function handleFile(file) {
    if (!file) return;
    state.imageFile = file;
    els.dropzoneCopy.innerHTML = "";
    const nameEl = document.createElement("strong");
    nameEl.textContent = file.name;
    const subEl = document.createElement("span");
    subEl.className = "dropzone-sub";
    subEl.textContent = "Tap or drop another image to replace";
    els.dropzoneCopy.appendChild(nameEl);
    els.dropzoneCopy.appendChild(subEl);
    schedulePreview(0);
  }

  async function checkPrinterStatus() {
    try {
      const resp = await fetch("/api/status");
      const data = await resp.json();
      const textEl = els.printerStatus.querySelector(".status-text");
      if (data.dry_run) {
        els.printerStatus.dataset.state = "dry-run";
        textEl.textContent = "Dry run mode";
      } else if (data.online) {
        els.printerStatus.dataset.state = "online";
        textEl.textContent = "Printer ready";
      } else {
        els.printerStatus.dataset.state = "offline";
        textEl.textContent = "Printer offline";
      }
    } catch {
      els.printerStatus.dataset.state = "offline";
      els.printerStatus.querySelector(".status-text").textContent = "Status unavailable";
    }
  }

  els.modeButtons.forEach((btn) => {
    btn.addEventListener("click", () => switchMode(btn.dataset.mode));
  });

  els.textarea.addEventListener("input", () => schedulePreview(180));
  els.fontRadios.forEach((radio) => radio.addEventListener("change", () => schedulePreview(0)));
  els.tapeRadios.forEach((radio) =>
    radio.addEventListener("change", () => {
      updateCartridgeNote();
      schedulePreview(0);
    })
  );

  els.imageInput.addEventListener("change", (e) => handleFile(e.target.files[0]));
  els.dropzone.addEventListener("dragover", (e) => {
    e.preventDefault();
    els.dropzone.classList.add("is-dragover");
  });
  els.dropzone.addEventListener("dragleave", () => els.dropzone.classList.remove("is-dragover"));
  els.dropzone.addEventListener("drop", (e) => {
    e.preventDefault();
    els.dropzone.classList.remove("is-dragover");
    handleFile(e.dataTransfer.files[0]);
  });

  els.ditherSelect.addEventListener("change", () => schedulePreview(0));
  els.thresholdRange.addEventListener("input", () => {
    els.thresholdValue.textContent = els.thresholdRange.value;
    schedulePreview(120);
  });
  els.invertCheck.addEventListener("change", () => schedulePreview(0));
  els.form.addEventListener("submit", handlePrint);
  els.clearRecent.addEventListener("click", () => {
    localStorage.removeItem(RECENT_KEY);
    renderRecent();
  });

  updateCartridgeNote();
  renderRecent();
  checkPrinterStatus();

  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("/sw.js").catch(() => {});
  }
})();
