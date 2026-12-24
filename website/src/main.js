import { loadChannels, detectPlatform } from './release.js';
import { bindCardSpotlight, bindHeroTilt, bindReveal, bindScrollEffects } from './motion.js';
import { createCopperCanvas } from './canvas-bg.js';

const BASE = import.meta.env.BASE_URL || '/';
const assetUrl = (rel) => `${BASE}${rel.replace(/^\/+/, '')}`;

const PLATFORM_NAMES = { windows: 'Windows', linux: 'Linux', android: 'Android' };
const VALID_THEMES = new Set(['copper', 'titanium', 'thorium', 'plastanium']);
const VALID_MODES = new Set(['dark', 'light']);
const VALID_BGS = new Set(['grid', 'hex', 'contour', 'starfield']);

const THEME_META = {
  copper: { name: 'Copper', hex: '#C8A06E' },
  titanium: { name: 'Titanium', hex: '#81B0E3' },
  thorium: { name: 'Thorium', hex: '#E587DD' },
  plastanium: { name: 'Plastanium', hex: '#90C86E' },
};

const STORAGE_KEYS = {
  theme: 'copper_site_theme',
  mode: 'copper_site_mode',
  bg: 'copper_site_bg',
};

// 6 大实机渲染界面元数据（含热点坐标与解说）
const SHOWCASE_ORDER = ['home', 'versions', 'download', 'mods', 'settings', 'mobile'];

const SHOWCASE_ITEMS = {
  home: {
    id: 'home',
    tag: 'HOME WORKSTATION',
    windowTitle: 'Copper Launcher · 主页工作台',
    title: '主页工作台：模数看板与悬浮启动岛',
    desc: '自由编排「最近游玩 / 云存档 / 实例概览 / 快捷切换」栅格卡片，底部悬浮启动岛一键切换并拉起游戏，自动跟随网页深浅模式切换实机明暗截图。',
    dockStatus: 'v159.7 正式版 · Copper · 独立隔离目录 · 228.8h',
    modeBadge: '随网页明暗联动',
    layout: 'desktop',
    srcDark: 'screenshots/home-dark.png',
    srcLight: 'screenshots/home-light.png',
    alt: 'Copper Launcher 主页工作台：模数看板卡片、漂移网格动态背景与底部悬浮启动岛',
    pins: [
      {
        x: 24,
        y: 20,
        title: '模数栅格看板',
        detail: '卡片支持拖拽排序、窄/宽跨度切换与随时增删，汇总累计游玩时长与最近启动记录。',
      },
      {
        x: 49,
        y: 19,
        title: 'MDTBBS 云存档直显',
        detail: '登录论坛账号后实时展示当前版本云槽位绑定与同步态，一键直达版本云同步设置。',
      },
      {
        x: 61,
        y: 92,
        title: '三态悬浮启动岛',
        detail: '支持底部悬浮岛、右下启动舱、左右双锚点三套形态平滑变形，集成 6 态启动状态机。',
      },
    ],
  },
  versions: {
    id: 'versions',
    tag: 'MULTI-VERSION',
    windowTitle: 'Copper Launcher · 版本管理',
    title: '版本管理：多目录隔离与全时代识别',
    desc: '支持正式版、BE 预览版、Classic 经典时代、Steam 正版与本地导入实例并存；每张版本卡片清晰标注加载器、本体格式、隔离状态与游玩时长。',
    dockStatus: '6 个隔离实例 · 正式 / Copper / BE / Classic / Steam',
    modeBadge: 'v0.2 实机渲染',
    layout: 'desktop',
    srcDark: 'screenshots/versions.png',
    alt: 'Copper Launcher 版本选择与管理页：多目录侧栏、版本筛选与隔离卡片网格',
    pins: [
      {
        x: 20,
        y: 24,
        title: '多版本目录侧栏',
        detail: '按文件夹组织原版与整合包，底部集成添加目录、导入本地 JAR/APK 与扫描 Steam 正版。',
      },
      {
        x: 42,
        y: 49,
        title: '徽标与独立隔离',
        detail: '自动区分 Copper / 原版 / 测试 / Steam 与 JAR / APK 格式标签，每个实例拥有独立存档。',
      },
      {
        x: 84,
        y: 35,
        title: '卡片 / 列表双视图',
        detail: '结合搜索、分类标签、收藏过滤与排序器，版本再多也能毫秒定位。',
      },
    ],
  },
  download: {
    id: 'download',
    tag: 'RELEASE CATALOG',
    windowTitle: 'Copper Launcher · Mindustry 下载',
    title: '版本下载：193 个历史构建与离线快照',
    desc: '内置 Anuken 官方全历史版本离线快照，按 v8+ / v7 / v6 / v5 / v4 / v3 时代分段浏览；置顶最新正式版与 Bleeding Edge 预览版，优先走国内高速源。',
    dockStatus: '共 193 个官方构建 · 优先国内 CDN + SHA-256 校验',
    modeBadge: '等高线背景',
    layout: 'desktop',
    srcDark: 'screenshots/download.png',
    alt: 'Copper Launcher Mindustry 版本下载页：时代分类侧栏、最新正式版与 BE 预览版列表',
    pins: [
      {
        x: 20,
        y: 32,
        title: '按大版本时代分段',
        detail: '从 v8+ 前沿构建到 v3 远古时代清晰归类，自动为旧时代匹配对应 Java 运行环境。',
      },
      {
        x: 56,
        y: 36,
        title: '最新版本快捷区',
        detail: '顶部固定最新正式版与 Bleeding Edge 预览版入口，支持一键拉取或按指定 build 下载。',
      },
      {
        x: 88,
        y: 65,
        title: '国内高速源优先',
        detail: '自动探测国内 CDN 与 GitHub 镜像延迟，下载完成自动执行 SHA-256 完整性校验。',
      },
    ],
  },
  mods: {
    id: 'mods',
    tag: 'MOD MANAGER',
    windowTitle: 'Copper Launcher · 模组中心',
    title: '模组中心：双轨启停与拖放管理',
    desc: '并行读取 .jar / .zip 模组清单与图标，同时管理原版模组与 CopperLoader 原生模组；启停同步改写 settings.bin 与 .disable 后缀，支持多选、拖动连选与拖入导入。',
    dockStatus: '6 个已解析模组 · 原版 + Copper 原生双轨 · 拖放导入',
    modeBadge: 'v0.2 实机渲染',
    layout: 'desktop',
    srcDark: 'screenshots/mods.png',
    alt: 'Copper Launcher 版本设置模组管理页：已安装模组列表、图标与一键启停开关',
    pins: [
      {
        x: 47,
        y: 14,
        title: '版本身份头卡',
        detail: '聚合展示当前版本加载器、本体格式、累计时长，一键直达目录打开、分享与收藏。',
      },
      {
        x: 78,
        y: 34,
        title: '多选与批量操作',
        detail: '支持单击多选、右键菜单、拖入导入模组包与拖出分享，适配卡片与列表双形态。',
      },
      {
        x: 91,
        y: 60,
        title: '同步状态开关',
        detail: '切换启停同时同步 Mindustry settings.bin 配置，避免进游戏后模组状态不同步。',
      },
    ],
  },
  settings: {
    id: 'settings',
    tag: 'APPEARANCE & THEMES',
    windowTitle: 'Copper Launcher · 钛蓝主题与设置',
    title: '主题与外观：4 套矿石色板与蜂窝晶格',
    desc: '图为启动器切换「钛蓝 Titanium + 蜂窝六边」后的真实截图。内置黄铜、钛蓝、钍粉、塑钢绿 4 套 HCT 种子色板、深浅模式与 4 种动态几何背景，零重启实时生效。',
    dockStatus: 'Titanium 钛蓝主题 · 蜂窝六边晶格 · Skia 桌面渲染',
    modeBadge: '钛蓝实机',
    layout: 'desktop',
    srcDark: 'screenshots/settings.png',
    alt: 'Copper Launcher 设置页：钛蓝主题、六边形晶格背景、4 套矿石主题色与动态背景配置',
    pins: [
      {
        x: 52,
        y: 74,
        title: '4 套矿石主题色',
        detail: '黄铜、钛蓝、钍粉、塑钢绿由 HCT 算法派生整套高对比度语义色阶，桌面图标同步切换。',
      },
      {
        x: 84,
        y: 85,
        title: '深色 / 浅色 / 跟随系统',
        detail: '完整适配明暗双色体系，发丝描边、磨砂卡片与状态语义色保持一致可读性。',
      },
      {
        x: 85,
        y: 96,
        title: '4 种动态背景纹理',
        detail: '支持漂移网格、蜂窝六边、等高线场与星场漂移，并可选「仅切页动」零后台功耗。',
      },
    ],
  },
  mobile: {
    id: 'mobile',
    tag: 'ANDROID ADAPTIVE',
    windowTitle: 'Copper Launcher · Android 竖屏',
    title: '移动竖屏形态：底部浮岛与 ART 双引擎',
    desc: '390px 窄屏与 Android 手机自动切换单手竖屏布局：左侧导航收进底部悬浮岛，支持内置 Copper ART Wrapper 直跑已装 APK 与桥接运行桌面 JAR。',
    dockStatus: 'Android arm64-v8a · ART Wrapper · 底部浮岛导航',
    modeBadge: '竖屏实机',
    layout: 'mobile',
    srcDark: 'screenshots/mobile.png',
    alt: 'Copper Launcher Android 竖屏实机界面：单列主页看板、启动按钮与底部悬浮导航岛',
    pins: [],
  },
};

const ERA_SPECS = {
  ancient: 'v3 – v4（build 33 – 94）· 自动匹配 Java 8 · 内置 Classic 远古资产补全',
  classic: 'v5 Classic（build 95 – 104）· 经典工业时代 · 独立数据目录防止污染新版存档',
  modern: 'v7 – v8（v146 – v159.7）· Java 17/21 · 完整隔离目录、CopperLoader 与增量云存档',
  be: 'Bleeding Edge & Steam · 自动识别 Steam 正版安装路径 · BE 每日构建一键拉取',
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

const heroShotImg = document.getElementById('hero-shot-img');
const heroShotWrap = document.querySelector('[data-role="hero-shot-wrap"]');
const heroWindowTitle = document.querySelector('[data-role="hero-window-title"]');
const dockStatusNode = document.querySelector('[data-role="dock-status"]');
const dockModeBadge = document.querySelector('[data-role="dock-mode-badge"]');
const dockLaunchBtn = document.querySelector('[data-role="dock-launch"]');
const dockLaunchText = document.querySelector('[data-role="dock-launch-text"]');
const heroZoomBtn = document.querySelector('[data-role="hero-zoom"]');
const openMobileShowcaseBtn = document.querySelector('[data-role="open-mobile-showcase"]');

const scTag = document.querySelector('[data-role="sc-tag"]');
const scTitle = document.querySelector('[data-role="sc-title"]');
const scViewport = document.querySelector('[data-role="sc-viewport"]');
const scFrame = document.querySelector('[data-role="sc-frame"]');
const scImg = document.querySelector('[data-role="sc-img"]');
const scPins = document.querySelector('[data-role="sc-pins"]');
const scHighlights = document.querySelector('[data-role="sc-highlights"]');
const scMobileSpec = document.querySelector('[data-role="sc-mobile-spec"]');
const scPinsToggle = document.querySelector('[data-role="sc-pins-toggle"]');
const scLightboxBtn = document.querySelector('[data-role="sc-lightbox"]');

const lbRoot = document.querySelector('[data-role="lightbox"]');
const lbTag = document.querySelector('[data-role="lb-tag"]');
const lbTitle = document.querySelector('[data-role="lb-title"]');
const lbImg = document.querySelector('[data-role="lb-img"]');
const lbDesc = document.querySelector('[data-role="lb-desc"]');
const lbPrev = document.querySelector('[data-role="lb-prev"]');
const lbNext = document.querySelector('[data-role="lb-next"]');

const labSeedHex = document.querySelector('[data-role="lab-seed-hex"]');
const labSwitch = document.querySelector('[data-role="lab-switch"]');
const labRamSlider = document.querySelector('[data-role="lab-ram-slider"]');
const labRamVal = document.querySelector('[data-role="lab-ram-val"]');
const labRamDesc = document.querySelector('[data-role="lab-ram-desc"]');
const labPulseBtn = document.querySelector('[data-role="lab-pulse-btn"]');

const canvasEngine = createCopperCanvas(document.getElementById('copper-bg-canvas'));
const platform = detectPlatform();

let activeHeroView = 'home';
let activeShowcaseId = 'home';
let activePinIndex = 0;
let showPins = true;
let lightboxId = null;
let launchTimer = null;

initAppearance();
initHeroDock();
initShowcase();
initLightbox();
initBentoInteractions();
initDesignLabSandbox();
start();

function resolveShotSrc(item) {
  const isLight = root.dataset.mode === 'light';
  const rel = isLight && item.srcLight ? item.srcLight : item.srcDark;
  return assetUrl(rel);
}

function triggerScanFlash(container) {
  if (!container) return;
  container.classList.remove('is-scanning');
  void container.offsetWidth;
  container.classList.add('is-scanning');
}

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
  if (labSeedHex && THEME_META[theme]) {
    labSeedHex.textContent = `${THEME_META[theme].name} · ${THEME_META[theme].hex}`;
  }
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
  syncModeLinkedShots();
  if (persist) writeStorage(STORAGE_KEYS.mode, mode);
}

function syncModeLinkedShots() {
  const heroItem = SHOWCASE_ITEMS[activeHeroView];
  if (heroItem && heroItem.srcLight && heroShotImg) {
    heroShotImg.src = resolveShotSrc(heroItem);
  }
  const scItem = SHOWCASE_ITEMS[activeShowcaseId];
  if (scItem && scItem.srcLight && scImg) {
    scImg.src = resolveShotSrc(scItem);
  }
  if (lightboxId) {
    const lbItem = SHOWCASE_ITEMS[lightboxId];
    if (lbItem && lbItem.srcLight && lbImg) {
      lbImg.src = resolveShotSrc(lbItem);
    }
  }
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
  const viewButtons = document.querySelectorAll('[data-dock-view]');
  viewButtons.forEach((btn) => {
    btn.addEventListener('click', () => {
      const id = btn.dataset.dockView;
      const item = SHOWCASE_ITEMS[id];
      if (!item) return;
      activeHeroView = id;
      viewButtons.forEach((b) => b.setAttribute('aria-pressed', String(b === btn)));

      if (heroShotImg) {
        heroShotImg.src = resolveShotSrc(item);
        heroShotImg.alt = item.alt;
      }
      if (heroWindowTitle) heroWindowTitle.textContent = item.windowTitle;
      if (dockStatusNode) dockStatusNode.textContent = item.dockStatus;
      if (dockModeBadge) dockModeBadge.textContent = item.modeBadge;
      triggerScanFlash(heroShotWrap);
      canvasEngine.triggerBoost();
    });
  });

  if (dockLaunchBtn) {
    dockLaunchBtn.addEventListener('click', (e) => {
      const item = SHOWCASE_ITEMS[activeHeroView] || SHOWCASE_ITEMS.home;
      canvasEngine.triggerRipple(e.clientX, e.clientY);
      triggerScanFlash(heroShotWrap);

      if (launchTimer) clearTimeout(launchTimer);
      dockLaunchBtn.classList.add('is-pulsing');
      if (dockLaunchText) dockLaunchText.textContent = '脉冲推进中…';
      if (dockStatusNode) {
        dockStatusNode.textContent = `校验隔离实例 · ${item.windowTitle} 610ms 转场脉冲已触发`;
      }

      launchTimer = setTimeout(() => {
        dockLaunchBtn.classList.remove('is-pulsing');
        if (dockLaunchText) dockLaunchText.textContent = '触发启动脉冲';
        if (dockStatusNode) {
          dockStatusNode.textContent = `启动舱就绪 · ${item.dockStatus}`;
        }
      }, 1150);
    });
  }

  if (heroZoomBtn) {
    heroZoomBtn.addEventListener('click', () => openLightbox(activeHeroView));
  }

  if (openMobileShowcaseBtn) {
    openMobileShowcaseBtn.addEventListener('click', () => {
      selectShowcase('mobile', true);
      const sec = document.getElementById('showcase');
      if (sec) sec.scrollIntoView({ behavior: 'smooth', block: 'start' });
    });
  }
}

function initShowcase() {
  const tabs = document.querySelectorAll('[data-showcase]');
  tabs.forEach((tab) => {
    tab.addEventListener('click', () => {
      selectShowcase(tab.dataset.showcase, true);
    });
  });

  if (scPinsToggle) {
    scPinsToggle.addEventListener('click', () => {
      showPins = !showPins;
      scPinsToggle.setAttribute('aria-pressed', String(showPins));
      if (scPins) scPins.hidden = !showPins;
    });
  }

  if (scLightboxBtn) {
    scLightboxBtn.addEventListener('click', () => openLightbox(activeShowcaseId));
  }

  if (scImg) {
    scImg.addEventListener('click', () => openLightbox(activeShowcaseId));
  }

  selectShowcase('home', false);
}

function selectShowcase(id, withMotion) {
  const item = SHOWCASE_ITEMS[id];
  if (!item) return;
  activeShowcaseId = id;
  activePinIndex = 0;

  document.querySelectorAll('[data-showcase]').forEach((tab) => {
    tab.setAttribute('aria-selected', String(tab.dataset.showcase === id));
  });

  if (scTag) scTag.textContent = item.tag;
  if (scTitle) scTitle.textContent = item.title;
  if (scViewport) scViewport.dataset.layout = item.layout;
  if (scMobileSpec) scMobileSpec.hidden = item.layout !== 'mobile';

  if (scImg) {
    scImg.src = resolveShotSrc(item);
    scImg.alt = item.alt;
  }

  if (scPinsToggle) {
    scPinsToggle.hidden = item.pins.length === 0;
  }

  renderShowcasePins(item);
  renderShowcaseHighlights(item);

  if (withMotion) {
    triggerScanFlash(scFrame);
    canvasEngine.triggerBoost();
  }
}

function renderShowcasePins(item) {
  if (!scPins) return;
  scPins.replaceChildren();
  scPins.hidden = !showPins || item.pins.length === 0;

  item.pins.forEach((pin, idx) => {
    const btn = el('button', 'callout-pin', String(idx + 1).padStart(2, '0'));
    btn.type = 'button';
    btn.style.left = `${pin.x}%`;
    btn.style.top = `${pin.y}%`;
    btn.title = `${pin.title}：${pin.detail}`;
    btn.setAttribute('aria-label', `${pin.title}：${pin.detail}`);
    btn.classList.toggle('is-active', idx === activePinIndex);
    btn.addEventListener('click', (e) => {
      e.stopPropagation();
      setActivePin(idx);
    });
    btn.addEventListener('mouseenter', () => setActivePin(idx));
    scPins.append(btn);
  });
}

function renderShowcaseHighlights(item) {
  if (!scHighlights) return;
  scHighlights.replaceChildren();

  if (item.pins.length === 0) {
    const note = el('p', 'showcase-desc-only', item.desc);
    scHighlights.append(note);
    return;
  }

  item.pins.forEach((pin, idx) => {
    const card = el('button', 'highlight-item');
    card.type = 'button';
    card.classList.toggle('is-active', idx === activePinIndex);
    card.append(
      el('span', 'highlight-num', String(idx + 1).padStart(2, '0')),
      el('strong', null, pin.title),
      el('span', 'highlight-text', pin.detail),
    );
    card.addEventListener('click', () => setActivePin(idx));
    card.addEventListener('mouseenter', () => setActivePin(idx));
    scHighlights.append(card);
  });
}

function setActivePin(index) {
  activePinIndex = index;
  if (scPins) {
    [...scPins.children].forEach((node, i) => node.classList.toggle('is-active', i === index));
  }
  if (scHighlights) {
    [...scHighlights.children].forEach((node, i) => node.classList.toggle('is-active', i === index));
  }
}

function initLightbox() {
  if (!lbRoot) return;
  document.querySelectorAll('[data-role="lb-close"]').forEach((node) => {
    node.addEventListener('click', closeLightbox);
  });
  if (lbPrev) {
    lbPrev.addEventListener('click', () => stepLightbox(-1));
  }
  if (lbNext) {
    lbNext.addEventListener('click', () => stepLightbox(1));
  }
  window.addEventListener('keydown', (e) => {
    if (!lightboxId) return;
    if (e.key === 'Escape') closeLightbox();
    else if (e.key === 'ArrowLeft') stepLightbox(-1);
    else if (e.key === 'ArrowRight') stepLightbox(1);
  });
}

function openLightbox(id) {
  const item = SHOWCASE_ITEMS[id];
  if (!item || !lbRoot) return;
  lightboxId = id;
  if (lbTag) lbTag.textContent = item.tag;
  if (lbTitle) lbTitle.textContent = item.title;
  if (lbDesc) lbDesc.textContent = item.desc;
  if (lbImg) {
    lbImg.src = resolveShotSrc(item);
    lbImg.alt = item.alt;
    lbImg.dataset.layout = item.layout;
  }
  lbRoot.hidden = false;
  document.body.style.overflow = 'hidden';
}

function closeLightbox() {
  if (!lbRoot) return;
  lightboxId = null;
  lbRoot.hidden = true;
  document.body.style.overflow = '';
}

function stepLightbox(delta) {
  if (!lightboxId) return;
  const idx = SHOWCASE_ORDER.indexOf(lightboxId);
  const nextIdx = (idx + delta + SHOWCASE_ORDER.length) % SHOWCASE_ORDER.length;
  openLightbox(SHOWCASE_ORDER[nextIdx]);
}

function initBentoInteractions() {
  // 时代节点点击切换说明
  const eraButtons = document.querySelectorAll('[data-era]');
  const eraDetail = document.querySelector('[data-role="era-detail"]');
  eraButtons.forEach((btn) => {
    btn.addEventListener('click', () => {
      const era = btn.dataset.era;
      eraButtons.forEach((node) => {
        const active = node === btn;
        node.classList.toggle('is-active', active);
        node.setAttribute('aria-pressed', String(active));
      });
      if (eraDetail && ERA_SPECS[era]) {
        eraDetail.textContent = ERA_SPECS[era];
      }
      canvasEngine.triggerBoost();
    });
  });

  // 镜像测速按钮模拟实时探针
  const pingBtn = document.querySelector('[data-role="mirror-ping"]');
  const barsWrap = document.querySelector('[data-role="mirror-bars"]');
  if (pingBtn && barsWrap) {
    pingBtn.addEventListener('click', () => {
      pingBtn.disabled = true;
      pingBtn.textContent = '测速中…';
      barsWrap.classList.add('is-probing');

      setTimeout(() => {
        const samples = [
          { key: 'cdn', ms: 14 + Math.floor(Math.random() * 14) },
          { key: 'm1', ms: 38 + Math.floor(Math.random() * 26) },
          { key: 'gh', ms: 135 + Math.floor(Math.random() * 75) },
        ];
        samples.forEach(({ key, ms }) => {
          const row = barsWrap.querySelector(`[data-mirror="${key}"]`);
          if (!row) return;
          const fill = row.querySelector('.mirror-bar-fill');
          const label = row.querySelector('.mirror-ms');
          const score = Math.max(18, Math.min(97, Math.round(104 - ms * 0.44)));
          if (fill) fill.style.width = `${score}%`;
          if (label) label.textContent = `${ms}ms`;
        });
        barsWrap.classList.remove('is-probing');
        pingBtn.disabled = false;
        pingBtn.textContent = '重新测速';
        canvasEngine.triggerBoost();
      }, 420);
    });
  }
}

function initDesignLabSandbox() {
  if (labSwitch) {
    labSwitch.addEventListener('click', () => {
      const checked = labSwitch.getAttribute('aria-checked') === 'true';
      labSwitch.setAttribute('aria-checked', String(!checked));
      canvasEngine.triggerBoost();
    });
  }

  if (labRamSlider && labRamVal && labRamDesc) {
    const syncRam = () => {
      const gb = (Number(labRamSlider.value) / 10).toFixed(1);
      labRamVal.textContent = `${gb}G`;
      const tier = Number(gb) <= 2.0 ? '轻量原版' : Number(gb) <= 4.0 ? '自动估算推荐' : '大型模组整合包';
      labRamDesc.textContent = `${tier} · ${gb} GB`;
    };
    syncRam();
    labRamSlider.addEventListener('input', syncRam);
  }

  if (labPulseBtn) {
    labPulseBtn.addEventListener('click', (e) => {
      canvasEngine.triggerRipple(e.clientX, e.clientY);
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
