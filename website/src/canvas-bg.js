// Copper DynamicBackground Canvas 引擎
// 复刻启动器 4 种动态几何背景：driftingGrid / hexLattice / contourField / starfieldDrift
// 支持光标磁吸照亮、切页/切主题 610ms 脉冲加速、以及点击扩散波纹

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

  const pointer = { x: -9999, y: -9999, active: false };
  const ripples = [];
  const stars = Array.from({ length: 96 }, () => ({
    x: Math.random(),
    y: Math.random(),
    r: 0.7 + Math.random() * 1.6,
    speed: 0.15 + Math.random() * 0.55,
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
      pointer.x = e.clientX;
      pointer.y = e.clientY;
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
    return `rgba(${r}, ${g}, ${b}, ${alpha})`;
  }

  function neutralLine(alpha) {
    return isDark ? `rgba(232, 232, 234, ${alpha})` : `rgba(34, 38, 46, ${alpha})`;
  }

  function drawGrid() {
    const step = 48;
    const shift = (phase * 14) % step;

    ctx.lineWidth = 1;
    ctx.strokeStyle = neutralLine(isDark ? 0.055 : 0.07);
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

    // 交点矿石微光 + 光标附近高亮
    const [r, g, b] = rgb();
    for (let x = shift - step; x < width + step; x += step) {
      for (let y = shift - step; y < height + step; y += step) {
        let glow = 0.08;
        if (pointer.active) {
          const dist = Math.hypot(x - pointer.x, y - pointer.y);
          if (dist < 200) {
            glow += (1 - dist / 200) * 0.62;
          }
        }
        if (glow > 0.14 || (((Math.round((x - shift) / step) + Math.round((y - shift) / step)) & 3) === 0)) {
          ctx.fillStyle = `rgba(${r}, ${g}, ${b}, ${glow.toFixed(3)})`;
          ctx.fillRect(x - 1.5, y - 1.5, 3, 3);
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
        if (pointer.active) {
          const d = Math.hypot(cx - pointer.x, cy - pointer.y);
          if (d < 190) boost = (1 - d / 190) * 0.42;
        }
        const wave = Math.sin((col * 0.45 + row * 0.35) - phase * 1.6);
        const pulse = wave > 0.88 ? (wave - 0.88) * 1.8 : 0;

        ctx.strokeStyle = boost + pulse > 0.05
          ? rgba(Math.min(0.6, (isDark ? 0.12 : 0.16) + boost + pulse))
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
      }
    }
  }

  function drawContour() {
    const lines = 11;
    ctx.lineWidth = 1.15;
    for (let i = 0; i < lines; i++) {
      const baseY = (height / (lines - 1)) * i;
      const highlight = i % 3 === 0;
      ctx.strokeStyle = highlight ? rgba(isDark ? 0.22 : 0.28) : neutralLine(isDark ? 0.07 : 0.09);
      ctx.beginPath();
      for (let x = 0; x <= width; x += 28) {
        const n1 = Math.sin(x * 0.0042 + phase * 0.9 + i * 0.55) * 26;
        const n2 = Math.cos(x * 0.009 - phase * 0.6 + i * 0.9) * 12;
        let pull = 0;
        if (pointer.active) {
          const d = Math.hypot(x - pointer.x, baseY - pointer.y);
          if (d < 220) pull = Math.sin((1 - d / 220) * Math.PI) * 18;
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
      const isAccent = s.r > 1.55;
      ctx.fillStyle = isAccent
        ? `rgba(${r}, ${g}, ${b}, ${(tw * 0.72).toFixed(3)})`
        : neutralLine(tw * (isDark ? 0.45 : 0.38));
      ctx.beginPath();
      ctx.arc(x, y, s.r, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  function drawRipples(dt) {
    for (let i = ripples.length - 1; i >= 0; i--) {
      const rp = ripples[i];
      rp.radius += dt * 460;
      rp.alpha -= dt * 0.95;
      if (rp.alpha <= 0) {
        ripples.splice(i, 1);
        continue;
      }
      ctx.strokeStyle = rgba(rp.alpha);
      ctx.lineWidth = 1.6;
      ctx.beginPath();
      ctx.arc(rp.x, rp.y, rp.radius, 0, Math.PI * 2);
      ctx.stroke();
    }
  }

  function drawFrame(dt) {
    ctx.clearRect(0, 0, width, height);

    if (style === 'grid') drawGrid();
    else if (style === 'hex') drawHex();
    else if (style === 'contour') drawContour();
    else if (style === 'starfield') drawStarfield();

    // 光标柔和铜色探照灯
    if (pointer.active) {
      const grad = ctx.createRadialGradient(pointer.x, pointer.y, 0, pointer.x, pointer.y, 240);
      grad.addColorStop(0, rgba(isDark ? 0.11 : 0.09));
      grad.addColorStop(1, rgba(0));
      ctx.fillStyle = grad;
      ctx.fillRect(pointer.x - 240, pointer.y - 240, 480, 480);
    }

    drawRipples(dt);
  }

  function tick(now) {
    const dt = Math.min((now - lastTime) / 1000, 0.05);
    lastTime = now;

    if (!reduceMotion) {
      phase += dt * (0.45 + boostVelocity);
      boostVelocity *= Math.pow(0.06, dt);
      if (boostVelocity < 0.01) boostVelocity = 0;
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
      boostVelocity = 3.2;
      if (reduceMotion) drawFrame(0);
    },
    triggerBoost() {
      boostVelocity = 4.2;
    },
    triggerRipple(x = width * 0.5, y = height * 0.35) {
      if (reduceMotion) return;
      ripples.push({ x, y, radius: 12, alpha: 0.72 });
      boostVelocity = Math.max(boostVelocity, 3.6);
    },
  };
}
