// High-DPI Retina HTML5 Canvas renderer for:
// 1. Realistic Outside Micrometer (C-Frame) & Tubular Inside Micrometer (Extension Rods + Cutaway Bore)
// 2. 3.5x Optical Scale Loupe (Sleeve + Vernier + Thimble Bevel Junction)

(function (root) {
  'use strict';

  const Core = root.MicrometerCore;
  const DESIGN_W = 960;
  const DESIGN_H = 350;
  const OUTSIDE_AXIS_Y = 122;
  const INSIDE_AXIS_Y = 175;
  const DEPTH_AXIS_Y = 175;
  const ANVIL_FACE_X = 156;
  const DEPTH_BASE_FACE_X = 310;
  const MAX_TRAVEL_PX = 175;
  const LOCK_CENTER_X = 382;
  const SCALE_START_X = 426;
  const SLEEVE_HALF_H = 40;
  const THIMBLE_HALF_H = 48;
  const INSIDE_RIGHT_LEN = 236;

  function roundedRectPath(ctx, x, y, w, h, r) {
    const radius = Math.min(r, w / 2, h / 2);
    ctx.beginPath();
    ctx.moveTo(x + radius, y);
    ctx.arcTo(x + w, y, x + w, y + h, radius);
    ctx.arcTo(x + w, y + h, x, y + h, radius);
    ctx.arcTo(x, y + h, x, y, radius);
    ctx.arcTo(x, y, x + w, y, radius);
    ctx.closePath();
  }

  function makeVerticalGradient(ctx, x, y, h, stops) {
    const grad = ctx.createLinearGradient(x, y, x, y + h);
    const n = stops.length - 1;
    stops.forEach((c, i) => grad.addColorStop(n === 0 ? 0 : i / n, c));
    return grad;
  }

  function materialColors(mat) {
    switch (mat) {
      case 'brass':
        return ['#d1ab4d', '#fae08a', '#b88c33', '#856321'];
      case 'copper':
        return ['#d17d59', '#f5ad8a', '#b05c3d', '#7d3d29'];
      case 'ceramic':
        return ['#383b42', '#616670', '#292b33', '#1c1f24'];
      case 'anodizedAluminum':
        return ['#3d78b8', '#73b0eb', '#2e5e94', '#1f426e'];
      case 'steel':
      default:
        return ['#b8c2cc', '#edf2f7', '#949eab', '#707885'];
    }
  }

  function fillCylinderMetal(ctx, x, y, w, h, radius, style = 'normal') {
    let stops;
    if (style === 'satin') {
      stops = ['#c7ccd4', '#f5f7fa', '#e0e3e8', '#adb3ba', '#80858f'];
    } else if (style === 'shiny') {
      stops = ['#9ea6b3', '#fafcff', '#bdc4d1', '#6b7380', '#adb5c2'];
    } else {
      stops = ['#a8b0ba', '#ebedf2', '#c2c7cf', '#858a94', '#5c616b'];
    }
    roundedRectPath(ctx, x, y, w, h, radius);
    ctx.fillStyle = makeVerticalGradient(ctx, x, y, h, stops);
    ctx.fill();
  }

  function projectedY(u, axisY, spec, halfH) {
    if (spec.scaleType === 'vernier') {
      const datumY = axisY + halfH * 0.44;
      const uCenter = 3.8;
      const anglePerDiv = 0.105;
      const alpha = (u - uCenter) * anglePerDiv;
      if (Math.abs(alpha) >= 1.25) return null;
      const scaleY = halfH * 1.48;
      const yCenter = datumY + Math.sin(-uCenter * anglePerDiv) * scaleY;
      const y = yCenter - Math.sin(alpha) * scaleY;
      const yZero = yCenter - Math.sin(-uCenter * anglePerDiv) * scaleY;
      const correctedY = y - (yZero - datumY);
      if (correctedY < axisY - halfH + 2.5 || correctedY > axisY + halfH - 2.5) return null;
      return { y: correctedY, cosAlpha: Math.cos(alpha) };
    }
    const count = spec.thimbleDivisionCount;
    const phi = u * ((2 * Math.PI) / count);
    if (Math.abs(phi) >= 1.38) return null;
    return { y: axisY - halfH * 0.94 * Math.sin(phi), cosAlpha: Math.cos(phi) };
  }

  function datumLineY(axisY, spec) {
    return spec.scaleType === 'vernier' ? axisY + SLEEVE_HALF_H * 0.44 : axisY;
  }

  function computeLayout(canvasW, canvasH) {
    const scale = Math.min(canvasW / DESIGN_W, canvasH / DESIGN_H);
    return {
      scale,
      originX: (canvasW - DESIGN_W * scale) * 0.5,
      originY: (canvasH - DESIGN_H * scale) * 0.5,
    };
  }

  function isPointOnLockNut(clientX, clientY, canvasRect, kind) {
    const layout = computeLayout(canvasRect.width, canvasRect.height);
    const dx = (clientX - canvasRect.left - layout.originX) / Math.max(layout.scale, 0.001);
    const dy = (clientY - canvasRect.top - layout.originY) / Math.max(layout.scale, 0.001);
    const axisY = kind === 'outside' ? OUTSIDE_AXIS_Y : INSIDE_AXIS_Y;
    return dx >= LOCK_CENTER_X - 28 && dx <= LOCK_CENTER_X + 28 && dy >= axisY - 58 && dy <= axisY + 58;
  }

  // ==================== MAIN INSTRUMENT CANVAS ====================

  function drawMicrometer(canvas, state) {
    const dpr = Math.min(window.devicePixelRatio || 1, 3);
    const rect = canvas.getBoundingClientRect();
    if (rect.width < 10 || rect.height < 10) return;

    const targetW = Math.round(rect.width * dpr);
    const targetH = Math.round(rect.height * dpr);
    if (canvas.width !== targetW || canvas.height !== targetH) {
      canvas.width = targetW;
      canvas.height = targetH;
    }

    const ctx = canvas.getContext('2d');
    ctx.save();
    ctx.scale(dpr, dpr);
    ctx.clearRect(0, 0, rect.width, rect.height);

    const layout = computeLayout(rect.width, rect.height);
    ctx.translate(layout.originX, layout.originY);
    ctx.scale(layout.scale, layout.scale);

    const { breakdown, spec } = state;
    const travel = breakdown.normalizedOpening * MAX_TRAVEL_PX;
    const thimbleEdgeX = SCALE_START_X + travel;
    const axisY = spec.kind === 'outside' ? OUTSIDE_AXIS_Y : (spec.kind === 'depth' ? DEPTH_AXIS_Y : INSIDE_AXIS_Y);

    if (spec.kind === 'outside') {
      const spindleTipX = ANVIL_FACE_X + travel;
      drawOutsideWorkpiece(ctx, state, axisY, spindleTipX);
      drawCFrame(ctx, axisY, spec);
      drawAnvil(ctx, axisY);
      drawSpindle(ctx, axisY, spindleTipX);
      drawLockNut(ctx, axisY, state.isLocked, state.lockWarningPulse);
      drawSleeve(ctx, state, axisY, thimbleEdgeX);
      drawOutsideThimbleAndRatchet(ctx, state, axisY, thimbleEdgeX);
    } else if (spec.kind === 'inside') {
      const leftTipX = spec.extensionRod.index === 0 ? 236 : 94;
      const rightTipX = thimbleEdgeX + INSIDE_RIGHT_LEN;
      drawInsideBoreWorkpiece(ctx, state, axisY, leftTipX, rightTipX);
      drawInsideLeftAssembly(ctx, axisY, leftTipX, spec);
      drawLockNut(ctx, axisY, state.isLocked, state.lockWarningPulse);
      drawSleeve(ctx, state, axisY, thimbleEdgeX);
      drawInsideThimbleAndTip(ctx, state, axisY, thimbleEdgeX);
      drawInsideSpanGuide(ctx, state, axisY, leftTipX, rightTipX);
    } else {
      const depthThimbleEdgeX = SCALE_START_X + (MAX_TRAVEL_PX - travel);
      const rodTipX = DEPTH_BASE_FACE_X - travel;
      drawDepthWorkpiece(ctx, state, axisY, rodTipX);
      drawDepthRod(ctx, state, axisY, rodTipX);
      drawDepthBase(ctx, axisY, spec);
      drawLockNut(ctx, axisY, state.isLocked, state.lockWarningPulse);
      drawSleeve(ctx, state, axisY, depthThimbleEdgeX);
      drawOutsideThimbleAndRatchet(ctx, state, axisY, depthThimbleEdgeX);
      drawDepthSpanGuide(ctx, state, axisY, rodTipX);
    }

    ctx.restore();
  }

  function drawOutsideWorkpiece(ctx, state, axisY, spindleTipX) {
    const wp = state.activeWorkpiece;
    if (!wp || wp.kind !== 'outside') return;
    const spec = state.spec;
    const stopUnits = spec.rawUnitsFromMillimeters(wp.thicknessMm);
    const widthPx = Math.max(6, (stopUnits / spec.maxRawUnits) * MAX_TRAVEL_PX);
    const h = 86;
    const x = ANVIL_FACE_X;
    const y = axisY - h / 2;

    roundedRectPath(ctx, x, y, widthPx, h, 3);
    ctx.fillStyle = makeVerticalGradient(ctx, x, y, h, materialColors(wp.material));
    ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.45)';
    ctx.lineWidth = 1.2;
    ctx.stroke();

    if (Math.abs(spindleTipX - (x + widthPx)) < 1.3) {
      ctx.beginPath();
      ctx.moveTo(x + widthPx, axisY - 14);
      ctx.lineTo(x + widthPx, axisY + 14);
      ctx.strokeStyle = 'rgba(255,149,0,0.92)';
      ctx.lineWidth = 2.6;
      ctx.stroke();
    }

    if (widthPx > 32) {
      ctx.fillStyle =
        wp.material === 'ceramic' || wp.material === 'anodizedAluminum'
          ? 'rgba(255,255,255,0.85)'
          : 'rgba(0,0,0,0.55)';
      ctx.font = wp.isMystery ? '700 18px system-ui, sans-serif' : '700 9px system-ui, sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(wp.isMystery ? '?' : 'PART', x + widthPx / 2, axisY);
    }
  }

  function drawInsideBoreWorkpiece(ctx, state, axisY, leftTipX, rightTipX) {
    const wp = state.activeWorkpiece;
    if (!wp || wp.kind !== 'inside') return;
    const spec = state.spec;
    const stopUnits = spec.rawUnitsFromMillimeters(wp.thicknessMm);
    const stopTravel = (stopUnits / spec.maxRawUnits) * MAX_TRAVEL_PX;
    const boreLeftX = leftTipX;
    const boreRightX = SCALE_START_X + stopTravel + INSIDE_RIGHT_LEN;

    const wallW = 52;
    const boreH = 204;
    const topY = axisY - boreH / 2;
    const botY = axisY + boreH / 2;

    // Cylinder cavity shading
    const cavW = Math.max(40, boreRightX - boreLeftX);
    ctx.fillStyle = makeVerticalGradient(ctx, boreLeftX, topY + 18, boreH - 36, [
      'rgba(0,0,0,0.16)',
      'rgba(0,0,0,0.03)',
      'rgba(255,255,255,0.06)',
      'rgba(0,0,0,0.03)',
      'rgba(0,0,0,0.16)',
    ]);
    ctx.fillRect(boreLeftX, topY + 18, cavW, boreH - 36);

    const leftWallX = Math.max(10, boreLeftX - wallW);
    const walls = [
      { x: leftWallX, y: topY, w: boreLeftX - leftWallX, h: boreH },
      { x: boreRightX, y: topY, w: Math.min(wallW, DESIGN_W - 10 - boreRightX), h: boreH },
    ];

    for (const wall of walls) {
      if (wall.w <= 4) continue;
      roundedRectPath(ctx, wall.x, wall.y, wall.w, wall.h, 4);
      ctx.fillStyle = makeVerticalGradient(ctx, wall.x, wall.y, wall.h, materialColors(wp.material));
      ctx.fill();

      ctx.save();
      roundedRectPath(ctx, wall.x, wall.y, wall.w, wall.h, 4);
      ctx.clip();
      ctx.strokeStyle = 'rgba(0,0,0,0.20)';
      ctx.lineWidth = 1;
      for (let y = wall.y - wall.w; y < wall.y + wall.h + wall.w; y += 11) {
        ctx.beginPath();
        ctx.moveTo(wall.x - 4, y);
        ctx.lineTo(wall.x + wall.w + 4, y + wall.w + 8);
        ctx.stroke();
      }
      ctx.restore();

      roundedRectPath(ctx, wall.x, wall.y, wall.w, wall.h, 4);
      ctx.strokeStyle = 'rgba(0,0,0,0.50)';
      ctx.lineWidth = 1.3;
      ctx.stroke();
    }

    // Dashed top & bottom bore rims
    ctx.save();
    ctx.setLineDash([6, 4]);
    ctx.strokeStyle = 'rgba(128,128,128,0.45)';
    ctx.lineWidth = 1.2;
    ctx.beginPath();
    ctx.moveTo(boreLeftX, topY + 18);
    ctx.lineTo(boreRightX, topY + 18);
    ctx.moveTo(boreLeftX, botY - 18);
    ctx.lineTo(boreRightX, botY - 18);
    ctx.stroke();
    ctx.restore();

    ctx.fillStyle = 'rgba(130,140,155,0.95)';
    ctx.font = '700 10.5px system-ui, sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const title = wp.isMystery ? 'MYSTERY BORE Ø (EXPAND TO CONTACT)' : wp.name.toUpperCase();
    ctx.fillText(title, (boreLeftX + boreRightX) / 2, topY + 8);

    const isContact = Math.abs(rightTipX - boreRightX) < 1.3;
    ctx.beginPath();
    ctx.moveTo(boreLeftX, axisY - 15);
    ctx.lineTo(boreLeftX, axisY + 15);
    ctx.strokeStyle = isContact ? '#ff9500' : 'rgba(59,130,246,0.65)';
    ctx.lineWidth = isContact ? 2.8 : 1.8;
    ctx.stroke();

    if (isContact) {
      ctx.beginPath();
      ctx.moveTo(boreRightX, axisY - 16);
      ctx.lineTo(boreRightX, axisY + 16);
      ctx.strokeStyle = '#ff9500';
      ctx.lineWidth = 3.0;
      ctx.stroke();
    } else {
      ctx.save();
      ctx.setLineDash([4, 3]);
      ctx.beginPath();
      ctx.moveTo(rightTipX + 2, axisY);
      ctx.lineTo(boreRightX - 2, axisY);
      ctx.strokeStyle = 'rgba(59,130,246,0.55)';
      ctx.lineWidth = 1.4;
      ctx.stroke();
      ctx.restore();
    }
  }

  function drawInsideLeftAssembly(ctx, axisY, leftTipX, spec) {
    // Left hemispherical carbide dome facing LEFT
    const tipW = 18;
    const tipH = 11;
    ctx.beginPath();
    ctx.moveTo(leftTipX + tipW, axisY - tipH);
    ctx.lineTo(leftTipX + 9, axisY - tipH);
    ctx.bezierCurveTo(leftTipX + 3, axisY - tipH, leftTipX, axisY - 5, leftTipX, axisY);
    ctx.bezierCurveTo(leftTipX, axisY + 5, leftTipX + 3, axisY + tipH, leftTipX + 9, axisY + tipH);
    ctx.lineTo(leftTipX + tipW, axisY + tipH);
    ctx.closePath();
    ctx.fillStyle = makeVerticalGradient(ctx, leftTipX, axisY - tipH, tipH * 2, ['#4d5461', '#8f99a8', '#383d47']);
    ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.5)';
    ctx.lineWidth = 1;
    ctx.stroke();

    const bodyStartX = leftTipX + tipW;
    const enamelStops =
      spec.system === 'metric'
        ? ['#3b5c73', '#29455c', '#1a2b3d']
        : ['#454a5c', '#303645', '#1f212e'];

    if (spec.extensionRod.index > 0) {
      const rodEndX = 314;
      fillCylinderMetal(ctx, bodyStartX, axisY - 15, rodEndX - bodyStartX, 30, 2, 'shiny');
      ctx.strokeStyle = 'rgba(0,0,0,0.35)';
      ctx.lineWidth = 1;
      ctx.strokeRect(bodyStartX, axisY - 15, rodEndX - bodyStartX, 30);

      const gx = bodyStartX + 32;
      const gw = rodEndX - bodyStartX - 64;
      roundedRectPath(ctx, gx, axisY - 21, gw, 42, 5);
      ctx.fillStyle = makeVerticalGradient(ctx, gx, axisY - 21, 42, enamelStops);
      ctx.fill();
      ctx.strokeStyle = 'rgba(255,255,255,0.22)';
      ctx.lineWidth = 1;
      ctx.stroke();

      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = 'rgba(255,255,255,0.92)';
      ctx.font = '700 10.5px system-ui, sans-serif';
      ctx.fillText(`EXT ROD ${spec.extensionRod.shortStamp(spec.system)}`, gx + gw / 2, axisY - 6);
      ctx.fillStyle = '#c2e3ff';
      ctx.font = '600 8.8px ui-monospace, SFMono-Regular, Menlo, monospace';
      ctx.fillText(`Range ${spec.rangeBadge} • ${spec.resolutionBadge}`, gx + gw / 2, axisY + 8);

      // Coupling chuck collar
      fillCylinderMetal(ctx, rodEndX, axisY - 26, 54, 52, 4, 'normal');
      ctx.strokeStyle = 'rgba(0,0,0,0.24)';
      ctx.lineWidth = 1;
      for (let y = axisY - 21; y < axisY + 22; y += 5) {
        ctx.beginPath();
        ctx.moveTo(rodEndX + 5, y);
        ctx.lineTo(rodEndX + 24, y);
        ctx.stroke();
      }
      roundedRectPath(ctx, rodEndX, axisY - 26, 54, 52, 4);
      ctx.strokeStyle = 'rgba(0,0,0,0.4)';
      ctx.stroke();
    } else {
      fillCylinderMetal(ctx, bodyStartX, axisY - 15, 32, 30, 2, 'shiny');
      ctx.strokeStyle = 'rgba(0,0,0,0.35)';
      ctx.lineWidth = 1;
      ctx.strokeRect(bodyStartX, axisY - 15, 32, 30);

      const hx = bodyStartX + 32;
      roundedRectPath(ctx, hx, axisY - 27, 82, 54, 5);
      ctx.fillStyle = makeVerticalGradient(ctx, hx, axisY - 27, 54, enamelStops);
      ctx.fill();
      ctx.strokeStyle = 'rgba(255,255,255,0.22)';
      ctx.lineWidth = 1;
      ctx.stroke();

      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = 'rgba(255,255,255,0.92)';
      ctx.font = '700 11px system-ui, sans-serif';
      ctx.fillText(spec.rangeBadge, hx + 41, axisY - 8);
      ctx.fillStyle = '#c2e3ff';
      ctx.font = '600 9.2px ui-monospace, SFMono-Regular, Menlo, monospace';
      ctx.fillText(spec.resolutionBadge, hx + 41, axisY + 6);
      if (spec.scaleType === 'vernier') {
        ctx.fillStyle = '#ff9500';
        ctx.font = '800 7.5px system-ui, sans-serif';
        ctx.fillText('VERNIER', hx + 41, axisY + 18);
      }
    }
  }

  function drawInsideThimbleAndTip(ctx, state, axisY, thimbleEdgeX) {
    const bevelW = 46;
    const collarW = 22;
    const knurlW = 128;
    const capW = 22;
    const tipW = 18;

    drawBevelAndKnurledBody(ctx, state, axisY, thimbleEdgeX, bevelW, collarW, knurlW);

    const capX = thimbleEdgeX + bevelW + collarW + knurlW;
    ctx.beginPath();
    ctx.moveTo(capX, axisY - 26);
    ctx.lineTo(capX + capW, axisY - 15);
    ctx.lineTo(capX + capW, axisY + 15);
    ctx.lineTo(capX, axisY + 26);
    ctx.closePath();
    ctx.fillStyle = makeVerticalGradient(ctx, capX, axisY - 26, 52, ['#adb3bd', '#f0f2f7', '#808591']);
    ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.4)';
    ctx.lineWidth = 1;
    ctx.stroke();

    const tipX = capX + capW;
    const tipH = 11;
    ctx.beginPath();
    ctx.moveTo(tipX, axisY - tipH);
    ctx.lineTo(tipX + tipW - 9, axisY - tipH);
    ctx.bezierCurveTo(tipX + tipW - 3, axisY - tipH, tipX + tipW, axisY - 5, tipX + tipW, axisY);
    ctx.bezierCurveTo(tipX + tipW, axisY + 5, tipX + tipW - 3, axisY + tipH, tipX + tipW - 9, axisY + tipH);
    ctx.lineTo(tipX, axisY + tipH);
    ctx.closePath();
    ctx.fillStyle = makeVerticalGradient(ctx, tipX, axisY - tipH, tipH * 2, ['#4d5461', '#8f99a8', '#383d47']);
    ctx.fill();
    ctx.strokeStyle = state.ratchetContactPulse ? '#ff9500' : 'rgba(0,0,0,0.5)';
    ctx.lineWidth = state.ratchetContactPulse ? 2.2 : 1;
    ctx.stroke();
  }

  function drawInsideSpanGuide(ctx, state, axisY, leftTipX, rightTipX) {
    const guideY = axisY + 128;
    ctx.save();
    ctx.setLineDash([3, 3]);
    ctx.strokeStyle = 'rgba(130,140,155,0.45)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(leftTipX, axisY + 18);
    ctx.lineTo(leftTipX, guideY + 6);
    ctx.moveTo(rightTipX, axisY + 18);
    ctx.lineTo(rightTipX, guideY + 6);
    ctx.stroke();
    ctx.restore();

    ctx.strokeStyle = 'rgba(130,140,155,0.75)';
    ctx.lineWidth = 1.2;
    ctx.beginPath();
    ctx.moveTo(leftTipX + 2, guideY);
    ctx.lineTo(rightTipX - 2, guideY);
    ctx.moveTo(leftTipX + 9, guideY - 4);
    ctx.lineTo(leftTipX + 1, guideY);
    ctx.lineTo(leftTipX + 9, guideY + 4);
    ctx.moveTo(rightTipX - 9, guideY - 4);
    ctx.lineTo(rightTipX - 1, guideY);
    ctx.lineTo(rightTipX - 9, guideY + 4);
    ctx.stroke();

    const text = state.effectiveReadoutHidden
      ? `INSIDE MEASURING SPAN (${state.spec.rangeBadge})`
      : `INSIDE SPAN: ${state.breakdown.formattedTotal}   (${state.spec.rangeBadge})`;
    ctx.fillStyle = 'rgba(130,140,155,0.95)';
    ctx.font = '600 10.5px ui-monospace, SFMono-Regular, Menlo, monospace';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(text, (leftTipX + rightTipX) / 2, guideY + 15);
  }

  function drawDepthWorkpiece(ctx, state, axisY, rodTipX) {
    const wp = state.activeWorkpiece;
    if (!wp || wp.kind !== 'depth') return;
    const spec = state.spec;
    const stopUnits = spec.rawUnitsFromMillimeters(wp.thicknessMm);
    const stopTravel = (stopUnits / spec.maxRawUnits) * MAX_TRAVEL_PX;
    const floorX = DEPTH_BASE_FACE_X - stopTravel;

    const blockLeftX = 44;
    const blockH = 236;
    const topY = axisY - blockH / 2;
    const botY = axisY + blockH / 2;
    const pocketHalfH = 46;

    // Blind pocket cavity shading
    const cavW = Math.max(2, DEPTH_BASE_FACE_X - floorX);
    ctx.fillStyle = makeVerticalGradient(ctx, floorX, axisY - pocketHalfH, pocketHalfH * 2, [
      'rgba(0,0,0,0.20)',
      'rgba(0,0,0,0.06)',
      'rgba(255,255,255,0.05)',
      'rgba(0,0,0,0.06)',
      'rgba(0,0,0,0.20)',
    ]);
    ctx.fillRect(floorX, axisY - pocketHalfH, cavW, pocketHalfH * 2);

    // U-shaped hatched machined step/blind-hole block
    ctx.beginPath();
    ctx.moveTo(blockLeftX, topY);
    ctx.lineTo(DEPTH_BASE_FACE_X, topY);
    ctx.lineTo(DEPTH_BASE_FACE_X, axisY - pocketHalfH);
    ctx.lineTo(floorX, axisY - pocketHalfH);
    ctx.lineTo(floorX, axisY + pocketHalfH);
    ctx.lineTo(DEPTH_BASE_FACE_X, axisY + pocketHalfH);
    ctx.lineTo(DEPTH_BASE_FACE_X, botY);
    ctx.lineTo(blockLeftX, botY);
    ctx.closePath();

    ctx.fillStyle = makeVerticalGradient(ctx, blockLeftX, topY, blockH, materialColors(wp.material));
    ctx.fill();

    ctx.save();
    ctx.clip();
    ctx.strokeStyle = 'rgba(0,0,0,0.18)';
    ctx.lineWidth = 1;
    for (let x = blockLeftX - blockH; x < DEPTH_BASE_FACE_X + blockH; x += 13) {
      ctx.beginPath();
      ctx.moveTo(x, topY);
      ctx.lineTo(x + blockH, botY);
      ctx.stroke();
    }
    ctx.restore();

    ctx.beginPath();
    ctx.moveTo(blockLeftX, topY);
    ctx.lineTo(DEPTH_BASE_FACE_X, topY);
    ctx.lineTo(DEPTH_BASE_FACE_X, axisY - pocketHalfH);
    ctx.lineTo(floorX, axisY - pocketHalfH);
    ctx.lineTo(floorX, axisY + pocketHalfH);
    ctx.lineTo(DEPTH_BASE_FACE_X, axisY + pocketHalfH);
    ctx.lineTo(DEPTH_BASE_FACE_X, botY);
    ctx.lineTo(blockLeftX, botY);
    ctx.closePath();
    ctx.strokeStyle = 'rgba(0,0,0,0.55)';
    ctx.lineWidth = 1.4;
    ctx.stroke();

    ctx.fillStyle =
      wp.material === 'ceramic' || wp.material === 'anodizedAluminum'
        ? 'rgba(255,255,255,0.88)'
        : 'rgba(0,0,0,0.65)';
    ctx.font = '700 9.8px system-ui, sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const title = wp.isMystery ? 'MYSTERY BLIND HOLE / STEP' : wp.name.toUpperCase();
    ctx.fillText(title, (blockLeftX + DEPTH_BASE_FACE_X) / 2, topY + 24);

    const isContact = Math.abs(rodTipX - floorX) < 1.3;
    if (isContact) {
      ctx.beginPath();
      ctx.moveTo(floorX, axisY - 15);
      ctx.lineTo(floorX, axisY + 15);
      ctx.strokeStyle = '#ff9500';
      ctx.lineWidth = 3.0;
      ctx.stroke();
    } else if (rodTipX > floorX + 2) {
      ctx.save();
      ctx.setLineDash([4, 3]);
      ctx.beginPath();
      ctx.moveTo(floorX + 2, axisY);
      ctx.lineTo(rodTipX - 2, axisY);
      ctx.strokeStyle = 'rgba(59,130,246,0.55)';
      ctx.lineWidth = 1.4;
      ctx.stroke();
      ctx.restore();
    }
  }

  function drawDepthRod(ctx, state, axisY, rodTipX) {
    const rodHalfH = 5.5;
    const rodW = Math.max(4, DEPTH_BASE_FACE_X + 16 - rodTipX);
    fillCylinderMetal(ctx, rodTipX, axisY - rodHalfH, rodW, rodHalfH * 2, 1, 'shiny');
    ctx.fillStyle = '#3d424d';
    ctx.fillRect(rodTipX, axisY - rodHalfH, 4.5, rodHalfH * 2);
    ctx.strokeStyle = state.ratchetContactPulse ? '#ff9500' : 'rgba(0,0,0,0.42)';
    ctx.lineWidth = state.ratchetContactPulse ? 1.8 : 0.9;
    ctx.strokeRect(rodTipX, axisY - rodHalfH, rodW, rodHalfH * 2);
  }

  function drawDepthBase(ctx, axisY, spec) {
    const baseW = 38;
    const baseH = 248;
    const topY = axisY - baseH / 2;

    ctx.save();
    ctx.shadowColor = 'rgba(0,0,0,0.30)';
    ctx.shadowBlur = 8;
    ctx.shadowOffsetX = 2;
    ctx.shadowOffsetY = 3;
    roundedRectPath(ctx, DEPTH_BASE_FACE_X, topY, baseW, baseH, 4);
    const bGrad = ctx.createLinearGradient(DEPTH_BASE_FACE_X, topY, DEPTH_BASE_FACE_X + baseW, topY);
    bGrad.addColorStop(0, '#adb5bf');
    bGrad.addColorStop(0.35, '#ebf0f5');
    bGrad.addColorStop(0.7, '#c2c9d4');
    bGrad.addColorStop(1, '#8a919e');
    ctx.fillStyle = bGrad;
    ctx.fill();
    ctx.restore();

    roundedRectPath(ctx, DEPTH_BASE_FACE_X, topY, baseW, baseH, 4);
    ctx.strokeStyle = 'rgba(0,0,0,0.50)';
    ctx.lineWidth = 1.2;
    ctx.stroke();

    // Lapped reference face highlight strip
    ctx.fillStyle = 'rgba(255,255,255,0.65)';
    ctx.fillRect(DEPTH_BASE_FACE_X, topY + 3, 4, baseH - 6);

    const enamelStops = spec.system === 'metric' ? ['#33546e', '#1f364a'] : ['#3d4257', '#262938'];
    const wings = [
      { x: DEPTH_BASE_FACE_X + 6, y: topY + 12, w: 26, h: 74, text: spec.rangeBadge, color: 'rgba(255,255,255,0.92)', font: '700 9.5px system-ui, sans-serif' },
      { x: DEPTH_BASE_FACE_X + 6, y: topY + baseH - 86, w: 26, h: 74, text: spec.resolutionBadge, color: '#c2e3ff', font: '600 8.8px ui-monospace, SFMono-Regular, Menlo, monospace' },
    ];
    for (const w of wings) {
      roundedRectPath(ctx, w.x, w.y, w.w, w.h, 3);
      ctx.fillStyle = makeVerticalGradient(ctx, w.x, w.y, w.h, enamelStops);
      ctx.fill();
      ctx.strokeStyle = 'rgba(255,255,255,0.20)';
      ctx.lineWidth = 0.8;
      ctx.stroke();

      ctx.save();
      ctx.translate(w.x + w.w / 2, w.y + w.h / 2);
      ctx.rotate(-Math.PI / 2);
      ctx.fillStyle = w.color;
      ctx.font = w.font;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(w.text, 0, 0);
      ctx.restore();
    }

    // Boss collar connecting base to lock nut
    fillCylinderMetal(ctx, DEPTH_BASE_FACE_X + baseW, axisY - 26, 22, 52, 2, 'normal');
    ctx.strokeStyle = 'rgba(0,0,0,0.35)';
    ctx.lineWidth = 0.9;
    ctx.strokeRect(DEPTH_BASE_FACE_X + baseW, axisY - 26, 22, 52);
  }

  function drawDepthSpanGuide(ctx, state, axisY, rodTipX) {
    const guideY = axisY + 140;
    const leftX = Math.min(rodTipX, DEPTH_BASE_FACE_X - 18);

    ctx.save();
    ctx.setLineDash([3, 3]);
    ctx.strokeStyle = 'rgba(130,140,155,0.45)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(rodTipX, axisY + 12);
    ctx.lineTo(rodTipX, guideY + 6);
    ctx.moveTo(DEPTH_BASE_FACE_X, axisY + 126);
    ctx.lineTo(DEPTH_BASE_FACE_X, guideY + 6);
    ctx.stroke();
    ctx.restore();

    if (DEPTH_BASE_FACE_X - rodTipX > 14) {
      ctx.strokeStyle = 'rgba(130,140,155,0.75)';
      ctx.lineWidth = 1.2;
      ctx.beginPath();
      ctx.moveTo(rodTipX + 2, guideY);
      ctx.lineTo(DEPTH_BASE_FACE_X - 2, guideY);
      ctx.moveTo(rodTipX + 8, guideY - 4);
      ctx.lineTo(rodTipX + 1, guideY);
      ctx.lineTo(rodTipX + 8, guideY + 4);
      ctx.moveTo(DEPTH_BASE_FACE_X - 8, guideY - 4);
      ctx.lineTo(DEPTH_BASE_FACE_X - 1, guideY);
      ctx.lineTo(DEPTH_BASE_FACE_X - 8, guideY + 4);
      ctx.stroke();
    }

    const rodText = `ROD #${state.spec.extensionRod.index + 1} (${state.spec.rangeBadge})`;
    const text = state.effectiveReadoutHidden
      ? `DEPTH • REVERSED SCALE • ${rodText}`
      : `DEPTH: ${state.breakdown.formattedTotal}  •  ${rodText}`;
    ctx.fillStyle = 'rgba(130,140,155,0.95)';
    ctx.font = '600 10px ui-monospace, SFMono-Regular, Menlo, monospace';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(text, Math.max(185, (leftX + DEPTH_BASE_FACE_X) / 2), guideY + 16);
  }

  function drawCFrame(ctx, axisY, spec) {
    ctx.save();
    ctx.shadowColor = 'rgba(0,0,0,0.34)';
    ctx.shadowBlur = 10;
    ctx.shadowOffsetY = 5;

    ctx.beginPath();
    ctx.moveTo(132, axisY - 22);
    ctx.lineTo(100, axisY - 22);
    ctx.bezierCurveTo(56, axisY - 22, 34, 135, 34, 185);
    ctx.bezierCurveTo(34, 280, 108, 334, 205, 334);
    ctx.bezierCurveTo(306, 334, 368, 274, 368, 175);
    ctx.lineTo(368, axisY - 24);
    ctx.lineTo(334, axisY - 24);
    ctx.lineTo(334, axisY + 26);
    ctx.bezierCurveTo(334, 215, 280, 272, 205, 272);
    ctx.bezierCurveTo(132, 272, 92, 230, 92, 184);
    ctx.bezierCurveTo(92, 152, 108, axisY + 22, 132, axisY + 22);
    ctx.closePath();

    const grad = ctx.createLinearGradient(40, 100, 320, 330);
    if (spec.system === 'metric') {
      grad.addColorStop(0, '#3d5c70');
      grad.addColorStop(0.5, '#2b4559');
      grad.addColorStop(1, '#1c2e3d');
    } else {
      grad.addColorStop(0, '#424757');
      grad.addColorStop(0.5, '#2e3342');
      grad.addColorStop(1, '#1f212e');
    }
    ctx.fillStyle = grad;
    ctx.fill();
    ctx.restore();

    ctx.strokeStyle = 'rgba(255,255,255,0.24)';
    ctx.lineWidth = 1.6;
    ctx.stroke();

    // Recessed web groove
    ctx.save();
    ctx.beginPath();
    ctx.moveTo(68, 182);
    ctx.bezierCurveTo(68, 260, 128, 304, 205, 304);
    ctx.bezierCurveTo(286, 304, 344, 256, 344, 192);
    ctx.lineCap = 'round';
    ctx.strokeStyle = 'rgba(0,0,0,0.26)';
    ctx.lineWidth = 22;
    ctx.stroke();
    ctx.strokeStyle = 'rgba(255,255,255,0.08)';
    ctx.lineWidth = 2;
    ctx.stroke();
    ctx.restore();

    // Engraved range/resolution badge
    const badgeY = 304;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = 'rgba(255,255,255,0.92)';
    ctx.font = '700 13px system-ui, sans-serif';
    ctx.fillText(spec.rangeBadge, 170, badgeY - 4);
    ctx.fillStyle = 'rgba(189,224,255,0.92)';
    ctx.font = '600 11px ui-monospace, SFMono-Regular, Menlo, monospace';
    ctx.fillText(spec.resolutionBadge, 248, badgeY - 4);

    if (spec.scaleType === 'vernier') {
      roundedRectPath(ctx, 174, badgeY + 7, 64, 15, 4);
      ctx.fillStyle = 'rgba(255,149,0,0.90)';
      ctx.fill();
      ctx.fillStyle = 'rgba(0,0,0,0.85)';
      ctx.font = '800 8.5px system-ui, sans-serif';
      ctx.fillText('VERNIER', 206, badgeY + 14.5);
    }

    fillCylinderMetal(ctx, 122, axisY - 22, 16, 44, 3, 'normal');
    fillCylinderMetal(ctx, 334, axisY - 25, 34, 50, 3, 'normal');
  }

  function drawAnvil(ctx, axisY) {
    fillCylinderMetal(ctx, 138, axisY - 12, 15, 24, 1, 'normal');
    ctx.fillStyle = '#40454d';
    ctx.fillRect(152, axisY - 11.5, 4, 23);
  }

  function drawSpindle(ctx, axisY, tipX) {
    const w = Math.max(4, 336 - tipX);
    fillCylinderMetal(ctx, tipX, axisY - 11.5, w, 23, 1, 'shiny');
    ctx.fillStyle = '#40454d';
    ctx.fillRect(tipX, axisY - 11.5, 4, 23);
    ctx.strokeStyle = 'rgba(0,0,0,0.32)';
    ctx.lineWidth = 0.9;
    ctx.strokeRect(tipX, axisY - 11.5, w, 23);
  }

  function drawLockNut(ctx, axisY, isLocked, warningPulse) {
    const x = LOCK_CENTER_X - 14;
    const y = axisY - 30;
    fillCylinderMetal(ctx, x, y, 28, 60, 4, 'normal');

    ctx.strokeStyle = 'rgba(0,0,0,0.24)';
    ctx.lineWidth = 1;
    for (let ky = y + 4; ky < y + 57; ky += 4.5) {
      ctx.beginPath();
      ctx.moveTo(x + 3, ky);
      ctx.lineTo(x + 25, ky);
      ctx.stroke();
    }

    const leverTipY = isLocked ? axisY + 46 : axisY - 46;
    const ly = Math.min(axisY, leverTipY);
    const lh = Math.abs(leverTipY - axisY);
    roundedRectPath(ctx, LOCK_CENTER_X - 5.5, ly, 11, lh, 5);
    ctx.fillStyle = warningPulse ? '#ef4444' : isLocked ? '#e0523d' : '#a6adb8';
    ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.45)';
    ctx.lineWidth = 1;
    ctx.stroke();

    ctx.beginPath();
    ctx.arc(LOCK_CENTER_X, axisY, 7, 0, Math.PI * 2);
    ctx.fillStyle = '#59616b';
    ctx.fill();
    ctx.strokeStyle = 'rgba(255,255,255,0.35)';
    ctx.stroke();

    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = isLocked ? 'rgba(239,68,68,0.95)' : 'rgba(130,140,155,0.85)';
    ctx.font = '700 8.5px system-ui, sans-serif';
    ctx.fillText(isLocked ? 'LOCKED' : 'LOCK', LOCK_CENTER_X, axisY + 62);
  }

  function drawSleeve(ctx, state, axisY, thimbleEdgeX) {
    const { breakdown, spec } = state;
    const sleeveLeftX = 398;
    const sleeveW = Math.max(10, thimbleEdgeX - sleeveLeftX + 12);
    fillCylinderMetal(ctx, sleeveLeftX, axisY - SLEEVE_HALF_H, sleeveW, SLEEVE_HALF_H * 2, 2, 'satin');
    ctx.strokeStyle = 'rgba(0,0,0,0.35)';
    ctx.lineWidth = 1;
    ctx.strokeRect(sleeveLeftX, axisY - SLEEVE_HALF_H, sleeveW, SLEEVE_HALF_H * 2);

    ctx.save();
    ctx.beginPath();
    ctx.rect(sleeveLeftX, axisY - SLEEVE_HALF_H, Math.max(0, thimbleEdgeX - sleeveLeftX + 0.3), SLEEVE_HALF_H * 2);
    ctx.clip();

    const datumY = datumLineY(axisY, spec);
    ctx.beginPath();
    ctx.moveTo(SCALE_START_X - 8, datumY);
    ctx.lineTo(SCALE_START_X + MAX_TRAVEL_PX + 10, datumY);
    ctx.strokeStyle = 'rgba(0,0,0,0.88)';
    ctx.lineWidth = 1.25;
    ctx.stroke();

    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';

    const reversed = spec.isReversedSleeveScale;

    if (spec.system === 'metric') {
      const pxPerMm = MAX_TRAVEL_PX / 25;
      const isV = spec.scaleType === 'vernier';
      for (let mm = 0; mm <= 25; mm++) {
        const x = reversed ? SCALE_START_X + (25 - mm) * pxPerMm : SCALE_START_X + mm * pxPerMm;
        const isFive = mm % 5 === 0;
        const h = isV ? (isFive ? 11.5 : 8.5) : isFive ? 17 : 11;
        const dir = isV ? 1 : -1;
        ctx.beginPath();
        ctx.moveTo(x, datumY);
        ctx.lineTo(x, datumY + dir * h);
        ctx.strokeStyle = 'rgba(0,0,0,0.88)';
        ctx.lineWidth = isFive ? 1.2 : 0.85;
        ctx.stroke();

        if (isFive) {
          ctx.fillStyle = 'rgba(0,0,0,0.88)';
          ctx.font = isV
            ? '700 8.5px ui-monospace, SFMono-Regular, Menlo, monospace'
            : '600 10px ui-monospace, SFMono-Regular, Menlo, monospace';
          ctx.fillText(String(mm), x, isV ? datumY + 17.5 : datumY - 26);
        }

        if (mm < 25) {
          const hx = reversed ? x - pxPerMm * 0.5 : x + pxPerMm * 0.5;
          ctx.beginPath();
          ctx.moveTo(hx, datumY);
          ctx.lineTo(hx, datumY + (isV ? 5.5 : 11));
          ctx.strokeStyle = 'rgba(0,0,0,0.80)';
          ctx.lineWidth = 0.85;
          ctx.stroke();
        }
      }
    } else {
      const pxPerQ = MAX_TRAVEL_PX / 40;
      const isV = spec.scaleType === 'vernier';
      for (let i = 0; i <= 40; i++) {
        const x = reversed ? SCALE_START_X + (40 - i) * pxPerQ : SCALE_START_X + i * pxPerQ;
        const mod4 = i % 4;
        const isMajor = mod4 === 0;
        const isMid = mod4 === 2;
        const h = isV ? (isMajor ? 11.5 : isMid ? 8 : 5.5) : isMajor ? 18 : isMid ? 12.5 : 9;
        const dir = isV ? 1 : -1;
        ctx.beginPath();
        ctx.moveTo(x, datumY);
        ctx.lineTo(x, datumY + dir * h);
        ctx.strokeStyle = 'rgba(0,0,0,0.88)';
        ctx.lineWidth = isMajor ? 1.2 : 0.82;
        ctx.stroke();

        if (isMajor) {
          ctx.fillStyle = 'rgba(0,0,0,0.88)';
          ctx.font = isV
            ? '700 8.5px ui-monospace, SFMono-Regular, Menlo, monospace'
            : '600 10.5px ui-monospace, SFMono-Regular, Menlo, monospace';
          ctx.fillText(String((i / 4) % 10), x, isV ? datumY + 17.5 : datumY - 26);
        }
      }
    }

    if (spec.scaleType === 'vernier') {
      const showGuide = state.showAlignmentGuides && !state.effectiveReadoutHidden;
      const vernierStartX = SCALE_START_X - 10;
      for (let n = 0; n <= 10; n++) {
        const u = Core.vernierLineOffset(n);
        const proj = projectedY(u, axisY, spec, SLEEVE_HALF_H);
        if (!proj) continue;
        const isMatch = showGuide && (n === breakdown.vernierDivision || (breakdown.vernierDivision === 0 && n === 10));
        ctx.beginPath();
        ctx.moveTo(vernierStartX + 10, proj.y);
        ctx.lineTo(thimbleEdgeX + 2, proj.y);
        ctx.strokeStyle = isMatch ? '#ff9500' : `rgba(0,0,0,${(0.68 * proj.cosAlpha).toFixed(2)})`;
        ctx.lineWidth = isMatch ? 1.5 : 0.75;
        ctx.stroke();

        if (n % 2 === 0 || isMatch) {
          ctx.fillStyle = isMatch ? '#ff9500' : 'rgba(0,0,0,0.75)';
          ctx.font = `${isMatch ? 800 : 600} 7.2px ui-monospace, SFMono-Regular, Menlo, monospace`;
          ctx.fillText(String(n % 10), vernierStartX + 3, proj.y);
        }
      }
    }

    ctx.restore();
  }

  function drawBevelAndKnurledBody(ctx, state, axisY, thimbleEdgeX, bevelW, collarW, knurlW) {
    const { breakdown, spec } = state;

    ctx.save();
    ctx.shadowColor = 'rgba(0,0,0,0.26)';
    ctx.shadowBlur = 7;
    ctx.shadowOffsetX = 2;
    ctx.shadowOffsetY = 3;

    ctx.beginPath();
    ctx.moveTo(thimbleEdgeX, axisY - SLEEVE_HALF_H);
    ctx.lineTo(thimbleEdgeX + bevelW, axisY - THIMBLE_HALF_H);
    ctx.lineTo(thimbleEdgeX + bevelW, axisY + THIMBLE_HALF_H);
    ctx.lineTo(thimbleEdgeX, axisY + SLEEVE_HALF_H);
    ctx.closePath();
    ctx.fillStyle = makeVerticalGradient(ctx, thimbleEdgeX, axisY - THIMBLE_HALF_H, THIMBLE_HALF_H * 2, [
      '#bdc2c9',
      '#f5f7fa',
      '#d9dee3',
      '#8f949e',
      '#616670',
    ]);
    ctx.fill();
    ctx.restore();

    ctx.strokeStyle = 'rgba(0,0,0,0.42)';
    ctx.lineWidth = 1;
    ctx.stroke();

    // Thimble bevel graduations
    ctx.save();
    ctx.beginPath();
    ctx.moveTo(thimbleEdgeX, axisY - SLEEVE_HALF_H);
    ctx.lineTo(thimbleEdgeX + bevelW, axisY - THIMBLE_HALF_H);
    ctx.lineTo(thimbleEdgeX + bevelW, axisY + THIMBLE_HALF_H);
    ctx.lineTo(thimbleEdgeX, axisY + SLEEVE_HALF_H);
    ctx.closePath();
    ctx.clip();

    const showGuide = state.showAlignmentGuides && !state.effectiveReadoutHidden;
    const count = spec.thimbleDivisionCount;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';

    for (let mark = 0; mark < count; mark++) {
      const offset = breakdown.thimbleMarkOffset(mark);
      const proj = projectedY(offset, axisY, spec, SLEEVE_HALF_H);
      if (!proj) continue;

      const isFive = mark % 5 === 0;
      const isCoinciding = showGuide && spec.scaleType === 'vernier' && mark === breakdown.coincidingThimbleMark;
      const isBase = showGuide && mark === breakdown.thimbleDivision;
      const tickLen = isFive ? 18 : 11;

      ctx.beginPath();
      ctx.moveTo(thimbleEdgeX, proj.y);
      ctx.lineTo(thimbleEdgeX + tickLen, proj.y);
      if (isCoinciding) {
        ctx.strokeStyle = '#ff9500';
        ctx.lineWidth = 1.8;
      } else if (isBase) {
        ctx.strokeStyle = '#0d856b';
        ctx.lineWidth = 1.6;
      } else {
        ctx.strokeStyle = `rgba(0,0,0,${(0.86 * Math.max(0.25, proj.cosAlpha)).toFixed(2)})`;
        ctx.lineWidth = isFive ? 1.25 : 0.85;
      }
      ctx.stroke();

      if (isFive && proj.cosAlpha > 0.35) {
        const fontSize = Math.max(7.5, 10.2 * proj.cosAlpha);
        ctx.fillStyle = isCoinciding ? '#ff9500' : `rgba(0,0,0,${(0.88 * proj.cosAlpha).toFixed(2)})`;
        ctx.font = `600 ${fontSize.toFixed(1)}px ui-monospace, SFMono-Regular, Menlo, monospace`;
        ctx.fillText(String(mark), thimbleEdgeX + bevelW - 14, proj.y);
      }
    }
    ctx.restore();

    // Smooth collar
    const collarX = thimbleEdgeX + bevelW;
    fillCylinderMetal(ctx, collarX, axisY - THIMBLE_HALF_H, collarW, THIMBLE_HALF_H * 2, 0, 'satin');
    ctx.strokeStyle = 'rgba(0,0,0,0.28)';
    ctx.lineWidth = 0.8;
    ctx.strokeRect(collarX, axisY - THIMBLE_HALF_H, collarW, THIMBLE_HALF_H * 2);

    // Knurled thimble grip
    const knurlX = collarX + collarW;
    const knurlY = axisY - THIMBLE_HALF_H;
    const knurlH = THIMBLE_HALF_H * 2;
    fillCylinderMetal(ctx, knurlX, knurlY, knurlW, knurlH, 3, 'normal');

    const revPhase = breakdown.totalRevolutions % 1;
    const knurlShift = revPhase * 36;
    ctx.save();
    roundedRectPath(ctx, knurlX + 3, knurlY + 2, knurlW - 6, knurlH - 4, 2);
    ctx.clip();
    for (let x = knurlX - knurlH; x < knurlX + knurlW + knurlH; x += 9) {
      ctx.beginPath();
      ctx.moveTo(x, knurlY - 36 + knurlShift);
      ctx.lineTo(x + knurlH + 72, knurlY + knurlH + 36 + knurlShift);
      ctx.strokeStyle = 'rgba(0,0,0,0.22)';
      ctx.lineWidth = 0.9;
      ctx.stroke();

      ctx.beginPath();
      ctx.moveTo(x + knurlH + 72, knurlY - 36 + knurlShift);
      ctx.lineTo(x, knurlY + knurlH + 36 + knurlShift);
      ctx.strokeStyle = 'rgba(255,255,255,0.22)';
      ctx.lineWidth = 0.8;
      ctx.stroke();
    }
    ctx.restore();

    roundedRectPath(ctx, knurlX, knurlY, knurlW, knurlH, 3);
    ctx.strokeStyle = 'rgba(0,0,0,0.4)';
    ctx.lineWidth = 1;
    ctx.stroke();
  }

  function drawOutsideThimbleAndRatchet(ctx, state, axisY, thimbleEdgeX) {
    const bevelW = 46;
    const collarW = 22;
    const knurlW = 148;
    const neckW = 14;
    const ratchetW = 42;

    drawBevelAndKnurledBody(ctx, state, axisY, thimbleEdgeX, bevelW, collarW, knurlW);

    const neckX = thimbleEdgeX + bevelW + collarW + knurlW;
    fillCylinderMetal(ctx, neckX, axisY - 22, neckW, 44, 1, 'shiny');

    const rX = neckX + neckW;
    const rY = axisY - 27;
    fillCylinderMetal(ctx, rX, rY, ratchetW, 54, 5, 'normal');

    const fluteShift = ((state.breakdown.totalRevolutions % 1) * 16) % 5.5;
    ctx.save();
    roundedRectPath(ctx, rX + 4, rY + 2, ratchetW - 8, 50, 3);
    ctx.clip();
    ctx.strokeStyle = 'rgba(0,0,0,0.28)';
    ctx.lineWidth = 1.1;
    for (let y = rY - 8 + fluteShift; y < rY + 62; y += 5.5) {
      ctx.beginPath();
      ctx.moveTo(rX + 4, y);
      ctx.lineTo(rX + ratchetW - 4, y);
      ctx.stroke();
    }
    ctx.restore();

    roundedRectPath(ctx, rX, rY, ratchetW, 54, 5);
    ctx.strokeStyle = state.ratchetContactPulse ? '#ff9500' : 'rgba(0,0,0,0.45)';
    ctx.lineWidth = state.ratchetContactPulse ? 2.2 : 1;
    ctx.stroke();
  }

  // ==================== 3.5x OPTICAL SCALE LOUPE ====================

  function drawOpticalLoupe(canvas, state) {
    const dpr = Math.min(window.devicePixelRatio || 1, 3);
    const rect = canvas.getBoundingClientRect();
    if (rect.width < 10 || rect.height < 10) return;

    const targetW = Math.round(rect.width * dpr);
    const targetH = Math.round(rect.height * dpr);
    if (canvas.width !== targetW || canvas.height !== targetH) {
      canvas.width = targetW;
      canvas.height = targetH;
    }

    const ctx = canvas.getContext('2d');
    ctx.save();
    ctx.scale(dpr, dpr);
    const w = rect.width;
    const h = rect.height;
    const junctionX = w * 0.57;
    const { breakdown, spec } = state;
    const showGuides = state.showAlignmentGuides && !state.effectiveReadoutHidden;

    // Metallic backgrounds
    ctx.fillStyle = makeVerticalGradient(ctx, 0, 0, h, ['#ccd1d9', '#f2f5f7', '#e3e6eb', '#b8bdc4']);
    ctx.fillRect(0, 0, junctionX, h);

    ctx.fillStyle = makeVerticalGradient(ctx, junctionX, 0, h, ['#bdc2cc', '#ebedf2', '#d6dbe3', '#a3a8b3']);
    ctx.fillRect(junctionX, 0, w - junctionX, h);

    // Bevel shadow
    const shGrad = ctx.createLinearGradient(junctionX - 6, 0, junctionX, 0);
    shGrad.addColorStop(0, 'rgba(0,0,0,0)');
    shGrad.addColorStop(1, 'rgba(0,0,0,0.20)');
    ctx.fillStyle = shGrad;
    ctx.fillRect(junctionX - 6, 0, 6, h);

    const datumY = spec.scaleType === 'vernier' ? h * 0.70 : h * 0.50;
    const pxPerDiv = spec.scaleType === 'vernier' ? (h * 0.60) / 9.2 : h / 12.5;

    // Sleeve markings strictly clipped to x <= junctionX
    ctx.save();
    ctx.beginPath();
    ctx.rect(0, 0, junctionX, h);
    ctx.clip();

    ctx.beginPath();
    ctx.moveTo(0, datumY);
    ctx.lineTo(junctionX + 2, datumY);
    ctx.strokeStyle = showGuides ? '#0a806b' : 'rgba(0,0,0,0.88)';
    ctx.lineWidth = showGuides ? 2.0 : 1.6;
    ctx.stroke();

    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';

    const reversed = spec.isReversedSleeveScale;

    if (spec.system === 'metric') {
      const pxPerRaw = 46 / 1000;
      const isV = spec.scaleType === 'vernier';
      for (let mm = 0; mm <= 25; mm++) {
        const raw = mm * 1000;
        const x = reversed
          ? junctionX - (raw - breakdown.rawUnits) * pxPerRaw
          : junctionX - (breakdown.rawUnits - raw) * pxPerRaw;
        if (x <= -30 || x > junctionX + 0.25) continue;

        const isFive = mm % 5 === 0;
        const isActiveMajor = showGuides && (reversed ? mm === breakdown.sleeveMajorCount + 1 : mm === breakdown.sleeveMajorCount);
        const dir = isV ? 1 : -1;
        const th = isV ? (isFive ? 22 : 16) : isFive ? 32 : 21;

        ctx.beginPath();
        ctx.moveTo(x, datumY);
        ctx.lineTo(x, datumY + dir * th);
        ctx.strokeStyle = isActiveMajor ? '#2563eb' : 'rgba(0,0,0,0.86)';
        ctx.lineWidth = isActiveMajor ? 2.4 : isFive ? 1.6 : 1.2;
        ctx.stroke();

        if (isFive || !isV || isActiveMajor) {
          ctx.fillStyle = isActiveMajor ? '#2563eb' : `rgba(0,0,0,${isFive ? 0.9 : 0.62})`;
          ctx.font = `${isFive || isActiveMajor ? 700 : 500} ${isFive ? 12 : 9.5}px ui-monospace, SFMono-Regular, Menlo, monospace`;
          const ly = isV ? datumY + (isFive ? 33 : 27) : datumY - (isFive ? 44 : 31);
          ctx.fillText(String(mm), x, ly);
        }

        if (mm < 25) {
          const halfRaw = raw + 500;
          const hx = reversed
            ? junctionX - (halfRaw - breakdown.rawUnits) * pxPerRaw
            : junctionX - (breakdown.rawUnits - halfRaw) * pxPerRaw;
          if (hx > -20 && hx <= junctionX + 0.25) {
            const isActiveMinor = showGuides && !reversed && mm === breakdown.sleeveMajorCount && breakdown.sleeveMinorCount === 1;
            const hh = isV ? 11 : 22;
            ctx.beginPath();
            ctx.moveTo(hx, datumY);
            ctx.lineTo(hx, datumY + hh);
            ctx.strokeStyle = isActiveMinor ? '#9333ea' : 'rgba(0,0,0,0.80)';
            ctx.lineWidth = isActiveMinor ? 2.4 : 1.2;
            ctx.stroke();
            if (isActiveMinor) {
              ctx.fillStyle = '#9333ea';
              ctx.font = '700 8.5px ui-monospace, SFMono-Regular, Menlo, monospace';
              ctx.fillText('.5', hx, datumY + hh + 9);
            }
          }
        }
      }
    } else {
      const pxPerRaw = 112 / 1000;
      const isV = spec.scaleType === 'vernier';
      const activeMajorIdx = breakdown.sleeveMajorCount * 4;
      const activeMinorIdx = activeMajorIdx + breakdown.sleeveMinorCount;

      for (let i = 0; i <= 40; i++) {
        const raw = i * 250;
        const x = reversed
          ? junctionX - (raw - breakdown.rawUnits) * pxPerRaw
          : junctionX - (breakdown.rawUnits - raw) * pxPerRaw;
        if (x <= -30 || x > junctionX + 0.25) continue;
        const mod4 = i % 4;
        const isMajor = mod4 === 0;
        const isMid = mod4 === 2;
        const isActiveMajor = showGuides && (reversed ? i === activeMajorIdx + 4 : i === activeMajorIdx);
        const isActiveMinor = showGuides && !reversed && breakdown.sleeveMinorCount > 0 && i === activeMinorIdx;
        const dir = isV ? 1 : -1;
        const th = isV ? (isMajor ? 22 : isMid ? 15 : 11) : isMajor ? 34 : isMid ? 23 : 16;

        ctx.beginPath();
        ctx.moveTo(x, datumY);
        ctx.lineTo(x, datumY + dir * th);
        ctx.strokeStyle = isActiveMajor ? '#2563eb' : isActiveMinor ? '#9333ea' : 'rgba(0,0,0,0.86)';
        ctx.lineWidth = isActiveMajor || isActiveMinor ? 2.4 : isMajor ? 1.7 : 1.2;
        ctx.stroke();

        if (isMajor) {
          ctx.fillStyle = isActiveMajor ? '#2563eb' : 'rgba(0,0,0,0.9)';
          ctx.font = '700 12.5px ui-monospace, SFMono-Regular, Menlo, monospace';
          ctx.fillText(String((i / 4) % 10), x, isV ? datumY + 34 : datumY - 46);
        } else if (isActiveMinor) {
          ctx.fillStyle = '#9333ea';
          ctx.font = '700 8.5px ui-monospace, SFMono-Regular, Menlo, monospace';
          const sub = `.${String(mod4 * 25).padStart(3, '0')}`;
          ctx.fillText(sub, x, isV ? datumY + th + 9 : datumY - th - 9);
        }
      }
    }

    if (spec.scaleType === 'vernier') {
      const lineStartX = Math.max(38, junctionX - 240);
      for (let n = 0; n <= 10; n++) {
        const y = datumY - Core.vernierLineOffset(n) * pxPerDiv;
        const isMatch = showGuides && (n === breakdown.vernierDivision || (breakdown.vernierDivision === 0 && n === 10));
        ctx.beginPath();
        ctx.moveTo(lineStartX, y);
        ctx.lineTo(junctionX + 2, y);
        ctx.strokeStyle = isMatch ? '#ff9500' : 'rgba(0,0,0,0.70)';
        ctx.lineWidth = isMatch ? 2.3 : 1.0;
        ctx.stroke();

        ctx.fillStyle = isMatch ? '#ff9500' : 'rgba(0,0,0,0.84)';
        ctx.font = `${isMatch ? 800 : 600} ${isMatch ? 11.5 : 10}px ui-monospace, SFMono-Regular, Menlo, monospace`;
        ctx.fillText(String(n % 10), lineStartX - 13, y);
      }
    }
    ctx.restore();

    // Seam
    ctx.beginPath();
    ctx.moveTo(junctionX, 0);
    ctx.lineTo(junctionX, h);
    ctx.strokeStyle = 'rgba(0,0,0,0.55)';
    ctx.lineWidth = 1.5;
    ctx.stroke();

    // Magnified thimble markings
    ctx.save();
    ctx.beginPath();
    ctx.rect(junctionX, 0, w - junctionX, h);
    ctx.clip();
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';

    const count = spec.thimbleDivisionCount;
    for (let mark = 0; mark < count; mark++) {
      const y = datumY - breakdown.thimbleMarkOffset(mark) * pxPerDiv;
      if (y < -12 || y > h + 12) continue;

      const isFive = mark % 5 === 0;
      const isCoinciding = showGuides && spec.scaleType === 'vernier' && mark === breakdown.coincidingThimbleMark;
      const isBase = showGuides && mark === breakdown.thimbleDivision;
      const tickLen = isFive ? 48 : 28;

      ctx.beginPath();
      ctx.moveTo(junctionX, y);
      ctx.lineTo(junctionX + tickLen, y);
      if (isCoinciding) {
        ctx.strokeStyle = '#ff9500';
        ctx.lineWidth = 2.4;
      } else if (isBase) {
        ctx.strokeStyle = '#0a806b';
        ctx.lineWidth = 2.2;
      } else {
        ctx.strokeStyle = 'rgba(0,0,0,0.86)';
        ctx.lineWidth = isFive ? 1.65 : 1.15;
      }
      ctx.stroke();

      if (isFive || isCoinciding || isBase) {
        ctx.fillStyle = isCoinciding ? '#ff9500' : isBase ? '#0a806b' : 'rgba(0,0,0,0.9)';
        ctx.font = `700 ${isFive ? 13 : 10.5}px ui-monospace, SFMono-Regular, Menlo, monospace`;
        ctx.fillText(String(mark), junctionX + (isFive ? 66 : 44), y);
      }
    }
    ctx.restore();

    if (showGuides && spec.scaleType === 'vernier') {
      const matchY = datumY - Core.vernierLineOffset(breakdown.vernierDivision) * pxPerDiv;
      roundedRectPath(ctx, junctionX - 38, matchY - 4, 76, 8, 4);
      ctx.fillStyle = 'rgba(255,149,0,0.24)';
      ctx.fill();
    }

    ctx.restore();
  }

  root.MicrometerRenderer = {
    drawMicrometer,
    drawOpticalLoupe,
    isPointOnLockNut,
    computeLayout,
  };
})(window);
