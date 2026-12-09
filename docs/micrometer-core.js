// MicrometerCore — Exact integer-arithmetic metrology engine (1:1 parity with Swift MicrometerCore)
// Supports all 8 configurations: Outside/Inside × Metric/Imperial × Standard/Vernier + 5 Extension Rods.

(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory();
  } else {
    root.MicrometerCore = factory();
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  const EXTENSION_RODS = [0, 1, 2, 3, 4].map((index) => ({
    index,
    baseOffsetRawUnits(system) {
      return system === 'metric' ? (index + 1) * 25000 : (index + 1) * 10000;
    },
    rodLengthRawUnits(system) {
      return system === 'metric' ? index * 25000 : index * 10000;
    },
    rangeLabel(system) {
      if (system === 'metric') {
        const start = (index + 1) * 25;
        return `${start}–${start + 25} mm`;
      }
      const start = index + 1;
      return `${start}–${start + 1}"`;
    },
    rodName(system) {
      if (index === 0) return `Head Only (${this.rangeLabel(system)})`;
      if (system === 'metric') return `+${index * 25} mm Rod (${this.rangeLabel(system)})`;
      return `+${index}" Rod (${this.rangeLabel(system)})`;
    },
    shortStamp(system) {
      if (index === 0) return 'HEAD';
      return system === 'metric' ? `+${index * 25} mm` : `+${index}"`;
    },
  }));

  function getRod(index) {
    const clamped = Math.max(0, Math.min(4, index | 0));
    return EXTENSION_RODS[clamped];
  }

  class MicrometerSpec {
    constructor({ kind = 'outside', system = 'metric', scaleType = 'vernier', rodIndex = 0 } = {}) {
      this.kind = kind;
      this.system = system;
      this.scaleType = scaleType;
      this.extensionRod = getRod(rodIndex);
    }

    get maxRawUnits() {
      return this.system === 'metric' ? 25000 : 10000;
    }

    get baseOffsetRawUnits() {
      return this.kind === 'inside' ? this.extensionRod.baseOffsetRawUnits(this.system) : 0;
    }

    get minTotalRawUnits() {
      return this.baseOffsetRawUnits;
    }

    get maxTotalRawUnits() {
      return this.baseOffsetRawUnits + this.maxRawUnits;
    }

    get stepRawUnits() {
      return this.scaleType === 'vernier' ? 1 : 10;
    }

    get rawUnitsPerRevolution() {
      return this.system === 'metric' ? 500 : 250;
    }

    get thimbleDivisionCount() {
      return this.system === 'metric' ? 50 : 25;
    }

    get rawUnitsPerThimbleDivision() {
      return 10;
    }

    get decimalPlaces() {
      if (this.system === 'metric') return this.scaleType === 'vernier' ? 3 : 2;
      return this.scaleType === 'vernier' ? 4 : 3;
    }

    get rangeBadge() {
      if (this.kind === 'inside') return this.extensionRod.rangeLabel(this.system);
      return this.system === 'metric' ? '0–25 mm' : '0–1"';
    }

    get resolutionBadge() {
      if (this.system === 'metric') return this.scaleType === 'vernier' ? '0.001 mm' : '0.01 mm';
      return this.scaleType === 'vernier' ? '0.0001"' : '0.001"';
    }

    get instrumentTitle() {
      const sys = this.system === 'metric' ? 'Metric' : 'Imperial';
      const scale = this.scaleType === 'vernier' ? 'Vernier ' : '';
      const kindStr = this.kind === 'outside' ? 'Outside' : 'Inside';
      return `${sys} ${scale}${kindStr} Micrometer (${this.rangeBadge})`;
    }

    clampAndSnap(rawUnits) {
      const clamped = Math.min(Math.max(Math.round(rawUnits), 0), this.maxRawUnits);
      if (this.stepRawUnits === 1) return clamped;
      const snapped = Math.round(clamped / this.stepRawUnits) * this.stepRawUnits;
      return Math.min(Math.max(snapped, 0), this.maxRawUnits);
    }

    totalRawUnitsFromHead(headRawUnits) {
      return this.baseOffsetRawUnits + this.clampAndSnap(headRawUnits);
    }

    headRawUnitsFromTotal(totalRawUnits) {
      return this.clampAndSnap(totalRawUnits - this.baseOffsetRawUnits);
    }

    valueFromTotalRawUnits(totalRawUnits) {
      return this.system === 'metric' ? totalRawUnits / 1000 : totalRawUnits / 10000;
    }

    millimetersFromTotalRawUnits(totalRawUnits) {
      return this.system === 'metric' ? totalRawUnits / 1000 : (totalRawUnits / 10000) * 25.4;
    }

    millimetersFromHead(headRawUnits) {
      return this.millimetersFromTotalRawUnits(this.totalRawUnitsFromHead(headRawUnits));
    }

    inchesFromTotalRawUnits(totalRawUnits) {
      return this.system === 'metric' ? (totalRawUnits / 1000) / 25.4 : totalRawUnits / 10000;
    }

    totalRawUnitsFromMillimeters(mm) {
      const raw = this.system === 'metric' ? Math.round(mm * 1000) : Math.round((mm / 25.4) * 10000);
      if (this.stepRawUnits === 1) return Math.max(0, raw);
      return Math.max(0, Math.round(raw / this.stepRawUnits) * this.stepRawUnits);
    }

    rawUnitsFromMillimeters(mm) {
      return this.headRawUnitsFromTotal(this.totalRawUnitsFromMillimeters(mm));
    }

    rawUnitsFromSystemValue(val) {
      const totalRaw = this.system === 'metric' ? Math.round(val * 1000) : Math.round(val * 10000);
      return this.headRawUnitsFromTotal(totalRaw);
    }

    static bestExtensionRodIndex(mm, system) {
      const totalRaw = system === 'metric' ? Math.round(mm * 1000) : Math.round((mm / 25.4) * 10000);
      const span = system === 'metric' ? 25000 : 10000;
      const idx = Math.max(0, Math.min(4, Math.floor((totalRaw - span) / span)));
      if (idx > 0 && totalRaw === (idx + 1) * span) return idx - 1;
      return idx;
    }

    formatTotal(totalRawUnits, includeUnit = true) {
      const val = this.valueFromTotalRawUnits(totalRawUnits);
      const numStr = val.toFixed(this.decimalPlaces);
      if (!includeUnit) return numStr;
      return this.system === 'metric' ? `${numStr} mm` : `${numStr}"`;
    }

    formatHead(headRawUnits, includeUnit = true) {
      return this.formatTotal(this.totalRawUnitsFromHead(headRawUnits), includeUnit);
    }

    formatSecondary(headRawUnits) {
      const total = this.totalRawUnitsFromHead(headRawUnits);
      if (this.system === 'metric') {
        return `${this.inchesFromTotalRawUnits(total).toFixed(4)}"`;
      }
      return `${this.millimetersFromTotalRawUnits(total).toFixed(3)} mm`;
    }
  }

  function vernierLineOffset(lineIndex) {
    return lineIndex * 0.9;
  }

  function computeBreakdown(spec, headRawUnits) {
    const validRaw = spec.clampAndSnap(headRawUnits);
    const totalRaw = spec.totalRawUnitsFromHead(validRaw);
    const places = spec.decimalPlaces;
    const components = [];

    if (spec.kind === 'inside') {
      const offsetVal = spec.valueFromTotalRawUnits(spec.baseOffsetRawUnits);
      const unit = spec.system === 'metric' ? ' mm' : '"';
      const detail =
        spec.extensionRod.index === 0
          ? 'Micrometer head minimum'
          : `Head (${spec.system === 'metric' ? '25 mm' : '1"'}) ${spec.extensionRod.shortStamp(spec.system)} rod`;
      components.push({
        id: 'base',
        title: 'Base Head + Rod',
        detail,
        formattedValue: `${offsetVal.toFixed(places)}${unit}`,
        accent: 'baseOffset',
      });
    }

    let sleeveMajorCount = 0;
    let sleeveMinorCount = 0;
    let thimbleDivision = 0;
    let vernierDivision = 0;

    if (spec.system === 'metric') {
      const halfMmTotal = Math.floor(validRaw / 500);
      sleeveMajorCount = Math.floor(halfMmTotal / 2);
      sleeveMinorCount = halfMmTotal % 2;
      const rem = validRaw % 500;
      thimbleDivision = Math.floor(rem / 10);
      vernierDivision = spec.scaleType === 'vernier' ? rem % 10 : 0;

      components.push(
        {
          id: 'major',
          title: 'Sleeve Main (1 mm)',
          detail: `${sleeveMajorCount} × 1.0 mm`,
          formattedValue: `${sleeveMajorCount.toFixed(places)} mm`,
          accent: 'sleeveMajor',
        },
        {
          id: 'minor',
          title: 'Sleeve Half (0.5 mm)',
          detail: sleeveMinorCount === 1 ? 'Visible (+0.5 mm)' : 'Not visible',
          formattedValue: `${(sleeveMinorCount * 0.5).toFixed(places)} mm`,
          accent: 'sleeveMinor',
        },
        {
          id: 'thimble',
          title: 'Thimble (0.01 mm)',
          detail: `${thimbleDivision} × 0.01 mm`,
          formattedValue: `${(thimbleDivision * 0.01).toFixed(places)} mm`,
          accent: 'thimble',
        }
      );

      if (spec.scaleType === 'vernier') {
        const coinciding = (thimbleDivision + vernierDivision) % 50;
        components.push({
          id: 'vernier',
          title: 'Vernier (0.001 mm)',
          detail: `Line ${vernierDivision} ↔ Thimble ${coinciding}`,
          formattedValue: `${(vernierDivision * 0.001).toFixed(3)} mm`,
          accent: 'vernier',
        });
      }
    } else {
      sleeveMajorCount = Math.floor(validRaw / 1000);
      const remAfterTenth = validRaw % 1000;
      sleeveMinorCount = Math.floor(remAfterTenth / 250);
      const remAfterQuarter = remAfterTenth % 250;
      thimbleDivision = Math.floor(remAfterQuarter / 10);
      vernierDivision = spec.scaleType === 'vernier' ? remAfterQuarter % 10 : 0;

      components.push(
        {
          id: 'major',
          title: 'Sleeve Major (0.100")',
          detail: `${sleeveMajorCount} × 0.100"`,
          formattedValue: `${(sleeveMajorCount * 0.1).toFixed(places)}"`,
          accent: 'sleeveMajor',
        },
        {
          id: 'minor',
          title: 'Sleeve Sub (0.025")',
          detail: `${sleeveMinorCount} × 0.025"`,
          formattedValue: `${(sleeveMinorCount * 0.025).toFixed(places)}"`,
          accent: 'sleeveMinor',
        },
        {
          id: 'thimble',
          title: 'Thimble (0.001")',
          detail: `${thimbleDivision} × 0.001"`,
          formattedValue: `${(thimbleDivision * 0.001).toFixed(places)}"`,
          accent: 'thimble',
        }
      );

      if (spec.scaleType === 'vernier') {
        const coinciding = (thimbleDivision + vernierDivision) % 25;
        components.push({
          id: 'vernier',
          title: 'Vernier (0.0001")',
          detail: `Line ${vernierDivision} ↔ Thimble ${coinciding}`,
          formattedValue: `${(vernierDivision * 0.0001).toFixed(4)}"`,
          accent: 'vernier',
        });
      }
    }

    const exactThimblePosition = thimbleDivision + vernierDivision / 10;
    const count = spec.thimbleDivisionCount;
    const coincidingThimbleMark = (thimbleDivision + vernierDivision) % count;

    return {
      spec,
      rawUnits: validRaw,
      totalRawUnits: totalRaw,
      sleeveMajorCount,
      sleeveMinorCount,
      thimbleDivision,
      vernierDivision,
      exactThimblePosition,
      coincidingThimbleMark,
      normalizedOpening: validRaw / spec.maxRawUnits,
      totalRevolutions: validRaw / spec.rawUnitsPerRevolution,
      components,
      formattedTotal: spec.formatTotal(totalRaw, true),
      formattedNumberOnly: spec.formatTotal(totalRaw, false),
      formattedSecondary: spec.formatSecondary(validRaw),
      thimbleMarkOffset(mark) {
        let delta = mark - exactThimblePosition;
        while (delta > count / 2) delta -= count;
        while (delta < -count / 2) delta += count;
        return delta;
      },
    };
  }

  const OUTSIDE_PRESETS = [
    { id: 'gage-10', name: '10 mm Gage Block', thicknessMm: 10.0, material: 'ceramic', kind: 'outside', isMystery: false },
    { id: 'dowel-quarter', name: '1/4" Steel Dowel Pin', thicknessMm: 6.35, material: 'steel', kind: 'outside', isMystery: false },
    { id: 'bearing-half', name: '1/2" Precision Roller', thicknessMm: 12.7, material: 'steel', kind: 'outside', isMystery: false },
    { id: 'brass-spacer', name: 'Brass Spacer Ring', thicknessMm: 15.875, material: 'brass', kind: 'outside', isMystery: false },
    { id: 'copper-bus', name: 'Copper Bar Stock', thicknessMm: 8.437, material: 'copper', kind: 'outside', isMystery: false },
    { id: 'alu-plate', name: 'Anodized Shim Plate', thicknessMm: 18.642, material: 'anodizedAluminum', kind: 'outside', isMystery: false },
  ];

  const INSIDE_PRESETS = [
    { id: 'ring-38', name: '38 mm Master Ring Gage', thicknessMm: 38.0, material: 'ceramic', kind: 'inside', isMystery: false },
    { id: 'bore-42', name: '42.735 mm Bearing Housing', thicknessMm: 42.735, material: 'steel', kind: 'inside', isMystery: false },
    { id: 'bore-63', name: '2.5" Hydraulic Cylinder Bore', thicknessMm: 63.5, material: 'steel', kind: 'inside', isMystery: false },
    { id: 'bore-88', name: '88.420 mm Bronze Bushing Bore', thicknessMm: 88.42, material: 'brass', kind: 'inside', isMystery: false },
    { id: 'bore-114', name: '4.5" Pump Casing Bore', thicknessMm: 114.3, material: 'anodizedAluminum', kind: 'inside', isMystery: false },
    { id: 'bore-136', name: '136.842 mm Engine Liner Bore', thicknessMm: 136.842, material: 'copper', kind: 'inside', isMystery: false },
  ];

  function randomMysteryWorkpiece(spec) {
    const minHead = Math.floor(spec.maxRawUnits * 0.12);
    const maxHead = Math.floor(spec.maxRawUnits * 0.88);
    const raw = spec.clampAndSnap(minHead + Math.floor(Math.random() * (maxHead - minHead + 1)));
    const mats = ['steel', 'brass', 'copper', 'anodizedAluminum'];
    return {
      id: `mystery-${Math.random().toString(36).slice(2, 8)}`,
      name: spec.kind === 'outside' ? 'Mystery Machined Part' : 'Mystery Machined Bore',
      thicknessMm: spec.millimetersFromHead(raw),
      material: mats[Math.floor(Math.random() * mats.length)],
      kind: spec.kind,
      isMystery: true,
    };
  }

  function evaluateQuiz(userInput, expectedHeadRawUnits, spec) {
    const expectedTotal = spec.totalRawUnitsFromHead(expectedHeadRawUnits);
    const cleaned = String(userInput || '')
      .trim()
      .replace(/mm/gi, '')
      .replace(/in/gi, '')
      .replace(/"/g, '')
      .replace(/,/g, '.')
      .trim();

    const parsed = Number(cleaned);
    if (!cleaned || !Number.isFinite(parsed)) {
      return {
        isCorrect: false,
        expectedRawUnits: expectedHeadRawUnits,
        userRawUnits: null,
        errorRawUnits: null,
        message: `Enter a valid number (for example: ${spec.formatTotal(expectedTotal, false)}).`,
      };
    }

    const mult = spec.system === 'metric' ? 1000 : 10000;
    const userTotalRaw = Math.round(parsed * mult);
    const diff = userTotalRaw - expectedTotal;

    if (diff === 0) {
      return {
        isCorrect: true,
        expectedRawUnits: expectedHeadRawUnits,
        userRawUnits: userTotalRaw,
        errorRawUnits: 0,
        message: `Spot on! Exact reading: ${spec.formatTotal(expectedTotal)}.`,
      };
    }

    const sign = diff > 0 ? '+' : '−';
    const absVal = (Math.abs(diff) / mult).toFixed(spec.decimalPlaces);
    const unit = spec.system === 'metric' ? 'mm' : '"';
    return {
      isCorrect: false,
      expectedRawUnits: expectedHeadRawUnits,
      userRawUnits: userTotalRaw,
      errorRawUnits: diff,
      message: `Off by ${sign}${absVal} ${unit}. Actual reading is ${spec.formatTotal(expectedTotal)}.`,
    };
  }

  return {
    EXTENSION_RODS,
    getRod,
    MicrometerSpec,
    vernierLineOffset,
    computeBreakdown,
    OUTSIDE_PRESETS,
    INSIDE_PRESETS,
    randomMysteryWorkpiece,
    evaluateQuiz,
  };
});
