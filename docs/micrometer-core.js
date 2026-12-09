// MicrometerCore — Exact integer-arithmetic metrology engine (1:1 parity with Swift MicrometerCore)
// Supports all 16 configurations: Outside/Inside/Depth Micrometers + Vernier & Dial Calipers (Metric & Imperial).

(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory();
  } else {
    root.MicrometerCore = factory();
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  function isCaliperKind(kind) {
    return kind === 'vernierCaliper' || kind === 'dialCaliper';
  }

  function isDialIndicatorKind(kind) {
    return kind === 'dialIndicator';
  }

  function usesRodsKind(kind) {
    return kind === 'inside' || kind === 'depth';
  }

  function makeRod(index) {
    return {
      index,
      baseOffsetRawUnits(system, kind = 'inside') {
        const span = system === 'metric' ? 25000 : 10000;
        if (kind === 'depth') return Math.min(index, 5) * span;
        if (kind === 'inside') return (Math.min(index, 4) + 1) * span;
        return 0;
      },
      rodLengthRawUnits(system) {
        return system === 'metric' ? index * 25000 : index * 10000;
      },
      rangeLabel(system, kind = 'inside') {
        if (kind === 'outside') return system === 'metric' ? '0–25 mm' : '0–1"';
        if (kind === 'dialIndicator') return system === 'metric' ? '0–10 mm' : '0–1"';
        if (isCaliperKind(kind)) return system === 'metric' ? '0–150 mm' : '0–6"';
        if (kind === 'depth') {
          if (system === 'metric') {
            const start = Math.min(index, 5) * 25;
            return `${start}–${start + 25} mm`;
          }
          const start = Math.min(index, 5);
          return `${start}–${start + 1}"`;
        }
        if (system === 'metric') {
          const start = (Math.min(index, 4) + 1) * 25;
          return `${start}–${start + 25} mm`;
        }
        const start = Math.min(index, 4) + 1;
        return `${start}–${start + 1}"`;
      },
      rodName(system, kind = 'inside') {
        const range = this.rangeLabel(system, kind);
        if (kind === 'depth') return `Rod #${index + 1} (${range})`;
        if (kind === 'inside') {
          if (index === 0) return `Head Only (${range})`;
          return system === 'metric' ? `+${index * 25} mm Rod (${range})` : `+${index}" Rod (${range})`;
        }
        return range;
      },
      shortStamp(system, kind = 'inside') {
        if (kind === 'depth') return this.rangeLabel(system, 'depth');
        if (kind === 'inside') {
          if (index === 0) return 'HEAD';
          return system === 'metric' ? `+${index * 25} mm` : `+${index}"`;
        }
        return '';
      },
    };
  }

  const EXTENSION_RODS = [0, 1, 2, 3, 4].map(makeRod);
  const DEPTH_RODS = [0, 1, 2, 3, 4, 5].map(makeRod);

  function rodsForKind(kind) {
    if (kind === 'depth') return DEPTH_RODS;
    if (kind === 'inside') return EXTENSION_RODS;
    return [EXTENSION_RODS[0]];
  }

  function getRod(index, kind = 'inside') {
    const list = rodsForKind(kind);
    const clamped = Math.max(0, Math.min(list.length - 1, index | 0));
    return list[clamped];
  }

  class MicrometerSpec {
    constructor({ kind = 'outside', system = 'metric', scaleType = 'vernier', rodIndex = 0 } = {}) {
      this.kind = kind;
      this.system = system;
      this.scaleType = scaleType;
      this.extensionRod = getRod(rodIndex, kind);
    }

    get isCaliper() {
      return isCaliperKind(this.kind);
    }

    get isDialIndicator() {
      return isDialIndicatorKind(this.kind);
    }

    get isMicrometer() {
      return !this.isCaliper && !this.isDialIndicator;
    }

    get usesRods() {
      return usesRodsKind(this.kind);
    }

    get isReversedSleeveScale() {
      return this.kind === 'depth';
    }

    get maxRawUnits() {
      if (this.isCaliper) return this.system === 'metric' ? 150000 : 60000;
      if (this.isDialIndicator) return 10000;
      return this.system === 'metric' ? 25000 : 10000;
    }

    get baseOffsetRawUnits() {
      return this.extensionRod.baseOffsetRawUnits(this.system, this.kind);
    }

    get minTotalRawUnits() {
      return this.baseOffsetRawUnits;
    }

    get maxTotalRawUnits() {
      return this.baseOffsetRawUnits + this.maxRawUnits;
    }

    get stepRawUnits() {
      if (this.kind === 'vernierCaliper') return this.system === 'metric' ? 20 : 10;
      if (this.kind === 'dialCaliper' || this.kind === 'dialIndicator') return 10;
      return this.scaleType === 'vernier' ? 1 : 10;
    }

    get rawUnitsPerRevolution() {
      if (this.isCaliper || this.isDialIndicator) return 1000;
      return this.system === 'metric' ? 500 : 250;
    }

    get rawUnitsPerThimbleDivision() {
      if (this.kind === 'vernierCaliper') return this.system === 'metric' ? 100 : 50;
      if (this.kind === 'dialCaliper' || this.kind === 'dialIndicator') return 100;
      return 10;
    }

    get thimbleDivisionCount() {
      if (this.kind === 'dialCaliper' || this.kind === 'dialIndicator') return 100;
      if (this.kind === 'vernierCaliper') return this.system === 'metric' ? 50 : 25;
      return this.system === 'metric' ? 50 : 25;
    }

    get decimalPlaces() {
      if (this.isCaliper || this.isDialIndicator) return this.system === 'metric' ? 2 : 3;
      if (this.system === 'metric') return this.scaleType === 'vernier' ? 3 : 2;
      return this.scaleType === 'vernier' ? 4 : 3;
    }

    get rangeBadge() {
      return this.extensionRod.rangeLabel(this.system, this.kind);
    }

    get resolutionBadge() {
      if (this.kind === 'vernierCaliper') return this.system === 'metric' ? '0.02 mm' : '0.001"';
      if (this.kind === 'dialCaliper' || this.kind === 'dialIndicator') return this.system === 'metric' ? '0.01 mm' : '0.001"';
      if (this.system === 'metric') return this.scaleType === 'vernier' ? '0.001 mm' : '0.01 mm';
      return this.scaleType === 'vernier' ? '0.0001"' : '0.001"';
    }

    get instrumentTitle() {
      const sys = this.system === 'metric' ? 'Metric' : 'Imperial';
      if (this.kind === 'vernierCaliper') return `${sys} Vernier Caliper (${this.rangeBadge})`;
      if (this.kind === 'dialCaliper') return `${sys} Dial Caliper (${this.rangeBadge})`;
      if (this.kind === 'dialIndicator') return `${sys} Dial Indicator (${this.rangeBadge})`;
      const scale = this.scaleType === 'vernier' ? 'Vernier ' : '';
      const kindStr = this.kind === 'outside' ? 'Outside' : this.kind === 'inside' ? 'Inside' : 'Depth';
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

    static bestExtensionRodIndex(mm, system, kind = 'inside') {
      if (!usesRodsKind(kind)) return 0;
      const totalRaw = system === 'metric' ? Math.round(mm * 1000) : Math.round((mm / 25.4) * 10000);
      const span = system === 'metric' ? 25000 : 10000;
      if (kind === 'depth') {
        const idx = Math.max(0, Math.min(5, Math.floor(totalRaw / span)));
        if (idx > 0 && totalRaw === idx * span) return idx - 1;
        return idx;
      }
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
    let components = [];
    let sleeveMajorCount = 0;
    let sleeveMinorCount = 0;
    let thimbleDivision = 0;
    let vernierDivision = 0;

    if (spec.kind === 'vernierCaliper') {
      if (spec.system === 'metric') {
        sleeveMajorCount = Math.floor(validRaw / 1000);
        vernierDivision = Math.floor((validRaw % 1000) / 20);
        const alignedMm = sleeveMajorCount + vernierDivision;
        components = [
          {
            id: 'major',
            title: 'Main Beam (1 mm)',
            detail: `0-mark past ${sleeveMajorCount} mm`,
            formattedValue: `${sleeveMajorCount.toFixed(2)} mm`,
            accent: 'sleeveMajor',
          },
          {
            id: 'vernier',
            title: 'Vernier Scale (0.02 mm)',
            detail: `Div ${vernierDivision} (${(vernierDivision * 0.02).toFixed(2)}) ↔ ${alignedMm} mm`,
            formattedValue: `${(vernierDivision * 0.02).toFixed(2)} mm`,
            accent: 'vernier',
          },
        ];
      } else {
        sleeveMajorCount = Math.floor(validRaw / 10000);
        const remInch = validRaw % 10000;
        const tenths = Math.floor(remInch / 1000);
        const remTenth = remInch % 1000;
        const quarters = Math.floor(remTenth / 250);
        sleeveMinorCount = tenths * 4 + quarters;
        vernierDivision = Math.floor((remTenth % 250) / 10);
        components = [
          {
            id: 'major',
            title: 'Main Beam (1.000")',
            detail: `${sleeveMajorCount} × 1.000"`,
            formattedValue: `${sleeveMajorCount.toFixed(3)}"`,
            accent: 'sleeveMajor',
          },
          {
            id: 'minor-tenth',
            title: 'Beam Tenths (0.100")',
            detail: `${tenths} × 0.100"`,
            formattedValue: `${(tenths * 0.1).toFixed(3)}"`,
            accent: 'sleeveMinor',
          },
          {
            id: 'minor-qtr',
            title: 'Beam Sub (0.025")',
            detail: `${quarters} × 0.025"`,
            formattedValue: `${(quarters * 0.025).toFixed(3)}"`,
            accent: 'thimble',
          },
          {
            id: 'vernier',
            title: 'Vernier Scale (0.001")',
            detail: `Line ${vernierDivision} × 0.001"`,
            formattedValue: `${(vernierDivision * 0.001).toFixed(3)}"`,
            accent: 'vernier',
          },
        ];
      }
    } else if (spec.kind === 'dialCaliper') {
      if (spec.system === 'metric') {
        sleeveMajorCount = Math.floor(validRaw / 1000);
        thimbleDivision = Math.floor((validRaw % 1000) / 10);
        components = [
          {
            id: 'major',
            title: 'Main Beam (1 mm)',
            detail: `Edge past ${sleeveMajorCount} mm`,
            formattedValue: `${sleeveMajorCount.toFixed(2)} mm`,
            accent: 'sleeveMajor',
          },
          {
            id: 'dial',
            title: 'Dial Needle (0.01 mm)',
            detail: `Needle at ${thimbleDivision} × 0.01 mm`,
            formattedValue: `${(thimbleDivision * 0.01).toFixed(2)} mm`,
            accent: 'vernier',
          },
        ];
      } else {
        sleeveMajorCount = Math.floor(validRaw / 10000);
        const remInch = validRaw % 10000;
        sleeveMinorCount = Math.floor(remInch / 1000);
        thimbleDivision = Math.floor((remInch % 1000) / 10);
        components = [
          {
            id: 'major',
            title: 'Main Beam (1.000")',
            detail: `${sleeveMajorCount} × 1.000"`,
            formattedValue: `${sleeveMajorCount.toFixed(3)}"`,
            accent: 'sleeveMajor',
          },
          {
            id: 'minor',
            title: 'Beam Tenths (0.100")',
            detail: `${sleeveMinorCount} × 0.100"`,
            formattedValue: `${(sleeveMinorCount * 0.1).toFixed(3)}"`,
            accent: 'sleeveMinor',
          },
          {
            id: 'dial',
            title: 'Dial Needle (0.001")',
            detail: `Needle at ${thimbleDivision} × 0.001"`,
            formattedValue: `${(thimbleDivision * 0.001).toFixed(3)}"`,
            accent: 'vernier',
          },
        ];
      }
    } else if (spec.kind === 'dialIndicator') {
      sleeveMajorCount = Math.floor(validRaw / 1000);
      thimbleDivision = Math.floor((validRaw % 1000) / 10);
      if (spec.system === 'metric') {
        components = [
          {
            id: 'rev',
            title: 'Rev Counter (1.00 mm)',
            detail: `${sleeveMajorCount} full rev × 1.00 mm`,
            formattedValue: `${sleeveMajorCount.toFixed(2)} mm`,
            accent: 'sleeveMajor',
          },
          {
            id: 'dial',
            title: 'Main Dial (0.01 mm)',
            detail: `Hand at ${thimbleDivision} × 0.01 mm`,
            formattedValue: `${(thimbleDivision * 0.01).toFixed(2)} mm`,
            accent: 'vernier',
          },
        ];
      } else {
        components = [
          {
            id: 'rev',
            title: 'Rev Counter (0.100")',
            detail: `${sleeveMajorCount} full rev × 0.100"`,
            formattedValue: `${(sleeveMajorCount * 0.1).toFixed(3)}"`,
            accent: 'sleeveMajor',
          },
          {
            id: 'dial',
            title: 'Main Dial (0.001")',
            detail: `Hand at ${thimbleDivision} × 0.001"`,
            formattedValue: `${(thimbleDivision * 0.001).toFixed(3)}"`,
            accent: 'vernier',
          },
        ];
      }
    } else {
      if (spec.kind === 'inside') {
        const offsetVal = spec.valueFromTotalRawUnits(spec.baseOffsetRawUnits);
        const unit = spec.system === 'metric' ? ' mm' : '"';
        const detail =
          spec.extensionRod.index === 0
            ? 'Micrometer head minimum'
            : `Head (${spec.system === 'metric' ? '25 mm' : '1"'}) ${spec.extensionRod.shortStamp(spec.system, 'inside')} rod`;
        components.push({
          id: 'base',
          title: 'Base Head + Rod',
          detail,
          formattedValue: `${offsetVal.toFixed(places)}${unit}`,
          accent: 'baseOffset',
        });
      } else if (spec.kind === 'depth') {
        const offsetVal = spec.valueFromTotalRawUnits(spec.baseOffsetRawUnits);
        const unit = spec.system === 'metric' ? ' mm' : '"';
        components.push({
          id: 'base',
          title: 'Depth Rod Offset',
          detail: `Rod #${spec.extensionRod.index + 1} (${spec.rangeBadge})`,
          formattedValue: `${offsetVal.toFixed(places)}${unit}`,
          accent: 'baseOffset',
        });
      }

      const coveredHint = spec.kind === 'depth' ? ' covered' : '';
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
            title: spec.kind === 'depth' ? 'Sleeve Covered (1 mm)' : 'Sleeve Main (1 mm)',
            detail: `${sleeveMajorCount} × 1.0 mm${coveredHint}`,
            formattedValue: `${sleeveMajorCount.toFixed(places)} mm`,
            accent: 'sleeveMajor',
          },
          {
            id: 'minor',
            title: 'Sleeve Half (0.5 mm)',
            detail:
              sleeveMinorCount === 1
                ? spec.kind === 'depth' ? 'Covered (+0.5 mm)' : 'Visible (+0.5 mm)'
                : spec.kind === 'depth' ? 'Still exposed' : 'Not visible',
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
            title: spec.kind === 'depth' ? 'Sleeve Covered (0.100")' : 'Sleeve Major (0.100")',
            detail: `${sleeveMajorCount} × 0.100"${coveredHint}`,
            formattedValue: `${(sleeveMajorCount * 0.1).toFixed(places)}"`,
            accent: 'sleeveMajor',
          },
          {
            id: 'minor',
            title: 'Sleeve Sub (0.025")',
            detail: `${sleeveMinorCount} × 0.025"${coveredHint}`,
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
    }

    const exactThimblePosition = (spec.isCaliper || spec.isDialIndicator) ? thimbleDivision : thimbleDivision + vernierDivision / 10;
    const count = spec.thimbleDivisionCount;
    let coincidingThimbleMark;
    if (spec.kind === 'vernierCaliper') {
      coincidingThimbleMark =
        spec.system === 'metric'
          ? sleeveMajorCount + vernierDivision
          : sleeveMajorCount * 40 + sleeveMinorCount + 2 * vernierDivision;
    } else {
      coincidingThimbleMark = (thimbleDivision + vernierDivision) % count;
    }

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
      caliperVernierMarkPosition(k) {
        const baseVal = spec.valueFromTotalRawUnits(totalRaw);
        return spec.system === 'metric' ? baseVal + k * 0.98 : baseVal + k * 0.049;
      },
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

  const DEPTH_PRESETS = [
    { id: 'step-12', name: '12.500 mm Precision Step Block', thicknessMm: 12.5, material: 'ceramic', kind: 'depth', isMystery: false },
    { id: 'cbore-18', name: '18.742 mm Blind Counterbore', thicknessMm: 18.742, material: 'steel', kind: 'depth', isMystery: false },
    { id: 'slot-34', name: '1-3/8" Machined Keyway Slot', thicknessMm: 34.925, material: 'steel', kind: 'depth', isMystery: false },
    { id: 'pocket-63', name: '2.5" Mold Cavity Pocket', thicknessMm: 63.5, material: 'brass', kind: 'depth', isMystery: false },
    { id: 'manifold-88', name: '3.5" Valve Manifold Bore', thicknessMm: 88.9, material: 'anodizedAluminum', kind: 'depth', isMystery: false },
    { id: 'blind-118', name: '118.435 mm Deep Blind Hole', thicknessMm: 118.435, material: 'copper', kind: 'depth', isMystery: false },
  ];

  function caliperPresets(kind) {
    return [
      { id: 'cal-25', name: '1" (25.40 mm) 1-2-3 Block', thicknessMm: 25.4, material: 'steel', kind, isMystery: false },
      { id: 'cal-38', name: '38.64 mm Brass Coupling', thicknessMm: 38.64, material: 'brass', kind, isMystery: false },
      { id: 'cal-50', name: '2" (50.80 mm) Gage Block', thicknessMm: 50.8, material: 'ceramic', kind, isMystery: false },
      { id: 'cal-76', name: '3" (76.20 mm) Aluminum Bar', thicknessMm: 76.2, material: 'anodizedAluminum', kind, isMystery: false },
      { id: 'cal-94', name: '94.36 mm Copper Busbar', thicknessMm: 94.36, material: 'copper', kind, isMystery: false },
      { id: 'cal-118', name: '118.72 mm Machined Flange', thicknessMm: 118.72, material: 'steel', kind, isMystery: false },
    ];
  }

  const DIAL_INDICATOR_PRESETS = [
    { id: 'ind-125', name: '1.25 mm Precision Shim', thicknessMm: 1.25, material: 'steel', kind: 'dialIndicator', isMystery: false },
    { id: 'ind-254', name: '0.100" (2.54 mm) Master Block', thicknessMm: 2.54, material: 'ceramic', kind: 'dialIndicator', isMystery: false },
    { id: 'ind-368', name: '3.68 mm Machined Step', thicknessMm: 3.68, material: 'brass', kind: 'dialIndicator', isMystery: false },
    { id: 'ind-500', name: '5.00 mm Ceramic Gage Block', thicknessMm: 5.0, material: 'ceramic', kind: 'dialIndicator', isMystery: false },
    { id: 'ind-635', name: '1/4" (6.35 mm) Parallels Step', thicknessMm: 6.35, material: 'anodizedAluminum', kind: 'dialIndicator', isMystery: false },
    { id: 'ind-842', name: '8.42 mm Cam Lobe Lift', thicknessMm: 8.42, material: 'copper', kind: 'dialIndicator', isMystery: false },
  ];

  function presetsForKind(kind) {
    if (kind === 'inside') return INSIDE_PRESETS;
    if (kind === 'depth') return DEPTH_PRESETS;
    if (isCaliperKind(kind)) return caliperPresets(kind);
    if (kind === 'dialIndicator') return DIAL_INDICATOR_PRESETS;
    return OUTSIDE_PRESETS;
  }

  function randomMysteryWorkpiece(spec) {
    const minHead = Math.floor(spec.maxRawUnits * 0.08);
    const maxHead = Math.floor(spec.maxRawUnits * 0.85);
    const raw = spec.clampAndSnap(minHead + Math.floor(Math.random() * (maxHead - minHead + 1)));
    const mats = ['steel', 'brass', 'copper', 'anodizedAluminum'];
    const name =
      spec.kind === 'inside'
        ? 'Mystery Machined Bore'
        : spec.kind === 'depth'
        ? 'Mystery Blind Hole / Step'
        : spec.kind === 'dialIndicator'
        ? 'Mystery Gage Step / Lift'
        : 'Mystery Machined Part';
    return {
      id: `mystery-${Math.random().toString(36).slice(2, 8)}`,
      name,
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
    isCaliperKind,
    isDialIndicatorKind,
    usesRodsKind,
    EXTENSION_RODS,
    DEPTH_RODS,
    rodsForKind,
    getRod,
    MicrometerSpec,
    vernierLineOffset,
    computeBreakdown,
    OUTSIDE_PRESETS,
    INSIDE_PRESETS,
    DEPTH_PRESETS,
    DIAL_INDICATOR_PRESETS,
    presetsForKind,
    randomMysteryWorkpiece,
    evaluateQuiz,
  };
});
