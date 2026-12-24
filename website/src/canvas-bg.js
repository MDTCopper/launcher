// Copper DynamicBackground Canvas 引擎 v2
// 复刻启动器 4 种动态几何背景：driftingGrid / hexLattice / contourField / starfieldDrift
// 增强：阻尼光标探照灯与十字坐标刻度、矿石能量微粒、双环谐波脉冲波纹、切页/切主题动能推进

const THEME_RGB = {
  copper: [200, 160, 110],
  titanium: [129, 176, 227],
  thorium: [229, 135, 221],
  plastanium: [144, 200, 110],
};

export function createCopperCanvas(canvas) {
  if (!canvas) {
    return {
      setTheme() {},
      setMode() {},
      setStyle() {},
      triggerBoost() {},
      triggerRipple() {},
    };
  }

  const ctx = canvas.getContext('2d', { alpha: true });
  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  let width = 0;
  let height = 0;
  let dpr = 1;

  let theme = 'copper';
  let isDark = true;
  let style = 'grid';

  let phase = 0;
  let boostVelocity = 0;
  let lastTime = performance.now();

  const pointer = {
    tx: -9999,
    ty: -9999,
    x: -9999,
    y: -9999,
    active: false,
    alpha: 0,
  };

  const ripples = [];
  const bursts = [];

  // 漂浮矿石能量微粒
  const motes = Array.from({ length: 34 }, () => ({
    x: Math.random(),
    y: Math.random(),
    vx: 0.008 + Math.random() * 0.018,
    vy: -0.004 - Math.random() * 0.012,
    size: 1.2 + Math.random() * 1.9,
    phase: Math.random() * Math.PI * 2,
  }));

  const stars = Array.from({ length: 112 }, () => ({
    x: Math.random(),
    y: Math.random(),
    r: 0.65 + Math.random() * 1.65,
    speed: 0.14 + Math.random() * 0.58,
    twinkle: Math.random() * Math.PI * 2,
  }));

  function resize() {
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    width = window.innerWidth;
    height = window.innerHeight;
    canvas.width = Math.floor(width * dpr);
    canvas.height = Math.floor(height * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    if (reduceMotion) drawFrame(0);
  }

  window.addEventListener('resize', resize, { passive: true });
  window.addEventListener(
    'pointermove',
    (e) => {
      pointer.tx = e.clientX;
      pointer.ty = e.clientY;
      if (!pointer.active) {
        pointer.x = e.clientX;
        pointer.y = e.clientY;
      }
      pointer.active = true;
    },
    { passive: true },
  );
  window.addEventListener('pointerleave', () => {
    pointer.active = false;
  });

  function rgb() {
    return THEME_RGB[theme] || THEME_RGB.copper;
  }

  function rgba(alpha) {
    const [r, g, b] = rgb();
    return `rgba(${r}, ${g}, ${b}, ${Math.max(0, Math.min(1, alpha)).toFixed(3)})`;
  }

  function neutralLine(alpha) {
    return isDark
      ? `rgba(232, 232, 234, ${alpha.toFixed(3)})`
      : `rgba(34, 38, 46, ${alpha.toFixed(3)})`;
  }

  function drawGrid() {
    const step = 48;
    const shift = (phase * 14) % step;

    ctx.lineWidth = 1;
    ctx.strokeStyle = neutralLine(isDark ? 0.055 : 0.072);
    ctx.beginPath();
    for (let x = shift - step; x < width + step; x += step) {
      ctx.moveTo(x, 0);
      ctx.lineTo(x, height);
    }
    for (let y = shift - step; y < height + step; y += step) {
      ctx.moveTo(0, y);
      ctx.lineTo(width, y);
    }
    ctx.stroke();

    // 交点矿石微光 + 阻尼光标磁吸照亮 + 工业十字标尺
    const [r, g, b] = rgb();
    for (let x = shift - step; x < width + step; x += step) {
      for (let y = shift - step; y < height + step; y += step) {
        let glow = 0.075;
        let near = 0;
        if (pointer.alpha > 0.02) {
          const dist = Math.hypot(x - pointer.x, y - pointer.y);
          if (dist < 220) {
            near = (1 - dist / 220) * pointer.alpha;
            glow += near * 0.68;
          }
        }
        const isMajor =
          ((Math.round((x - shift) / step) + Math.round((y - shift) / step)) & 3) === 0;
        if (glow > 0.14 || isMajor) {
          ctx.fillStyle = `rgba(${r}, ${g}, ${b}, ${glow.toFixed(3)})`;
          ctx.fillRect(x - 1.5, y - 1.5, 3, 3);
        }
        if (near > 0.52) {
          ctx.strokeStyle = `rgba(${r}, ${g}, ${b}, ${(near * 0.42).toFixed(3)})`;
          ctx.beginPath();
          ctx.moveTo(x - 5, y);
          ctx.lineTo(x + 5, y);
          ctx.moveTo(x, y - 5);
          ctx.lineTo(x, y + 5);
          ctx.stroke();
        }
      }
    }
  }

  function drawHex() {
    const size = 34;
    const h = size * Math.sqrt(3);
    const dx = size * 1.5;
    const ox = (phase * 12) % (dx * 2);
    const oy = (phase * 7) % h;

    ctx.lineWidth = 1;
    for (let col = -2; col * dx < width + size * 3; col++) {
      for (let row = -2; row * h < height + h * 2; row++) {
        const cx = col * dx + ox;
        const cy = row * h + (col & 1 ? h / 2 : 0) + oy;
        let boost = 0;
        if (pointer.alpha > 0.02) {
          const d = Math.hypot(cx - pointer.x, cy - pointer.y);
          if (d < 210) boost = (1 - d / 210) * 0.48 * pointer.alpha;
        }
        const wave = Math.sin(col * 0.45 + row * 0.35 - phase * 1.6);
        const pulse = wave > 0.86 ? (wave - 0.86) * 2.1 : 0;

        ctx.strokeStyle =
          boost + pulse > 0.05
            ? rgba(Math.min(0.65, (isDark ? 0.12 : 0.16) + boost + pulse))
            : neutralLine(isDark ? 0.06 : 0.08);

        ctx.beginPath();
        for (let i = 0; i < 6; i++) {
          const ang = (Math.PI / 3) * i;
          const px = cx + size * Math.cos(ang);
          const py = cy + size * Math.sin(ang);
          if (i === 0) ctx.moveTo(px, py);
          else ctx.lineTo(px, py);
        }
        ctx.closePath();
        ctx.stroke();

        if (boost > 0.22) {
          ctx.fillStyle = rgba(boost * 0.16);
          ctx.fill();
        }
      }
    }
  }

  function drawContour() {
    const lines = 12;
    ctx.lineWidth = 1.15;
    for (let i = 0; i < lines; i++) {
      const baseY = (height / (lines - 1)) * i;
      const highlight = i % 3 === 0;
      ctx.strokeStyle = highlight
        ? rgba(isDark ? 0.24 : 0.3)
        : neutralLine(isDark ? 0.07 : 0.09);
      ctx.beginPath();
      for (let x = 0; x <= width; x += 26) {
        const n1 = Math.sin(x * 0.0042 + phase * 0.9 + i * 0.55) * 26;
        const n2 = Math.cos(x * 0.009 - phase * 0.6 + i * 0.9) * 12;
        let pull = 0;
        if (pointer.alpha > 0.02) {
          const d = Math.hypot(x - pointer.x, baseY - pointer.y);
          if (d < 230) pull = Math.sin((1 - d / 230) * Math.PI) * 22 * pointer.alpha;
        }
        const y = baseY + n1 + n2 + pull;
        if (x === 0) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      }
      ctx.stroke();
    }
  }

  function drawStarfield() {
    const [r, g, b] = rgb();
    for (const s of stars) {
      const x = ((s.x * width + phase * 18 * s.speed) % (width + 20)) - 10;
      const y = ((s.y * height + phase * 6 * s.speed) % (height + 20)) - 10;
      const tw = 0.35 + 0.65 * (0.5 + 0.5 * Math.sin(phase * 2.2 + s.twinkle));
      const isAccent = s.r > 1.5;
      ctx.fillStyle = isAccent
        ? `rgba(${r}, ${g}, ${b}, ${(tw * 0.78).toFixed(3)})`
        : neutralLine(tw * (isDark ? 0.48 : 0.4));
      ctx.beginPath();
      ctx.arc(x, y, s.r, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  function drawAmbientMotes(dt) {
    if (reduceMotion) return;
    const speedMul = 1 + boostVelocity * 1.4;
    for (const m of motes) {
      m.x = (m.x + m.vx * dt * speedMul + 1) % 1;
      m.y = (m.y + m.vy * dt * speedMul + 1) % 1;
      const px = m.x * width;
      const py = m.y * height;
      const pulse = 0.4 + 0.6 * (0.5 + 0.5 * Math.sin(phase * 2.4 + m.phase));
      ctx.fillStyle = rgba((isDark ? 0.28 : 0.24) * pulse);
      ctx.fillRect(px - m.size * 0.5, py - m.size * 0.5, m.size, m.size);
    }
  }

  function drawRipplesAndBursts(dt) {
    for (let i = ripples.length - 1; i >= 0; i--) {
      const rp = ripples[i];
      rp.radius += dt * rp.speed;
      rp.alpha -= dt * rp.decay;
      if (rp.alpha <= 0) {
        ripples.splice(i, 1);
        continue;
      }
      ctx.strokeStyle = rgba(rp.alpha);
      ctx.lineWidth = rp.lineWidth;
      ctx.beginPath();
      ctx.arc(rp.x, rp.y, rp.radius, 0, Math.PI * 2);
      ctx.stroke();
    }

    for (let i = bursts.length - 1; i >= 0; i--) {
      const p = bursts[i];
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vx *= Math.pow(0.18, dt);
      p.vy *= Math.pow(0.18, dt);
      p.alpha -= dt * 1.35;
      if (p.alpha <= 0) {
        bursts.splice(i, 1);
        continue;
      }
      ctx.fillStyle = rgba(p.alpha);
      ctx.fillRect(p.x - p.size * 0.5, p.y - p.size * 0.5, p.size, p.size);
    }
  }

  function drawFrame(dt) {
    ctx.clearRect(0, 0, width, height);

    if (style === 'grid') drawGrid();
    else if (style === 'hex') drawHex();
    else if (style === 'contour') drawContour();
    else if (style === 'starfield') drawStarfield();

    drawAmbientMotes(dt);

    // 阻尼光标铜色探照灯
    if (pointer.alpha > 0.01) {
      const radius = 260;
      const grad = ctx.createRadialGradient(
        pointer.x,
        pointer.y,
        0,
        pointer.x,
        pointer.y,
        radius,
      );
      grad.addColorStop(0, rgba((isDark ? 0.12 : 0.095) * pointer.alpha));
      grad.addColorStop(0.5, rgba((isDark ? 0.045 : 0.035) * pointer.alpha));
      grad.addColorStop(1, rgba(0));
      ctx.fillStyle = grad;
      ctx.fillRect(pointer.x - radius, pointer.y - radius, radius * 2, radius * 2);
    }

    drawRipplesAndBursts(dt);
  }

  function tick(now) {
    const dt = Math.min((now - lastTime) / 1000, 0.05);
    lastTime = now;

    if (!reduceMotion) {
      phase += dt * (0.45 + boostVelocity);
      boostVelocity *= Math.pow(0.06, dt);
      if (boostVelocity < 0.01) boostVelocity = 0;

      // 光标柔和阻尼跟随
      const ease = 1 - Math.pow(0.001, dt);
      pointer.x += (pointer.tx - pointer.x) * ease;
      pointer.y += (pointer.ty - pointer.y) * ease;
      const targetAlpha = pointer.active ? 1 : 0;
      pointer.alpha += (targetAlpha - pointer.alpha) * Math.min(1, dt * 6);
    }

    drawFrame(dt);
    if (!reduceMotion) {
      requestAnimationFrame(tick);
    }
  }

  resize();
  if (!reduceMotion) {
    requestAnimationFrame(tick);
  } else {
    drawFrame(0);
  }

  return {
    setTheme(next) {
      theme = next;
      if (reduceMotion) drawFrame(0);
    },
    setMode(next) {
      isDark = next === 'dark';
      if (reduceMotion) drawFrame(0);
    },
    setStyle(next) {
      style = next;
      boostVelocity = 3.4;
      if (reduceMotion) drawFrame(0);
    },
    triggerBoost() {
      boostVelocity = 4.4;
    },
    triggerRipple(x = width * 0.5, y = height * 0.35) {
      if (reduceMotion) return;
      ripples.push(
        { x, y, radius: 10, alpha: 0.78, speed: 480, decay: 0.95, lineWidth: 1.8 },
        { x, y, radius: 4, alpha: 0.45, speed: 300, decay: 0.85, lineWidth: 1.1 },
      );
      for (let i = 0; i < 12; i++) {
        const angle = (Math.PI * 2 * i) / 12 + (Math.random() - 0.5) * 0.3;
        const speed = 90 + Math.random() * 140;
        bursts.push({
          x,
          y,
          vx: Math.cos(angle) * speed,
          vy: Math.sin(angle) * speed,
          size: 2.2 + Math.random() * 1.8,
          alpha: 0.85,
        });
      }
      boostVelocity = Math.max(boostVelocity, 3.8);
    },
  };
}
