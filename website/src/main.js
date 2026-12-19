import { loadChannels, detectPlatform } from './release.js';
import { bindCardSpotlight, bindHeroTilt, bindReveal, bindScrollEffects } from './motion.js';
import { createCopperCanvas } from './canvas-bg.js';

const PLATFORM_NAMES = { windows: 'Windows', linux: 'Linux', android: 'Android' };
const VALID_THEMES = new Set(['copper', 'titanium', 'thorium', 'plastanium']);
const VALID_MODES = new Set(['dark', 'light']);
const VALID_BGS = new Set(['grid', 'hex', 'contour', 'starfield']);

const STORAGE_KEYS = {
  theme: 'copper_site_theme',
  mode: 'copper_site_mode',
  bg: 'copper_site_bg',
};

const DOCK_PROFILES = {
  v149: { label: 'v149 · 正式版', meta: 'Java 17 · 独立存档 · 堆内存自动 2.5G' },
  be: { label: 'BE-26204 · 预览版', meta: 'ART Wrapper / Java 21 · Delta 云存档已就绪' },
  classic: { label: 'v104 · Classic', meta: '自动匹配 Java 8 · 经典时代隔离目录' },
};

const SUN_ICON = `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="4"></circle><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"></path></svg>`;
const MOON_ICON = `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"></path></svg>`;

const channelNodes = new Map(
  [...document.querySelectorAll('[data-channel]')].map((node) => [node.dataset.channel, node]),
);

const root = document.documentElement;
const header = document.querySelector('[data-role="site-header"]');
const statusNode = document.querySelector('[data-role="status"]');
const statusTextNode = document.querySelector('[data-role="status-text"]');
const fallbackNode = document.querySelector('[data-role="fallback"]');
const heroHint = document.querySelector('[data-role="hero-hint"]');
const heroDownload = document.getElementById('hero-download');
const modeToggle = document.querySelector('[data-role="mode-toggle"]');
const themeColorMeta = document.getElementById('theme-color-meta');
const dockStatusNode = document.querySelector('[data-role="dock-status"]');
const dockLaunchBtn = document.querySelector('[data-role="dock-launch"]');

const canvasEngine = createCopperCanvas(document.getElementById('copper-bg-canvas'));
const platform = detectPlatform();
let activeDockVersion = 'v149';

initAppearance();
initHeroDock();
start();

function initAppearance() {
  const savedTheme = readStorage(STORAGE_KEYS.theme);
  const savedMode = readStorage(STORAGE_KEYS.mode);
  const savedBg = readStorage(STORAGE_KEYS.bg);

  const initialTheme = VALID_THEMES.has(savedTheme) ? savedTheme : 'copper';
  const initialMode = VALID_MODES.has(savedMode) ? savedMode : 'dark';
  const initialBg = VALID_BGS.has(savedBg) ? savedBg : 'grid';

  applyTheme(initialTheme, false);
  applyMode(initialMode, false);
  applyBg(initialBg, false);

  document.querySelectorAll('[data-set-theme]').forEach((btn) => {
    btn.addEventListener('click', (e) => {
      applyTheme(btn.dataset.setTheme, true);
      canvasEngine.triggerRipple(e.clientX, e.clientY);
    });
  });

  document.querySelectorAll('[data-set-bg]').forEach((btn) => {
    btn.addEventListener('click', () => applyBg(btn.dataset.setBg, true));
  });

  if (modeToggle) {
    modeToggle.addEventListener('click', (e) => {
      const next = root.dataset.mode === 'dark' ? 'light' : 'dark';
      applyMode(next, true);
      canvasEngine.triggerRipple(e.clientX, e.clientY);
    });
  }
}

function applyTheme(theme, persist) {
  if (!VALID_THEMES.has(theme)) return;
  root.dataset.theme = theme;
  canvasEngine.setTheme(theme);
  document.querySelectorAll('[data-set-theme]').forEach((btn) => {
    btn.setAttribute('aria-pressed', String(btn.dataset.setTheme === theme));
  });
  if (persist) writeStorage(STORAGE_KEYS.theme, theme);
}

function applyMode(mode, persist) {
  if (!VALID_MODES.has(mode)) return;
  root.dataset.mode = mode;
  canvasEngine.setMode(mode);
  if (modeToggle) {
    modeToggle.innerHTML = mode === 'dark' ? SUN_ICON : MOON_ICON;
    modeToggle.title = mode === 'dark' ? '切换到浅色模式' : '切换到深色模式';
  }
  if (themeColorMeta) {
    themeColorMeta.setAttribute('content', mode === 'dark' ? '#0e0e0f' : '#dfe1e5');
  }
  if (persist) writeStorage(STORAGE_KEYS.mode, mode);
}

function applyBg(bg, persist) {
  if (!VALID_BGS.has(bg)) return;
  root.dataset.bg = bg;
  canvasEngine.setStyle(bg);
  document.querySelectorAll('[data-set-bg]').forEach((btn) => {
    btn.setAttribute('aria-pressed', String(btn.dataset.setBg === bg));
  });
  if (persist) writeStorage(STORAGE_KEYS.bg, bg);
}

function initHeroDock() {
  const verButtons = document.querySelectorAll('[data-dock-ver]');
  verButtons.forEach((btn) => {
    btn.addEventListener('click', () => {
      activeDockVersion = btn.dataset.dockVer;
      verButtons.forEach((item) => {
        item.setAttribute('aria-pressed', String(item === btn));
      });
      const profile = DOCK_PROFILES[activeDockVersion];
      if (dockStatusNode && profile) {
        dockStatusNode.textContent = profile.meta;
      }
      canvasEngine.triggerBoost();
    });
  });

  if (dockLaunchBtn) {
    dockLaunchBtn.addEventListener('click', (e) => {
      const profile = DOCK_PROFILES[activeDockVersion];
      canvasEngine.triggerRipple(e.clientX, e.clientY);
      if (dockStatusNode && profile) {
        dockStatusNode.textContent = `脉冲已触发 · ${profile.label} 启动流程就绪`;
      }
    });
  }
}

async function start() {
  bindHeaderShadow();
  bindScrollEffects();
  bindCardSpotlight();
  bindHeroTilt();
  bindReveal();

  if (platform && heroDownload) {
    heroDownload.textContent = `下载 ${PLATFORM_NAMES[platform]} 版`;
  }

  try {
    const channels = await loadChannels();
    renderChannels(channels);
    markDetectedPlatform();
    const matrix = statusNode.querySelector('.dot-matrix');
    if (matrix) matrix.hidden = true;
    statusTextNode.textContent = `以上版本信息读取于 ${clockNow()}`;
  } catch (error) {
    statusNode.hidden = true;
    fallbackNode.hidden = false;
    console.warn('[website] 读取版本信息失败', error);
  }

  bindReveal();
}

function renderChannels(channels) {
  for (const [key, node] of channelNodes) {
    const channel = channels[key];
    const grid = node.querySelector('[data-role="platforms"]');
    const empty = node.querySelector('[data-role="empty"]');
    const version = node.querySelector('[data-role="channel-version"]');

    grid.replaceChildren();
    if (!channel || countVariants(channel) === 0) {
      empty.hidden = false;
      continue;
    }

    empty.hidden = true;
    renderChannelVersion(version, channel);
    for (const platformInfo of channel.platforms) {
      grid.append(buildPlatformCard(platformInfo));
    }
  }
}

function renderChannelVersion(node, channel) {
  const notes = el('a', null, '更新说明');
  notes.href = channel.url;
  notes.target = '_blank';
  notes.rel = 'noreferrer noopener';

  node.replaceChildren(
    document.createTextNode(`${channel.label} · ${formatDate(channel.publishedAt)} 发布 · `),
    notes,
  );
}

function buildPlatformCard(platformInfo) {
  const card = el('article', 'cu-panel cu-glow-card platform-card');
  card.dataset.platform = platformInfo.id;

  const head = el('header', 'platform-head');
  head.append(el('h4', null, platformInfo.name), el('span', 'platform-hint', platformInfo.hint));
  card.append(head);

  if (platformInfo.variants.length === 0) {
    card.append(el('p', 'variant-empty', '该通道暂无这个平台的产物。'));
    return card;
  }

  const list = el('ul', 'variant-list');
  for (const variant of platformInfo.variants) {
    list.append(buildVariantRow(variant));
  }
  card.append(list);
  return card;
}

function buildVariantRow(variant) {
  const info = el('div', 'variant-info');

  const label = el('p', 'variant-label');
  label.append(el('span', null, variant.label), el('span', 'variant-size', formatSize(variant.size)));

  const fileName = el('p', 'variant-file', variant.fileName);
  fileName.title = variant.fileName;

  info.append(label, el('p', 'variant-note', variant.note), fileName);

  const download = el('a', 'cu-btn cu-btn-secondary cu-btn-standard', '下载');
  download.href = variant.url;
  download.rel = 'noreferrer noopener';

  const row = el('li', 'variant');
  row.append(info, download);
  return row;
}

function markDetectedPlatform() {
  if (!platform) return;

  const markers = document.querySelectorAll(`[data-platform="${platform}"] .platform-head`);
  markers.forEach((head) => head.append(el('span', 'cu-badge cu-badge-accent', '你的平台')));

  if (markers.length > 0 && heroHint) {
    heroHint.textContent = `已识别到 ${PLATFORM_NAMES[platform]}，已在下载区高亮标注；当前全部产物均为内测版`;
  }
}

function bindHeaderShadow() {
  const sync = () => header.classList.toggle('is-scrolled', window.scrollY > 8);
  sync();
  window.addEventListener('scroll', sync, { passive: true });
}

function countVariants(channel) {
  return channel.platforms.reduce((total, platformInfo) => total + platformInfo.variants.length, 0);
}

function formatSize(bytes) {
  if (!bytes) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  let value = bytes;
  let unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  const digits = unit === 0 || value >= 100 ? 0 : 1;
  return `${value.toFixed(digits)} ${units[unit]}`;
}

function formatDate(iso) {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '';
  return new Intl.DateTimeFormat('zh-CN', { year: 'numeric', month: '2-digit', day: '2-digit' }).format(date);
}

function clockNow() {
  const now = new Date();
  return `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
}

function readStorage(key) {
  try {
    return window.localStorage.getItem(key);
  } catch {
    return null;
  }
}

function writeStorage(key, value) {
  try {
    window.localStorage.setItem(key, value);
  } catch {
    // 隐私模式静默忽略
  }
}

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}
