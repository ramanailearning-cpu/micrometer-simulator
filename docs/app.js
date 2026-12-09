// Micrometer Simulator PWA & Windows Desktop Controller
(function () {
  'use strict';

  const Core = window.MicrometerCore;
  const Renderer = window.MicrometerRenderer;

  // Web Audio synthesized mechanical clicks (works on iPhone, Android, Windows, Mac)
  const Sound = {
    ctx: null,
    lastTick: 0,
    ensureContext() {
      if (!this.ctx) {
        const AudioCtx = window.AudioContext || window.webkitAudioContext;
        if (AudioCtx) this.ctx = new AudioCtx();
      }
      if (this.ctx && this.ctx.state === 'suspended') {
        this.ctx.resume().catch(() => {});
      }
    },
    playClick(freq, durationMs, gainPeak, minGapMs) {
      if (!state.soundEnabled) return;
      const nowMs = performance.now();
      if (nowMs - this.lastTick < minGapMs) return;
      this.lastTick = nowMs;
      this.ensureContext();
      if (!this.ctx) return;

      const t0 = this.ctx.currentTime;
      const dur = durationMs / 1000;
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(freq, t0);
      osc.frequency.exponentialRampToValueAtTime(freq * 0.45, t0 + dur);
      gain.gain.setValueAtTime(0.001, t0);
      gain.gain.linearRampToValueAtTime(gainPeak, t0 + 0.0015);
      gain.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
      osc.connect(gain);
      gain.connect(this.ctx.destination);
      osc.start(t0);
      osc.stop(t0 + dur + 0.005);
    },
    tick() { this.playClick(2400, 9, 0.08, 35); },
    ratchet() { this.playClick(1450, 20, 0.18, 90); },
    lock() { this.playClick(980, 24, 0.15, 30); },
  };

  const state = {
    kind: 'outside',
    system: 'metric',
    scaleType: 'vernier',
    rodIndex: 0,
    rawUnits: 12347,
    isLocked: false,
    activeWorkpiece: null,
    hideReadout: false,
    showAlignmentGuides: true,
    showLoupe: true,
    soundEnabled: true,
    microDragMode: false,
    lockWarningPulse: false,
    ratchetContactPulse: false,

    // Practice Quiz
    isPracticeActive: false,
    practiceKind: 'readScale',
    practiceTargetRawUnits: 0,
    lastEvaluation: null,
    quizCorrectCount: 0,
    quizAttemptCount: 0,
    quizStreak: 0,

    // Runtime computed
    spec: null,
    breakdown: null,
    effectiveReadoutHidden: false,
    dragAccumulator: 0,
  };

  function recompute() {
    state.spec = new Core.MicrometerSpec({
      kind: state.kind,
      system: state.system,
      scaleType: state.scaleType,
      rodIndex: state.rodIndex,
    });
    state.rawUnits = state.spec.clampAndSnap(state.rawUnits);
    state.breakdown = Core.computeBreakdown(state.spec, state.rawUnits);
    state.effectiveReadoutHidden =
      state.hideReadout ||
      (state.isPracticeActive && state.practiceKind === 'readScale' && state.lastEvaluation === null);
  }

  function isLowerStopKind(kind) {
    return kind === 'outside' || Core.isCaliperKind(kind) || kind === 'dialIndicator';
  }

  function getWorkpieceStop() {
    if (!state.activeWorkpiece) return isLowerStopKind(state.kind) ? 0 : state.spec.maxRawUnits;
    return state.spec.rawUnitsFromMillimeters(state.activeWorkpiece.thicknessMm);
  }

  function isClamped() {
    if (!state.activeWorkpiece) return false;
    const stop = getWorkpieceStop();
    return isLowerStopKind(state.kind) ? state.rawUnits <= stop : state.rawUnits >= stop;
  }

  function pulseLockWarning() {
    Sound.lock();
    state.lockWarningPulse = true;
    renderAll();
    setTimeout(() => {
      state.lockWarningPulse = false;
      renderCanvases();
    }, 420);
  }

  function pulseRatchetContact() {
    Sound.ratchet();
    state.ratchetContactPulse = true;
    renderAll();
    setTimeout(() => {
      state.ratchetContactPulse = false;
      renderCanvases();
    }, 520);
  }

  function setRawUnits(newVal, respectLock = true, playSound = false) {
    if (respectLock && state.isLocked) {
      pulseLockWarning();
      return;
    }
    const snapped = state.spec.clampAndSnap(newVal);
    if (state.activeWorkpiece) {
      const stop = getWorkpieceStop();
      if (isLowerStopKind(state.kind) && snapped <= stop) {
        const changed = state.rawUnits !== stop;
        state.rawUnits = stop;
        if (newVal < stop || changed) pulseRatchetContact();
        else renderAll();
        return;
      }
      if ((state.kind === 'inside' || state.kind === 'depth') && snapped >= stop) {
        const changed = state.rawUnits !== stop;
        state.rawUnits = stop;
        if (newVal > stop || changed) pulseRatchetContact();
        else renderAll();
        return;
      }
    }
    if (snapped !== state.rawUnits) {
      state.rawUnits = snapped;
      if (playSound) Sound.tick();
      renderAll();
    }
  }

  function applyContinuousDelta(rawDelta) {
    if (state.isLocked) {
      if (Math.abs(rawDelta) > 1.5) pulseLockWarning();
      return;
    }
    state.dragAccumulator += rawDelta;
    const step = state.spec.stepRawUnits;
    const wholeSteps = Math.trunc(state.dragAccumulator / step);
    if (wholeSteps === 0) return;
    state.dragAccumulator -= wholeSteps * step;
    setRawUnits(state.rawUnits + wholeSteps * step, true, true);
  }

  function setKind(newKind) {
    if (state.kind === newKind) return;
    const wasCal = Core.isCaliperKind(state.kind);
    const nowCal = Core.isCaliperKind(newKind);
    const wasInd = state.kind === 'dialIndicator';
    const nowInd = newKind === 'dialIndicator';
    state.kind = newKind;
    const maxIdx = newKind === 'depth' ? 5 : newKind === 'inside' ? 4 : 0;
    if (state.rodIndex > maxIdx) state.rodIndex = 0;
    if (state.activeWorkpiece && state.activeWorkpiece.kind !== newKind) {
      state.activeWorkpiece = null;
    }
    if (wasCal !== nowCal || wasInd !== nowInd) {
      state.rawUnits = nowCal
        ? (state.system === 'metric' ? 34680 : 13680)
        : nowInd
        ? 3640
        : (state.system === 'metric' ? 12347 : 3749);
    }
    recompute();
    if (state.isPracticeActive) startNewPracticeQuestion();
    else renderAll();
  }

  function setSystem(newSystem) {
    if (state.system === newSystem) return;
    const mm = state.spec.millimetersFromHead(state.rawUnits);
    state.system = newSystem;
    if (Core.usesRodsKind(state.kind)) {
      state.rodIndex = Core.MicrometerSpec.bestExtensionRodIndex(mm, newSystem, state.kind);
    }
    recompute();
    const converted = state.spec.rawUnitsFromMillimeters(mm);
    if (state.activeWorkpiece) {
      const stop = getWorkpieceStop();
      const lowerStop = isLowerStopKind(state.kind);
      state.rawUnits = lowerStop ? Math.max(converted, stop) : Math.min(converted, stop);
    } else {
      state.rawUnits = converted;
    }
    if (state.isPracticeActive) startNewPracticeQuestion();
    else renderAll();
  }

  function setScaleType(newScale) {
    if (state.scaleType === newScale) return;
    state.scaleType = newScale;
    recompute();
    if (state.isPracticeActive) startNewPracticeQuestion();
    else renderAll();
  }

  function setRodIndex(newIndex) {
    const maxIdx = state.kind === 'depth' ? 5 : 4;
    const idx = Math.max(0, Math.min(maxIdx, Number(newIndex) | 0));
    if (state.rodIndex === idx) return;
    state.rodIndex = idx;
    recompute();
    if (state.activeWorkpiece && Core.usesRodsKind(state.kind)) {
      const total = state.spec.totalRawUnitsFromMillimeters(state.activeWorkpiece.thicknessMm);
      if (total < state.spec.minTotalRawUnits || total > state.spec.maxTotalRawUnits) {
        state.activeWorkpiece = null;
      } else {
        state.rawUnits = Math.min(state.rawUnits, state.spec.headRawUnitsFromTotal(total));
      }
    }
    if (state.isPracticeActive) startNewPracticeQuestion();
    else renderAll();
  }

  function selectWorkpiece(wp) {
    if (!wp) {
      state.activeWorkpiece = null;
      renderAll();
      return;
    }
    if (Core.usesRodsKind(state.kind)) {
      state.rodIndex = Core.MicrometerSpec.bestExtensionRodIndex(wp.thicknessMm, state.system, state.kind);
      recompute();
    }
    state.activeWorkpiece = wp;
    const stop = getWorkpieceStop();
    if (isLowerStopKind(state.kind)) {
      const mult = Core.isCaliperKind(state.kind) ? 8 : state.kind === 'dialIndicator' ? 1 : 3;
      const clearance = Math.min(state.spec.maxRawUnits, stop + state.spec.rawUnitsPerRevolution * mult);
      if (state.rawUnits <= stop) state.rawUnits = clearance;
    } else {
      const clearance = Math.max(0, stop - state.spec.rawUnitsPerRevolution * 3);
      if (state.rawUnits >= stop) state.rawUnits = clearance;
    }
    renderAll();
  }

  function clampToWorkpiece() {
    if (!state.activeWorkpiece) return;
    if (state.isLocked) {
      pulseLockWarning();
      return;
    }
    state.rawUnits = getWorkpieceStop();
    pulseRatchetContact();
  }

  function zeroMicrometer() {
    if (state.isLocked) {
      pulseLockWarning();
      return;
    }
    state.activeWorkpiece = null;
    state.rawUnits = 0;
    Sound.tick();
    renderAll();
  }

  function toggleLock() {
    state.isLocked = !state.isLocked;
    Sound.lock();
    renderAll();
  }

  function applyDirectJump() {
    const inputEl = el('directInput');
    const cleaned = inputEl.value
      .trim()
      .replace(/mm/gi, '')
      .replace(/in/gi, '')
      .replace(/"/g, '')
      .replace(/,/g, '.')
      .trim();
    const val = Number(cleaned);
    if (!cleaned || !Number.isFinite(val)) return;

    if (Core.usesRodsKind(state.kind)) {
      const mm = state.system === 'metric' ? val : val * 25.4;
      state.rodIndex = Core.MicrometerSpec.bestExtensionRodIndex(mm, state.system, state.kind);
      recompute();
    }
    const target = state.spec.rawUnitsFromSystemValue(val);
    setRawUnits(target, true, true);
    inputEl.value = '';
  }

  // ==================== PRACTICE MODE ====================

  function startNewPracticeQuestion() {
    state.isLocked = false;
    state.lastEvaluation = null;
    el('quizInput').value = '';
    recompute();

    const minRaw = Math.floor(state.spec.maxRawUnits * 0.08);
    const maxRaw = Math.floor(state.spec.maxRawUnits * 0.92);
    let candidate = state.spec.clampAndSnap(minRaw + Math.floor(Math.random() * (maxRaw - minRaw + 1)));
    if (state.spec.isMicrometer && state.scaleType === 'vernier' && candidate % 10 === 0 && Math.random() < 0.85) {
      candidate = state.spec.clampAndSnap(candidate + 1 + Math.floor(Math.random() * 9));
    }
    state.practiceTargetRawUnits = candidate;

    if (state.practiceKind === 'readScale') {
      const mats = ['steel', 'brass', 'copper', 'anodizedAluminum'];
      state.activeWorkpiece = {
        id: 'quiz-mystery',
        name:
          state.kind === 'inside'
            ? 'Mystery Bore'
            : state.kind === 'depth'
            ? 'Mystery Blind Hole'
            : state.kind === 'dialIndicator'
            ? 'Mystery Gage Block'
            : 'Mystery Part',
        thicknessMm: state.spec.millimetersFromHead(candidate),
        material: mats[Math.floor(Math.random() * mats.length)],
        kind: state.kind,
        isMystery: true,
      };
      state.rawUnits = candidate;
    } else {
      state.activeWorkpiece = null;
      state.rawUnits = 0;
    }
    renderAll();
  }

  function submitPracticeAnswer() {
    if (state.practiceKind === 'readScale') {
      const ev = Core.evaluateQuiz(el('quizInput').value, state.practiceTargetRawUnits, state.spec);
      state.lastEvaluation = ev;
      state.quizAttemptCount += 1;
      if (ev.isCorrect) {
        state.quizCorrectCount += 1;
        state.quizStreak += 1;
      } else {
        state.quizStreak = 0;
      }
    } else {
      const diff = state.rawUnits - state.practiceTargetRawUnits;
      const isCorrect = diff === 0;
      const mult = state.system === 'metric' ? 1000 : 10000;
      const unit = state.system === 'metric' ? 'mm' : '"';
      let msg;
      if (isCorrect) {
        msg = `Exact! You dialed ${state.spec.formatHead(state.practiceTargetRawUnits)}.`;
      } else {
        const sign = diff > 0 ? '+' : '−';
        const absStr = (Math.abs(diff) / mult).toFixed(state.spec.decimalPlaces);
        msg = `Currently at ${state.spec.formatHead(state.rawUnits)} (off by ${sign}${absStr} ${unit}). Target: ${state.spec.formatHead(state.practiceTargetRawUnits)}.`;
      }
      state.lastEvaluation = { isCorrect, message: msg };
      state.quizAttemptCount += 1;
      if (isCorrect) {
        state.quizCorrectCount += 1;
        state.quizStreak += 1;
      } else {
        state.quizStreak = 0;
      }
    }
    renderAll();
  }

  // ==================== DOM RENDERING ====================

  function el(id) {
    return document.getElementById(id);
  }

  function renderCanvases() {
    recompute();
    Renderer.drawMicrometer(el('micrometerCanvas'), state);
    if (state.showLoupe) {
      Renderer.drawOpticalLoupe(el('loupeCanvas'), state);
    }
  }

  function populateSelects() {
    const rods = Core.rodsForKind(state.kind);
    const rodOpts = rods.map(
      (r) => `<option value="${r.index}" ${r.index === state.rodIndex ? 'selected' : ''}>${r.rodName(state.system, state.kind)}</option>`
    ).join('');
    el('rodSelectHeader').innerHTML = rodOpts;
    el('rodSelectSidebar').innerHTML = rodOpts;

    const presets = Core.presetsForKind(state.kind);
    const noneLabel =
      state.kind === 'inside'
        ? 'None (Free Head)'
        : state.kind === 'depth'
        ? 'None (Free Depth Rod)'
        : Core.isCaliperKind(state.kind)
        ? 'None (Free Jaws)'
        : state.kind === 'dialIndicator'
        ? 'None (Surface Plate Datum)'
        : 'None (Free Spindle)';
    const mysteryLabel =
      state.kind === 'inside'
        ? '🎲 Random Mystery Bore'
        : state.kind === 'depth'
        ? '🎲 Random Mystery Depth'
        : state.kind === 'dialIndicator'
        ? '🎲 Random Mystery Gage Block'
        : '🎲 Random Mystery Part';
    const curId = state.activeWorkpiece ? (state.activeWorkpiece.isMystery ? '__mystery__' : state.activeWorkpiece.id) : '';
    const partOpts = [
      `<option value="" ${curId === '' ? 'selected' : ''}>${noneLabel}</option>`,
      ...presets.map((p) => `<option value="${p.id}" ${curId === p.id ? 'selected' : ''}>${p.name}</option>`),
      `<option value="__mystery__" ${curId === '__mystery__' ? 'selected' : ''}>${mysteryLabel}</option>`,
    ].join('');
    el('workpieceSelect').innerHTML = partOpts;
  }

  function renderAll() {
    recompute();
    const { spec, breakdown } = state;
    const clamped = isClamped();

    // Segmented button states
    el('btnKindOutside').classList.toggle('active', state.kind === 'outside');
    el('btnKindInside').classList.toggle('active', state.kind === 'inside');
    el('btnKindDepth').classList.toggle('active', state.kind === 'depth');
    el('btnKindVernierCal').classList.toggle('active', state.kind === 'vernierCaliper');
    el('btnKindDialCal').classList.toggle('active', state.kind === 'dialCaliper');
    el('btnKindDialInd').classList.toggle('active', state.kind === 'dialIndicator');
    el('btnSysMetric').classList.toggle('active', state.system === 'metric');
    el('btnSysImperial').classList.toggle('active', state.system === 'imperial');
    el('scaleSegmented').classList.toggle('hidden', !spec.isMicrometer);
    el('btnScaleStandard').classList.toggle('active', state.scaleType === 'standard');
    el('btnScaleVernier').classList.toggle('active', state.scaleType === 'vernier');

    el('btnMicroDrag').classList.toggle('active', state.microDragMode);
    el('btnLock').classList.toggle('danger-active', state.isLocked);
    el('btnLock').textContent = state.isLocked ? '🔒 Unlock' : '🔓 Lock';
    el('btnLoupe').classList.toggle('active', state.showLoupe);
    el('btnHide').classList.toggle('active', state.hideReadout);
    el('btnHide').textContent = state.hideReadout ? '🙈 Show' : '👁 Hide';
    el('btnPractice').classList.toggle('active', state.isPracticeActive);
    el('btnSound').classList.toggle('active', state.soundEnabled);
    el('btnSound').textContent = state.soundEnabled ? '🔊' : '🔇';

    // Header title & badges
    el('instrumentTitle').textContent = spec.instrumentTitle;
    const badge = el('statusBadge');
    if (state.isLocked) {
      badge.textContent = 'LOCKED';
      badge.className = 'pill pill-red';
    } else if (clamped) {
      badge.textContent =
        state.kind === 'outside'
          ? 'RATCHET CONTACT'
          : state.kind === 'inside'
          ? 'BORE WALL CONTACT'
          : state.kind === 'depth'
          ? 'BOTTOM CONTACT'
          : state.kind === 'dialIndicator'
          ? 'TIP CONTACT'
          : 'JAW CONTACT';
      badge.className = 'pill pill-orange';
    } else {
      badge.className = 'pill hidden';
    }

    el('dragHint').classList.toggle('hidden', spec.usesRods);
    el('dragHint').textContent = spec.isCaliper
      ? 'Drag slider horizontally or scroll • Hold Shift / Micro for fine step'
      : spec.isDialIndicator
      ? 'Drag plunger up/down or scroll • Hold Shift / Micro for fine step • Tap bezel lock'
      : 'Drag or scroll thimble • Hold Shift / Micro for 0.001 step';
    el('rodSelectHeader').classList.toggle('hidden', !spec.usesRods);

    // Loupe visibility & HUD badges
    el('loupeContainer').classList.toggle('hidden', !state.showLoupe);
    el('loupeTitleBadge').textContent =
      spec.kind === 'vernierCaliper'
        ? '🔍 Magnified Vernier Scale Loupe'
        : spec.kind === 'dialCaliper'
        ? '🔍 Magnified Beam & Dial Loupe'
        : spec.kind === 'dialIndicator'
        ? '🔍 Magnified Rev Counter & Main Dial Arc'
        : '🔍 3.5× Optical Scale Loupe';

    const baseBadge = el('loupeBaseBadge');
    if (spec.kind === 'inside') {
      baseBadge.textContent = `Base + Rod: ${spec.formatTotal(spec.baseOffsetRawUnits)}`;
      baseBadge.classList.remove('hidden');
    } else if (spec.kind === 'depth') {
      baseBadge.textContent = `Reversed Scale • Rod +${spec.formatTotal(spec.baseOffsetRawUnits)}`;
      baseBadge.classList.remove('hidden');
    } else {
      baseBadge.classList.add('hidden');
    }

    const vernierBadge = el('loupeVernierBadge');
    if (state.showAlignmentGuides && !state.effectiveReadoutHidden) {
      if (spec.kind === 'vernierCaliper') {
        const addStr =
          spec.system === 'metric'
            ? `+${(breakdown.vernierDivision * 0.02).toFixed(2)} mm`
            : `+${(breakdown.vernierDivision * 0.001).toFixed(3)}"`;
        vernierBadge.textContent = `Vernier Align: Div ${breakdown.vernierDivision} (${addStr})`;
        vernierBadge.classList.remove('hidden');
      } else if (spec.kind === 'dialCaliper' || spec.kind === 'dialIndicator') {
        const addStr =
          spec.system === 'metric'
            ? `+${(breakdown.thimbleDivision * 0.01).toFixed(2)} mm`
            : `+${(breakdown.thimbleDivision * 0.001).toFixed(3)}"`;
        vernierBadge.textContent =
          spec.kind === 'dialIndicator'
            ? `Rev ${breakdown.sleeveMajorCount} • Dial ${breakdown.thimbleDivision} (${addStr})`
            : `Dial: ${breakdown.thimbleDivision} (${addStr})`;
        vernierBadge.classList.remove('hidden');
      } else if (spec.scaleType === 'vernier') {
        const addStr =
          spec.system === 'metric'
            ? `+0.00${breakdown.vernierDivision} mm`
            : `+0.000${breakdown.vernierDivision}"`;
        vernierBadge.textContent = `Vernier ${breakdown.vernierDivision} ↔ Thimble ${breakdown.coincidingThimbleMark} (${addStr})`;
        vernierBadge.classList.remove('hidden');
      } else {
        vernierBadge.classList.add('hidden');
      }
    } else {
      vernierBadge.classList.add('hidden');
    }

    // Slider & Steppers
    const slider = el('rangeSlider');
    slider.max = String(spec.maxRawUnits);
    slider.step = String(spec.stepRawUnits);
    slider.value = String(state.rawUnits);
    slider.disabled = state.isLocked;

    el('sliderMinLabel').textContent = spec.formatTotal(spec.minTotalRawUnits);
    el('sliderMaxLabel').textContent = spec.formatTotal(spec.maxTotalRawUnits);
    const isCalOrInd = spec.isCaliper || spec.isDialIndicator;
    el('revStepLabel').textContent = isCalOrInd
      ? (spec.system === 'metric' ? (spec.isDialIndicator ? '1 Rev (1.00 mm)' : 'Beam (1.0 mm)') : (spec.isDialIndicator ? '1 Rev (0.100")' : 'Beam (0.100")'))
      : `1 Rev (${spec.system === 'metric' ? '0.5 mm' : '0.025"'})`;
    el('divStepLabel').textContent = isCalOrInd
      ? (spec.system === 'metric' ? 'Step (0.10 mm)' : spec.kind === 'vernierCaliper' ? 'Step (0.005")' : 'Step (0.010")')
      : `Thimble (${spec.system === 'metric' ? '0.01 mm' : '0.001"'})`;
    el('vernierStepLabel').textContent = isCalOrInd
      ? `Fine (${spec.resolutionBadge})`
      : `Vernier (${spec.system === 'metric' ? '0.001 mm' : '0.0001"'})`;
    el('vernierStepGroup').classList.toggle('hidden', !isCalOrInd && spec.scaleType !== 'vernier');

    ['btnRevMinus', 'btnRevPlus', 'btnDivMinus', 'btnDivPlus', 'btnVernierMinus', 'btnVernierPlus', 'btnDirectSet', 'btnZero'].forEach(
      (id) => { el(id).disabled = state.isLocked; }
    );
    el('btnZero').textContent = state.kind === 'depth' ? 'Flush' : state.kind === 'inside' ? 'Min' : 'Zero';
    el('jumpGroup').classList.toggle('hidden', state.isPracticeActive && state.practiceKind === 'readScale');

    // Readout Card
    el('readoutHeading').textContent =
      state.kind === 'outside'
        ? 'Outside Measurement'
        : state.kind === 'inside'
        ? 'Inside Bore Diameter'
        : state.kind === 'depth'
        ? 'Depth Measurement'
        : state.kind === 'vernierCaliper'
        ? 'Vernier Caliper Reading'
        : state.kind === 'dialCaliper'
        ? 'Dial Caliper Reading'
        : 'Dial Indicator Lift';
    el('resPill').textContent = spec.resolutionBadge;
    if (state.effectiveReadoutHidden) {
      el('readoutValue').textContent = state.system === 'metric' ? '•••.••• mm' : '•.••••"';
      el('secondaryValue').textContent = state.isPracticeActive ? 'Submit reading above' : 'Hidden for self-testing';
      el('contactLabel').textContent = '';
    } else {
      el('readoutValue').textContent = breakdown.formattedTotal;
      el('secondaryValue').textContent = `⇄ ${breakdown.formattedSecondary}`;
      el('contactLabel').textContent = clamped
        ? state.kind === 'outside'
          ? '✓ Contact'
          : state.kind === 'inside'
          ? '✓ Bore Contact'
          : state.kind === 'depth'
          ? '✓ Bottom Contact'
          : state.kind === 'dialIndicator'
          ? '✓ Tip Contact'
          : '✓ Jaw Contact'
        : '';
    }

    // Breakdown Card
    el('chkGuides').checked = state.showAlignmentGuides;
    const bBody = el('breakdownBody');
    if (state.effectiveReadoutHidden) {
      bBody.innerHTML = `<div class="hint-text">Reading breakdown is hidden while testing.</div>`;
    } else {
      bBody.innerHTML =
        breakdown.components
          .map(
            (c) => `
        <div class="breakdown-row">
          <span class="dot dot-${c.accent}"></span>
          <div class="breakdown-meta">
            <div class="breakdown-title">${c.title}</div>
            <div class="breakdown-detail">${c.detail}</div>
          </div>
          <span class="breakdown-val val-${c.accent}">${c.formattedValue}</span>
        </div>`
          )
          .join('') +
        `<div class="divider"></div>
         <div class="row-between">
           <strong style="font-size:12px;">Total</strong>
           <strong style="font-family:var(--mono);font-size:13.5px;">${breakdown.formattedTotal}</strong>
         </div>`;
    }

    // Extension / Depth Rod & Workpiece Cards
    populateSelects();
    el('rodCard').classList.toggle('hidden', !spec.usesRods);
    el('rodCardHeading').textContent = state.kind === 'depth' ? 'Interchangeable Depth Rods' : 'Extension Rod Set';
    el('rodCardHint').textContent =
      state.kind === 'depth'
        ? 'Depth micrometers use interchangeable rods (0–150 mm / 0–6") and a REVERSED sleeve scale covered by the thimble as depth increases.'
        : 'Tubular inside micrometers add the head minimum + attached extension rod to the sleeve & thimble reading.';
    el('rodRangeLabel').textContent = spec.rangeBadge;

    el('workpieceCard').classList.toggle('hidden', state.isPracticeActive);
    el('workpieceHeading').textContent =
      state.kind === 'inside'
        ? 'Internal Bore / Ring Gage'
        : state.kind === 'depth'
        ? 'Blind Hole / Step Block'
        : state.kind === 'dialIndicator'
        ? 'Surface Gage / Step Block'
        : 'Workpiece / Gage Part';
    el('btnRemovePart').classList.toggle('hidden', !state.activeWorkpiece);
    const clampBtn = el('btnClampPart');
    clampBtn.classList.toggle('hidden', !state.activeWorkpiece);
    clampBtn.textContent =
      state.kind === 'inside'
        ? 'Expand to Bore Wall'
        : state.kind === 'depth'
        ? 'Plunge Rod to Bottom'
        : state.kind === 'dialIndicator'
        ? 'Seat Tip on Gage Block'
        : spec.isCaliper
        ? 'Close Jaws onto Part'
        : 'Clamp Ratchet to Part';
    clampBtn.disabled = clamped || state.isLocked;

    const mHint = el('mysteryHint');
    if (state.activeWorkpiece && state.activeWorkpiece.isMystery) {
      mHint.textContent =
        state.kind === 'inside'
          ? 'Expand outward until both tips touch the bore walls, then read Base + Rod + Scale!'
          : state.kind === 'depth'
          ? 'Plunge the depth rod until it touches the floor, then read Rod Offset + Covered Reversed Scale!'
          : state.kind === 'vernierCaliper'
          ? 'Slide the jaws snugly onto the part, then read the main beam + coinciding vernier line!'
          : state.kind === 'dialCaliper'
          ? 'Slide the jaws snugly onto the part, then read the main beam edge + dial needle!'
          : state.kind === 'dialIndicator'
          ? 'Seat the carbide ball on the gage block, then read Revolution Counter + Main Dial Hand!'
          : 'Close the spindle until the ratchet stops, then read the micrometer scale!';
      mHint.classList.remove('hidden');
    } else {
      mHint.classList.add('hidden');
    }

    // Practice Card
    el('practiceCard').classList.toggle('hidden', !state.isPracticeActive);
    if (state.isPracticeActive) {
      el('quizScore').textContent = `${state.quizCorrectCount}/${state.quizAttemptCount} • 🔥 ${state.quizStreak}`;
      el('btnQuizRead').classList.toggle('active', state.practiceKind === 'readScale');
      el('btnQuizDial').classList.toggle('active', state.practiceKind === 'dialTarget');
      el('quizReadSection').classList.toggle('hidden', state.practiceKind !== 'readScale');
      el('quizDialSection').classList.toggle('hidden', state.practiceKind !== 'dialTarget');
      el('quizUnitLabel').textContent = state.system === 'metric' ? 'mm' : 'in';

      const exHead = spec.isCaliper
        ? (state.system === 'metric' ? 34680 : 13680)
        : spec.isDialIndicator
        ? 3640
        : (state.system === 'metric' ? 12345 : 3748);
      el('quizInput').placeholder = spec.formatHead(exHead, false);
      el('quizPromptText').textContent =
        state.kind === 'inside'
          ? `Remember to add Base + Rod (${spec.formatTotal(spec.baseOffsetRawUnits)})!`
          : state.kind === 'depth'
          ? `Reversed scale! Read the last COVERED mark + Rod Offset (${spec.formatTotal(spec.baseOffsetRawUnits)}) + thimble${state.scaleType === 'vernier' ? ' + vernier' : ''}.`
          : state.kind === 'vernierCaliper'
          ? 'Read the main beam at the Vernier 0-mark, then add the exact coinciding Vernier line!'
          : state.kind === 'dialCaliper'
          ? 'Read the last passed beam division at the slider edge, then add the dial needle reading!'
          : state.kind === 'dialIndicator'
          ? 'Read the small Revolution Counter sub-dial first, then add the large Main Dial hand!'
          : `Inspect the sleeve, thimble${state.scaleType === 'vernier' ? ', and vernier lines' : ''} and enter the exact reading:`;
      el('quizTargetDisplay').textContent = spec.formatHead(state.practiceTargetRawUnits);

      const banner = el('quizEvalBanner');
      if (state.lastEvaluation) {
        banner.textContent = state.lastEvaluation.message;
        banner.className = `eval-banner ${state.lastEvaluation.isCorrect ? 'eval-pass' : 'eval-fail'}`;
      } else {
        banner.className = 'eval-banner hidden';
      }
    }

    // How to Read Card
    let howTo;
    if (state.kind === 'vernierCaliper') {
      howTo =
        state.system === 'metric'
          ? '1. Read the last whole millimeter mark to the LEFT of the Vernier 0-line.\n2. Find the single Vernier mark (0–10) aligned collinearly with a beam line.\n3. Add that Vernier division (each small tick = 0.02 mm; numbered = 0.10 mm).'
          : '1. Read whole inches, 0.100" tenths, and 0.025" subdivisions LEFT of the Vernier 0-line.\n2. Find the single Vernier mark (0–25) aligned collinearly with a beam line.\n3. Add that Vernier number × 0.001".';
    } else if (state.kind === 'dialCaliper') {
      howTo =
        state.system === 'metric'
          ? '1. Read the last whole millimeter mark exposed LEFT of the slider reference edge.\n2. Read the circular dial needle (0–100; 1 full turn = 1.00 mm, each tick = 0.01 mm).\n3. Add Beam mm + Dial (× 0.01 mm).'
          : '1. Read whole inches and 0.100" tenths exposed LEFT of the slider reference edge.\n2. Read the circular dial needle (0–100; 1 full turn = 0.100", each tick = 0.001").\n3. Add Beam + Dial (× 0.001").';
    } else if (state.kind === 'dialIndicator') {
      howTo =
        state.system === 'metric'
          ? '1. Read the small Revolution Counter sub-dial (0–10; each whole number = 1.00 mm of plunger lift).\n2. Read the large Main Dial hand (0–100; each tick = 0.01 mm).\n3. Add Revolution Counter + Main Dial (e.g., 3 rev + 64 = 3.64 mm).'
          : '1. Read the small Revolution Counter sub-dial (0–10; each whole number = 0.100" of plunger lift).\n2. Read the large Main Dial hand (0–100; each tick = 0.001").\n3. Add Revolution Counter + Main Dial (e.g., 3 rev + 68 = 0.368").';
    } else {
      const basePrefix =
        state.kind === 'inside'
          ? `0. Start with Base Head + Extension Rod (${spec.formatTotal(spec.baseOffsetRawUnits)}).\n`
          : state.kind === 'depth'
          ? `0. REVERSED SCALE: Start with Depth Rod Offset (${spec.formatTotal(spec.baseOffsetRawUnits)}), and read marks COVERED by the thimble (0 → max from right to left).\n`
          : '';
      let steps;
      if (state.system === 'metric' && state.scaleType === 'standard') {
        steps =
          '1. Read whole millimeters (1 mm) on the sleeve.\n2. Check if a 0.5 mm mark is present.\n3. Add the thimble mark aligned with the datum (× 0.01 mm).';
      } else if (state.system === 'metric') {
        steps =
          '1. Read whole mm and 0.5 mm marks below the datum line.\n2. Read the thimble mark at or just below the datum (× 0.01 mm).\n3. Find which upper Vernier line (0–9) aligns collinearly with ANY thimble line (× 0.001 mm).';
      } else if (state.scaleType === 'standard') {
        steps =
          '1. Read numbered major divisions on the sleeve (each = 0.100").\n2. Count minor subdivisions past it (each = 0.025").\n3. Add the thimble graduation aligned with the datum (× 0.001").';
      } else {
        steps =
          '1. Read major (0.100") and minor (0.025") marks below the datum.\n2. Read the thimble mark at or just below the datum (× 0.001").\n3. Find which upper Vernier line (0–9) aligns collinearly with ANY thimble line (× 0.0001").';
      }
      howTo = basePrefix + steps;
    }
    el('howToReadBody').textContent = howTo;

    renderCanvases();
  }

  // ==================== POINTER / TOUCH / WHEEL INTERACTION ====================

  function bindCanvasGestures() {
    const mainCanvas = el('micrometerCanvas');
    let dragInfo = null;

    mainCanvas.addEventListener('pointerdown', (e) => {
      Sound.ensureContext();
      mainCanvas.setPointerCapture(e.pointerId);
      const rect = mainCanvas.getBoundingClientRect();
      const onLock = Renderer.isPointOnLockNut(e.clientX, e.clientY, rect, state);
      dragInfo = {
        pointerId: e.pointerId,
        startX: e.clientX,
        startY: e.clientY,
        lastX: e.clientX,
        lastY: e.clientY,
        onLock,
        moved: 0,
      };
      state.dragAccumulator = 0;
    });

    mainCanvas.addEventListener('pointermove', (e) => {
      if (!dragInfo || dragInfo.pointerId !== e.pointerId) return;
      const dx = e.clientX - dragInfo.lastX;
      const dy = e.clientY - dragInfo.lastY;
      dragInfo.lastX = e.clientX;
      dragInfo.lastY = e.clientY;
      dragInfo.moved += Math.hypot(dx, dy);

      if (dragInfo.onLock && dragInfo.moved < 8) return;

      const rect = mainCanvas.getBoundingClientRect();
      const layout = Renderer.computeLayout(rect.width, rect.height);
      const scale = Math.max(layout.scale, 0.25);
      const micro = e.shiftKey || state.microDragMode;

      let delta;
      if (state.spec.isCaliper) {
        const rawPerPx = state.spec.maxRawUnits / 450;
        const dom = Math.abs(dx) >= Math.abs(dy) ? dx : dy;
        delta = (dom * rawPerPx * (micro ? 0.06 : 1.0)) / scale;
      } else if (state.spec.isDialIndicator) {
        delta = (-dy * (micro ? 3.5 : 22.0)) / scale;
      } else {
        const vSens = micro
          ? state.scaleType === 'vernier' ? 0.22 : 1.0
          : state.system === 'metric' ? 3.8 : 2.2;
        const hSens = micro
          ? state.scaleType === 'vernier' ? 0.5 : 2.0
          : state.system === 'metric' ? 42.0 : 19.0;
        const signedDx = state.kind === 'depth' ? -dx : dx;
        delta = Math.abs(dx) > Math.abs(dy) * 1.4 ? (signedDx * hSens) / scale : (dy * vSens) / scale;
      }
      applyContinuousDelta(delta);
    });

    function endMainDrag(e) {
      if (!dragInfo || dragInfo.pointerId !== e.pointerId) return;
      if (dragInfo.onLock && dragInfo.moved < 8) {
        toggleLock();
      }
      dragInfo = null;
      state.dragAccumulator = 0;
    }

    mainCanvas.addEventListener('pointerup', endMainDrag);
    mainCanvas.addEventListener('pointercancel', endMainDrag);

    mainCanvas.addEventListener(
      'wheel',
      (e) => {
        e.preventDefault();
        const dom = Math.abs(e.deltaY) >= Math.abs(e.deltaX) ? e.deltaY : e.deltaX;
        const micro = e.shiftKey || e.altKey || state.microDragMode;
        const mult = state.spec.isCaliper
          ? (micro ? state.spec.stepRawUnits * 0.12 : state.system === 'metric' ? 14 : 6)
          : state.spec.isDialIndicator
          ? (micro ? 1.5 : 7.5)
          : (micro
            ? state.scaleType === 'vernier' ? 0.08 : 0.35
            : state.system === 'metric' ? 1.1 : 0.65);
        applyContinuousDelta(dom * mult);
      },
      { passive: false }
    );

    // Loupe ultra-fine drag & wheel
    const loupeCanvas = el('loupeCanvas');
    let loupeDragPt = null;
    let loupePid = null;

    loupeCanvas.addEventListener('pointerdown', (e) => {
      Sound.ensureContext();
      loupeCanvas.setPointerCapture(e.pointerId);
      loupePid = e.pointerId;
      loupeDragPt = { x: e.clientX, y: e.clientY };
      state.dragAccumulator = 0;
    });

    loupeCanvas.addEventListener('pointermove', (e) => {
      if (loupePid !== e.pointerId || !loupeDragPt) return;
      const dx = e.clientX - loupeDragPt.x;
      const dy = e.clientY - loupeDragPt.y;
      loupeDragPt = { x: e.clientX, y: e.clientY };
      const micro = e.shiftKey || state.microDragMode;
      if (state.spec.isCaliper) {
        const dom = Math.abs(dx) >= Math.abs(dy) ? dx : dy;
        const factor = micro ? state.spec.stepRawUnits * 0.16 : state.spec.stepRawUnits * 0.85;
        applyContinuousDelta(dom * factor);
      } else if (state.spec.isDialIndicator) {
        applyContinuousDelta(-dy * (micro ? 2.0 : 10.0));
      } else {
        const factor = micro
          ? state.scaleType === 'vernier' ? 0.14 : 0.6
          : state.scaleType === 'vernier' ? 0.48 : 1.5;
        applyContinuousDelta(dy * factor);
      }
    });

    function endLoupeDrag(e) {
      if (loupePid !== e.pointerId) return;
      loupePid = null;
      loupeDragPt = null;
      state.dragAccumulator = 0;
    }

    loupeCanvas.addEventListener('pointerup', endLoupeDrag);
    loupeCanvas.addEventListener('pointercancel', endLoupeDrag);

    loupeCanvas.addEventListener(
      'wheel',
      (e) => {
        e.preventDefault();
        const micro = e.shiftKey || e.altKey || state.microDragMode;
        const dom = Math.abs(e.deltaY) >= Math.abs(e.deltaX) ? e.deltaY : e.deltaX;
        const factor = state.spec.isCaliper
          ? (micro ? state.spec.stepRawUnits * 0.1 : state.spec.stepRawUnits * 0.45)
          : (micro
            ? state.scaleType === 'vernier' ? 0.06 : 0.25
            : state.scaleType === 'vernier' ? 0.25 : 0.8);
        applyContinuousDelta(dom * factor);
      },
      { passive: false }
    );
  }

  function bindUI() {
    el('btnKindOutside').addEventListener('click', () => setKind('outside'));
    el('btnKindInside').addEventListener('click', () => setKind('inside'));
    el('btnKindDepth').addEventListener('click', () => setKind('depth'));
    el('btnKindVernierCal').addEventListener('click', () => setKind('vernierCaliper'));
    el('btnKindDialCal').addEventListener('click', () => setKind('dialCaliper'));
    el('btnKindDialInd').addEventListener('click', () => setKind('dialIndicator'));
    el('btnSysMetric').addEventListener('click', () => setSystem('metric'));
    el('btnSysImperial').addEventListener('click', () => setSystem('imperial'));
    el('btnScaleStandard').addEventListener('click', () => setScaleType('standard'));
    el('btnScaleVernier').addEventListener('click', () => setScaleType('vernier'));

    el('btnMicroDrag').addEventListener('click', () => {
      state.microDragMode = !state.microDragMode;
      renderAll();
    });
    el('btnLock').addEventListener('click', toggleLock);
    el('btnLoupe').addEventListener('click', () => {
      state.showLoupe = !state.showLoupe;
      renderAll();
    });
    el('btnHide').addEventListener('click', () => {
      state.hideReadout = !state.hideReadout;
      renderAll();
    });
    el('btnPractice').addEventListener('click', () => {
      state.isPracticeActive = !state.isPracticeActive;
      if (state.isPracticeActive) {
        startNewPracticeQuestion();
      } else {
        state.lastEvaluation = null;
        if (state.activeWorkpiece && state.activeWorkpiece.isMystery) state.activeWorkpiece = null;
        renderAll();
      }
    });
    el('btnSound').addEventListener('click', () => {
      state.soundEnabled = !state.soundEnabled;
      renderAll();
    });

    el('rangeSlider').addEventListener('input', (e) => {
      setRawUnits(Number(e.target.value), true, false);
    });

    el('btnRevMinus').addEventListener('click', () => setRawUnits(state.rawUnits - state.spec.rawUnitsPerRevolution, true, true));
    el('btnRevPlus').addEventListener('click', () => setRawUnits(state.rawUnits + state.spec.rawUnitsPerRevolution, true, true));
    el('btnDivMinus').addEventListener('click', () => setRawUnits(state.rawUnits - state.spec.rawUnitsPerThimbleDivision, true, true));
    el('btnDivPlus').addEventListener('click', () => setRawUnits(state.rawUnits + state.spec.rawUnitsPerThimbleDivision, true, true));
    el('btnVernierMinus').addEventListener('click', () => setRawUnits(state.rawUnits - state.spec.stepRawUnits, true, true));
    el('btnVernierPlus').addEventListener('click', () => setRawUnits(state.rawUnits + state.spec.stepRawUnits, true, true));

    el('btnDirectSet').addEventListener('click', applyDirectJump);
    el('directInput').addEventListener('keydown', (e) => {
      if (e.key === 'Enter') applyDirectJump();
    });
    el('btnZero').addEventListener('click', zeroMicrometer);

    el('chkGuides').addEventListener('change', (e) => {
      state.showAlignmentGuides = e.target.checked;
      renderAll();
    });

    el('rodSelectHeader').addEventListener('change', (e) => setRodIndex(e.target.value));
    el('rodSelectSidebar').addEventListener('change', (e) => setRodIndex(e.target.value));

    el('workpieceSelect').addEventListener('change', (e) => {
      const val = e.target.value;
      if (!val) {
        selectWorkpiece(null);
      } else if (val === '__mystery__') {
        selectWorkpiece(Core.randomMysteryWorkpiece(state.spec));
      } else {
        const list = Core.presetsForKind(state.kind);
        const found = list.find((p) => p.id === val);
        selectWorkpiece(found || null);
      }
    });

    el('btnRemovePart').addEventListener('click', () => selectWorkpiece(null));
    el('btnClampPart').addEventListener('click', clampToWorkpiece);

    // Practice controls
    el('btnQuizRead').addEventListener('click', () => {
      state.practiceKind = 'readScale';
      startNewPracticeQuestion();
    });
    el('btnQuizDial').addEventListener('click', () => {
      state.practiceKind = 'dialTarget';
      startNewPracticeQuestion();
    });
    el('btnQuizCheck').addEventListener('click', submitPracticeAnswer);
    el('btnQuizNext').addEventListener('click', startNewPracticeQuestion);
    el('quizInput').addEventListener('keydown', (e) => {
      if (e.key === 'Enter') submitPracticeAnswer();
    });

    // Keyboard shortcuts (Windows Ctrl / macOS Cmd)
    window.addEventListener('keydown', (e) => {
      const mod = e.ctrlKey || e.metaKey;
      const inInput = document.activeElement && ['INPUT', 'TEXTAREA', 'SELECT'].includes(document.activeElement.tagName);

      if (mod && e.key.toLowerCase() === 'o') { e.preventDefault(); setKind('outside'); return; }
      if (mod && e.key.toLowerCase() === 'i') { e.preventDefault(); setKind('inside'); return; }
      if (mod && e.key.toLowerCase() === 'd') { e.preventDefault(); setKind('depth'); return; }
      if (mod && e.key === '5') { e.preventDefault(); setKind('vernierCaliper'); return; }
      if (mod && e.key === '6') { e.preventDefault(); setKind('dialCaliper'); return; }
      if (mod && e.key === '7') { e.preventDefault(); setKind('dialIndicator'); return; }
      if (mod && e.key === '1') { e.preventDefault(); setSystem('metric'); setScaleType('standard'); return; }
      if (mod && e.key === '2') { e.preventDefault(); setSystem('metric'); setScaleType('vernier'); return; }
      if (mod && e.key === '3') { e.preventDefault(); setSystem('imperial'); setScaleType('standard'); return; }
      if (mod && e.key === '4') { e.preventDefault(); setSystem('imperial'); setScaleType('vernier'); return; }
      if (mod && e.key.toLowerCase() === 'l') { e.preventDefault(); toggleLock(); return; }
      if (mod && e.key.toLowerCase() === 'e') { e.preventDefault(); state.hideReadout = !state.hideReadout; renderAll(); return; }
      if (mod && e.key === '0') { e.preventDefault(); zeroMicrometer(); return; }

      if (!inInput && e.altKey) {
        if (e.key === 'ArrowUp') {
          e.preventDefault();
          setRawUnits(state.rawUnits + (e.shiftKey ? state.spec.stepRawUnits : 10), true, true);
        } else if (e.key === 'ArrowDown') {
          e.preventDefault();
          setRawUnits(state.rawUnits - (e.shiftKey ? state.spec.stepRawUnits : 10), true, true);
        } else if (e.key === 'ArrowRight') {
          e.preventDefault();
          setRawUnits(state.rawUnits + state.spec.rawUnitsPerRevolution, true, true);
        } else if (e.key === 'ArrowLeft') {
          e.preventDefault();
          setRawUnits(state.rawUnits - state.spec.rawUnitsPerRevolution, true, true);
        }
      }
    });

    // Resize & theme repaint
    window.addEventListener('resize', () => renderCanvases());

    // PWA Install Prompt (Android Chrome / Windows Edge & Chrome)
    let deferredInstallPrompt = null;
    window.addEventListener('beforeinstallprompt', (e) => {
      e.preventDefault();
      deferredInstallPrompt = e;
      el('btnInstall').classList.remove('hidden');
    });
    el('btnInstall').addEventListener('click', async () => {
      if (!deferredInstallPrompt) return;
      deferredInstallPrompt.prompt();
      await deferredInstallPrompt.userChoice;
      deferredInstallPrompt = null;
      el('btnInstall').classList.add('hidden');
    });

    // Register offline Service Worker (when served over http/https)
    if ('serviceWorker' in navigator && /^https?:/.test(window.location.protocol)) {
      navigator.serviceWorker.register('./sw.js').catch(() => {});
    }
  }

  // Expose API for Electron menu IPC bridge if running in Windows desktop wrapper
  window.MicrometerAppAPI = {
    setKind,
    setSystem,
    setScaleType,
    toggleLock,
    zeroMicrometer,
    toggleHideReadout() { state.hideReadout = !state.hideReadout; renderAll(); },
    stepDiv(n) { setRawUnits(state.rawUnits + n * 10, true, true); },
    stepFinest(n) { setRawUnits(state.rawUnits + n * state.spec.stepRawUnits, true, true); },
    stepRev(n) { setRawUnits(state.rawUnits + n * state.spec.rawUnitsPerRevolution, true, true); },
  };

  bindUI();
  bindCanvasGestures();
  renderAll();
})();
