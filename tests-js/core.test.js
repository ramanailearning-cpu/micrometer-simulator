const assert = require('node:assert/strict');
const {
  MicrometerSpec,
  computeBreakdown,
  vernierLineOffset,
  evaluateQuiz,
} = require('../docs/micrometer-core.js');

function test(name, fn) {
  fn();
  console.log(`✔ ${name}`);
}

test('Metric Standard outside boundary (4.99 vs 5.00 vs 25.00)', () => {
  const spec = new MicrometerSpec({ kind: 'outside', system: 'metric', scaleType: 'standard' });
  const b499 = computeBreakdown(spec, 4990);
  assert.equal(b499.sleeveMajorCount, 4);
  assert.equal(b499.sleeveMinorCount, 1);
  assert.equal(b499.thimbleDivision, 49);
  assert.equal(b499.formattedTotal, '4.99 mm');

  const b500 = computeBreakdown(spec, 5000);
  assert.equal(b500.sleeveMajorCount, 5);
  assert.equal(b500.sleeveMinorCount, 0);
  assert.equal(b500.thimbleDivision, 0);
  assert.equal(b500.formattedTotal, '5.00 mm');
});

test('Metric & Imperial Vernier exact collinearity across wraparound', () => {
  const mSpec = new MicrometerSpec({ kind: 'outside', system: 'metric', scaleType: 'vernier' });
  for (const base of [0, 23, 46, 49]) {
    for (let d = 0; d <= 9; d++) {
      const br = computeBreakdown(mSpec, 5000 + base * 10 + d);
      const vOff = vernierLineOffset(br.vernierDivision);
      const tOff = br.thimbleMarkOffset(br.coincidingThimbleMark);
      assert.ok(Math.abs(vOff - tOff) < 1e-9, `Metric mismatch at base=${base} d=${d}`);
    }
  }

  const iSpec = new MicrometerSpec({ kind: 'outside', system: 'imperial', scaleType: 'vernier' });
  for (const base of [0, 12, 21, 24]) {
    for (let d = 0; d <= 9; d++) {
      const br = computeBreakdown(iSpec, 2000 + base * 10 + d);
      const vOff = vernierLineOffset(br.vernierDivision);
      const tOff = br.thimbleMarkOffset(br.coincidingThimbleMark);
      assert.ok(Math.abs(vOff - tOff) < 1e-9, `Imperial mismatch at base=${base} d=${d}`);
    }
  }
});

test('Inside Metric & Imperial extension rods and auto rod selection', () => {
  const mInside = new MicrometerSpec({ kind: 'inside', system: 'metric', scaleType: 'vernier', rodIndex: 2 });
  assert.equal(mInside.rangeBadge, '75–100 mm');
  const mb = computeBreakdown(mInside, 13427);
  assert.equal(mb.formattedTotal, '88.427 mm');
  assert.equal(mb.components[0].accent, 'baseOffset');

  const iInside = new MicrometerSpec({ kind: 'inside', system: 'imperial', scaleType: 'vernier', rodIndex: 2 });
  assert.equal(iInside.rangeBadge, '3–4"');
  const ib = computeBreakdown(iInside, 6245);
  assert.equal(ib.formattedTotal, '3.6245"');

  assert.equal(MicrometerSpec.bestExtensionRodIndex(38.0, 'metric'), 0);
  assert.equal(MicrometerSpec.bestExtensionRodIndex(63.5, 'metric'), 1);
  assert.equal(MicrometerSpec.bestExtensionRodIndex(136.842, 'metric'), 4);
  assert.equal(MicrometerSpec.bestExtensionRodIndex(63.5, 'imperial'), 1);
  assert.equal(MicrometerSpec.bestExtensionRodIndex(114.3, 'imperial'), 3);
});

test('Quiz evaluation for outside and inside readings', () => {
  const insideMetric = new MicrometerSpec({ kind: 'inside', system: 'metric', scaleType: 'vernier', rodIndex: 1 });
  assert.equal(evaluateQuiz('62.347 mm', 12347, insideMetric).isCorrect, true);
  assert.equal(evaluateQuiz('12.347', 12347, insideMetric).errorRawUnits, -50000);
  assert.equal(evaluateQuiz('bad', 12347, insideMetric).userRawUnits, null);
});

test('Depth Metric & Imperial rods, reversed scale, and quiz evaluation', () => {
  const dm0 = new MicrometerSpec({ kind: 'depth', system: 'metric', scaleType: 'vernier', rodIndex: 0 });
  assert.equal(dm0.isReversedSleeveScale, true);
  assert.equal(dm0.rangeBadge, '0–25 mm');
  assert.equal(computeBreakdown(dm0, 4990).formattedTotal, '4.990 mm');

  const dm2 = new MicrometerSpec({ kind: 'depth', system: 'metric', scaleType: 'vernier', rodIndex: 2 });
  assert.equal(dm2.rangeBadge, '50–75 mm');
  const db = computeBreakdown(dm2, 13507);
  assert.equal(db.formattedTotal, '63.507 mm');
  assert.equal(db.components[0].accent, 'baseOffset');

  const di1 = new MicrometerSpec({ kind: 'depth', system: 'imperial', scaleType: 'vernier', rodIndex: 1 });
  assert.equal(di1.rangeBadge, '1–2"');
  assert.equal(computeBreakdown(di1, 3749).formattedTotal, '1.3749"');

  assert.equal(MicrometerSpec.bestExtensionRodIndex(12.5, 'metric', 'depth'), 0);
  assert.equal(MicrometerSpec.bestExtensionRodIndex(25.0, 'metric', 'depth'), 0);
  assert.equal(MicrometerSpec.bestExtensionRodIndex(34.925, 'metric', 'depth'), 1);
  assert.equal(MicrometerSpec.bestExtensionRodIndex(118.435, 'metric', 'depth'), 4);
  assert.equal(MicrometerSpec.bestExtensionRodIndex(88.9, 'imperial', 'depth'), 3);

  assert.equal(evaluateQuiz('63.507 mm', 13507, dm2).isCorrect, true);
  assert.equal(evaluateQuiz('13.507', 13507, dm2).errorRawUnits, -50000);
});

console.log('All JS metrology tests passed!');
