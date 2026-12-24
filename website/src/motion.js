// 动效系统：顶栏滚动进度、导航当前分节联动、卡片光标金属光泽、首屏窗口3D倾斜、StageItem错峰进场

const STAGE_SELECTOR = [
  '.section-head',
  '.showcase-shell',
  '.bento-card',
  '.lab-panel',
  '.platform-card',
  '.download-notes li',
].join(', ');

const STAGGER_STEP = 55;
const STAGGER_LIMIT = 5;

export function bindScrollEffects() {
  const progress = document.querySelector('[data-role="scroll-progress"]');
  const navLinks = [...document.querySelectorAll('.site-nav a[href^="#"]')];
  const sections = navLinks
    .map((link) => ({
      link,
      target: document.querySelector(link.getAttribute('href')),
    }))
    .filter((entry) => entry.target);

  let scheduled = false;

  const apply = () => {
    scheduled = false;
    const scrolled = window.scrollY;
    const scrollable = document.documentElement.scrollHeight - window.innerHeight;
    if (progress) {
      const ratio = scrollable > 0 ? Math.min(scrolled / scrollable, 1) : 0;
      progress.style.setProperty('--scroll-progress', ratio.toFixed(4));
    }

    if (sections.length > 0) {
      const probe = scrolled + 140;
      let active = null;
      for (const item of sections) {
        if (item.target.offsetTop <= probe) {
          active = item.link;
        }
      }
      for (const item of sections) {
        item.link.classList.toggle('is-active', item.link === active);
      }
    }
  };

  const schedule = () => {
    if (scheduled) return;
    scheduled = true;
    requestAnimationFrame(apply);
  };

  apply();
  window.addEventListener('scroll', schedule, { passive: true });
  window.addEventListener('resize', schedule, { passive: true });
}

export function bindCardSpotlight() {
  if (reducedMotion() || window.matchMedia('(pointer: coarse)').matches) {
    return;
  }

  document.addEventListener(
    'pointermove',
    (event) => {
      const card = event.target.closest?.('.cu-glow-card');
      if (!card) return;
      const rect = card.getBoundingClientRect();
      card.style.setProperty('--mx', `${(event.clientX - rect.left).toFixed(1)}px`);
      card.style.setProperty('--my', `${(event.clientY - rect.top).toFixed(1)}px`);
    },
    { passive: true },
  );
}

export function bindHeroTilt() {
  if (reducedMotion() || window.matchMedia('(pointer: coarse)').matches) {
    return;
  }

  const stage = document.querySelector('.hero-stage');
  const win = document.querySelector('.hero-window');
  const companion = document.querySelector('.hero-mobile-float');
  if (!stage || !win) return;

  stage.addEventListener('pointermove', (event) => {
    const rect = stage.getBoundingClientRect();
    const nx = (event.clientX - rect.left) / rect.width - 0.5;
    const ny = (event.clientY - rect.top) / rect.height - 0.5;
    const rx = (-ny * 5.2).toFixed(2);
    const ry = (nx * 6.2).toFixed(2);
    win.style.transform = `rotateX(${rx}deg) rotateY(${ry}deg)`;
    if (companion) {
      const tx = (nx * 14).toFixed(1);
      const ty = (ny * 10).toFixed(1);
      companion.style.transform = `translate3d(${tx}px, ${ty}px, 28px) rotateY(${(nx * 4).toFixed(1)}deg)`;
    }
  });

  stage.addEventListener('pointerleave', () => {
    win.style.transform = 'rotateX(0deg) rotateY(0deg)';
    if (companion) {
      companion.style.transform = '';
    }
  });
}

export function bindReveal() {
  if (reducedMotion() || !('IntersectionObserver' in window)) {
    return;
  }

  const targets = [...document.querySelectorAll(STAGE_SELECTOR)].filter(needsReveal);
  if (targets.length === 0) return;

  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        entry.target.classList.add('is-visible');
        observer.unobserve(entry.target);
      }
    },
    { rootMargin: '0px 0px -6% 0px', threshold: 0.05 },
  );

  for (const node of targets) {
    node.style.setProperty('--stage-delay', `${staggerDelay(node)}ms`);
    node.classList.add('stage-pending');
    observer.observe(node);
  }
}

function needsReveal(node) {
  return !node.classList.contains('stage-pending') && node.getBoundingClientRect().top > window.innerHeight;
}

function staggerDelay(node) {
  const siblings = [...node.parentElement.children].filter((child) => child.matches(STAGE_SELECTOR));
  return Math.min(siblings.indexOf(node), STAGGER_LIMIT) * STAGGER_STEP;
}

function reducedMotion() {
  return window.matchMedia('(prefers-reduced-motion: reduce)').matches;
}
