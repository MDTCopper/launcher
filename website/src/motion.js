// Copper 官网滚动动效：顶栏进度条、首屏窗口轻视差、StageItem 错峰进场

const STAGE_SELECTOR = [
  '.section-head',
  '.feature-card',
  '.design-panel',
  '.platform-card',
  '.download-notes li',
].join(', ');

const PARALLAX_RATIO = 0.045;
const PARALLAX_LIMIT = 22;
const STAGGER_STEP = 55;
const STAGGER_LIMIT = 5;

export function bindScrollEffects() {
  const progress = document.querySelector('[data-role="scroll-progress"]');
  const parallaxTarget = reducedMotion() ? null : document.querySelector('.hero-window');
  let scheduled = false;

  const apply = () => {
    scheduled = false;

    const scrolled = window.scrollY;
    const scrollable = document.documentElement.scrollHeight - window.innerHeight;

    if (progress) {
      const ratio = scrollable > 0 ? Math.min(scrolled / scrollable, 1) : 0;
      progress.style.setProperty('--scroll-progress', ratio.toFixed(4));
    }

    if (parallaxTarget) {
      const offset = Math.min(scrolled * PARALLAX_RATIO, PARALLAX_LIMIT);
      parallaxTarget.style.transform = `translate3d(0, ${offset.toFixed(2)}px, 0)`;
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

export function bindReveal() {
  if (reducedMotion() || !('IntersectionObserver' in window)) {
    return;
  }

  const targets = [...document.querySelectorAll(STAGE_SELECTOR)].filter(needsReveal);
  if (targets.length === 0) {
    return;
  }

  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) {
          continue;
        }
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
