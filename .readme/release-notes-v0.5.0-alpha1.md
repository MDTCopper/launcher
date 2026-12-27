<!-- update: major -->
# v0.5.0 alpha 1 发布 - 全新 Copper 界面、跨端云存档与安卓双引擎

这一版把自 `v0.2.0 alpha 2` 以来攒了很久的一整批大改动收齐了，直接跳过 `0.3` / `0.4` 提到 **`v0.5.0 alpha 1`**：整套界面按新的 Copper 视觉体系重做了一遍并补齐中英文；**Android 端正式可用**（支持 ART 原生跑 APK 与安卓桥跑桌面 JAR 双路线）；接入 **MDTBBS 账号、跨端增量云存档与多人联机**；加上原位版本更新转换、模组中心升级、可视化游戏设置与键位编辑，以及 Windows / Linux / Android 三端自更新。

> [!warning]
> - 当前版本发布 **Windows / Linux / Android** 三个平台；**macOS 仍未实机验证，暂不随本版发布**
> - 本版相对 `v0.2.0` 跨度很大，旧预览版的数据目录**不做自动迁移**；如果旧版里留有重要存档，升级前请先手动备份
> - Linux（`tar.gz` / `AppImage`）与部分 Android 新特性仍处于早期内测阶段，遇到异常欢迎带日志反馈

## 新增

### 全新 Copper 界面、动态背景与多语言
- **整套页面重做**：主页、版本管理、版本设置、模组、地图、账户、联机与设置页全部迁入新的 Copper 组件与自定义图标字体（`CopperIcons`）
- **4 种动态背景与矿石主题色**：新增漂移网格、蜂窝六边、等高线场、星场漂移四种动态背景（支持「仅切页动 / 静止」低开销模式），搭配黄铜 / 钛蓝 / 钍粉 / 塑钢绿四套主题色；Android 12+ 支持跟随系统动态取色
- **桌面与手机自适应外壳**：宽屏左栏可拖拽调宽并支持顶栏切换窗口形态；手机竖屏与窄屏自动换用底部悬浮导航岛（长按可缩成圆球吸附贴边），右键与长按菜单自动适配触控底栏
- **全站中英文热切换**：内置简体中文 / English 双语界面，在设置页切换后无需重启立即生效

| 主页工作台（深色黄铜 + 漂移网格） | 外观与主题（钛蓝 + 蜂窝六边） |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/MDTCopper/launcher/main/website/public/screenshots/home-dark.png" alt="主页工作台" width="440"> | <img src="https://raw.githubusercontent.com/MDTCopper/launcher/main/website/public/screenshots/settings.png" alt="钛蓝主题与蜂窝六边背景" width="440"> |

### 主页模数看板与悬浮启动岛
- **可编排主页看板**：主页支持自由开关、拖拽排序与切换窄/宽跨度的信息卡（最近游玩、云存档状态、实例概览、快捷切换），编辑工具栏不用时自动收起
- **三态启动岛**：底部启动区可在「底部悬浮岛 / 右下启动舱 / 左右双锚点」三种布局间切换，内置空闲 / 同步中 / 启动中 / 运行中 / 异常状态反馈，支持点一下快速强制启动或中止

### Android 端双引擎运行（ART Wrapper + 安卓桥）
- **ART 原生路线（`android-wrapper`）**：可直接抽取导入手机上已经安装的 Mindustry APK，或导入本地 APK 文件，用原生 ART 启动并享受和桌面版一致的独立存档隔离；下载 / 导入 APK 时自动校验签名完整性
- **JAR / APK 标识与原地互转**：手机端会给 `.jar` 实例挂上 `JAR` 徽标；支持在同一版本里原地转换 `JAR`（安卓桥，可用 Copper 加载器）与 `APK`（原生 ART，日常游玩推荐），不丢存档与云绑定
- **安卓桥后端管理与后台下载**：独立出安卓运行环境页，支持多版本 JRE（含自定义变体）与 ANGLE 图形库管理，每个版本也可单独覆写运行后端；下载与云同步切后台时走前台通知服务保活
- **移动端适配**：精简存储权限（移除全局存储权限，改走系统文件选择器）、支持屏幕刷新率选择、启动器与游戏方向解耦及横屏锁定、竖屏保留状态栏与底部手势防误触

<p align="center">
  <img src="https://raw.githubusercontent.com/MDTCopper/launcher/main/website/public/screenshots/mobile.png" alt="Android 竖屏自适应界面与底部悬浮导航岛" width="240">
</p>

### MDTBBS 账号、增量云存档与多人联机
- **文件级增量云存档**：接入 MDTBBS 论坛账号（浏览器 PKCE 登录），按数据目录绑定云端槽位，支持差量上传/恢复、历史快照回滚、覆盖前自动本机备份、冲突覆盖/跳过与缺口模组补全
- **跨设备格式同步**：云端槽位会自动区分桌面原版（`[pc·jar]`）、手机 APK（`[apk]`）、手机桥接 JAR（`[jar]`）与含 Copper 加载器（`[jar+copper]`），PC 与手机互同步不互抢格式；拉取含 Copper 加载器的云存档到手机 APK 时会明确提醒切换桥接
- **好友、通知与中继联机**：顶栏左侧新增账户抽屉（账号 / 好友 / 云存档 / 通知）；联机页支持建房、加入码、邀请与中继联机
- **桌面快捷方式与后台同步代理**：Windows 支持生成 `.lnk` 快捷方式、Android 支持创建桌面快捷方式直接启动指定版本；退出游戏后自动走后台云同步，同步偏慢时弹出轻量同步小窗，主界面后开可无缝接管运行中的游戏

### 原位版本更新转换与隔离护栏
- **版本更新 / 转换向导**：版本设置里新增「更新 / 转换版本」页，先做只读体检（降级风险、正式版 ↔ BE 跨分支风险、v126 隔离目录迁移、Copper 加载器与模组兼容性），再一键备份并完成替换与不兼容模组禁用
- **强制隔离与共享目录保护**：BE 预览版与 Copper 加载器实例强制隔离存档；非隔离版本在升级、降级或启动无法隔离的旧版本前会弹窗提醒风险，避免串档损坏

| 版本管理（多目录隔离 · 徽标体系） | 版本下载（193 版离线快照 · 时代分段） |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/MDTCopper/launcher/main/website/public/screenshots/versions.png" alt="版本管理" width="440"> | <img src="https://raw.githubusercontent.com/MDTCopper/launcher/main/website/public/screenshots/download.png" alt="版本下载" width="440"> |

### 模组中心、Copper 加载器与游戏内设置
- **接入公共数据索引（`mindustry-data-index`）**：模组浏览支持按当前游戏版本标注兼容区间、按热度 / 下载量 / 更新时间排序，模组页自动静默检查更新并支持批量更新
- **模组多选与拖放**：支持列表 / 卡片双视图、单击/快捷键多选批量浮舱（启停 / 更新 / 导出 / 分享 / 删除）、拖入导入、Windows 原生拖出分享，以及外部改文件后的自动刷新
- **Copper 加载器去全局化与原版模式**：移除全局加载器管理卡，改为各版本独立选择 Loader 版本并自动清理零引用旧文件；新增「原版模式（`--vanilla`）」开关，与模组页状态条联动可一键关闭
- **游戏内设置与键位编辑器**：设置页直读参考版本的 `settings.bin` 基线，支持跨分类搜索、逐项覆写开关、一键导入与完整键位捕获（Windows 自动剥离中文输入法干扰）

| 模组中心（双轨启停 · 批量管理） | 游戏内可视化设置（直读 `settings.bin`） |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/MDTCopper/launcher/main/website/public/screenshots/mods.png" alt="模组中心" width="440"> | <img src="https://raw.githubusercontent.com/MDTCopper/launcher/main/website/public/screenshots/game-settings.png" alt="游戏内可视化设置" width="440"> |

### 崩溃诊断与更新通道
- **34 条崩溃归因规则**：大幅扩充崩溃诊断覆盖面（含 Copper 加载器经安卓桥崩溃、Android 游戏子进程崩溃持久化、ART 崩溃、OOM / 模组冲突归因），并新增崩溃日志查看弹窗
- **更新通道与提醒策略**：启动器设置页支持自由切换正式 / 公测 / 内测更新通道、配置自动检查提醒粒度（每次 / 重要版本 / 仅严重修复 / 关闭）与暂停提醒；补齐 Linux（`AppImage` / `tar.gz`）与 Android 应用内自更新

## 变动

- **桌面默认切回 Skia 渲染**：降低大窗口与滚动开销（设置页保留切换 Impeller 的入口）；长列表全面改用懒加载，收紧图片缓存上限
- **资源导入器可选目标版本**：冷启动关联打开或把模组 / 地图 / 蓝图拖进窗口时，可直接选定要导入的目标版本
- **更新设置迁出关于页**：更新通道与自动检查策略收进「设置 → 启动器设置」，关于页只保留版本身份、当前构建通道徽标与开源许可/鸣谢
- **官网同步改版**：上线实机多页面交互画廊与主题实验室，下载区自动拉取三平台最新产物

> [!warning]
> - **未做代码签名**：Windows 安装包与 exe 会触发 SmartScreen，提示时选「更多信息 → 仍要运行」即可
> - Windows 程序目录里会有 **`update.cmd`**：这是更新时用的引导脚本（随版本下发），**请不要删**；没有破坏性变更时它什么都不做
> - 数据根目录：Windows 解压版就在 exe 旁边（`config.bin` / `versions` / `logs` 都在那里）；安装版在当前用户目录下；Android 首次启动需联网初始化运行环境（仅跑本地 APK 时可跳过桥环境）
> - Android **暂无官方 / 镜像 APK 在线下载源**，使用 ART Wrapper 需先导入本地 APK 或抽取手机已装的 Mindustry APK
> - 部分新增功能（版本转换预检、安卓运行时任务、游戏设置分类名）在英文界面下还残留少量中文，会在后续版本补齐
> - 预览版，后续版本仍可能有破坏性变更
> - **要收到更新，得用 `v0.1.0 alpha 6` 之后的版本**

## 反馈

遇到问题欢迎开 Issue，**附上启动器日志**（数据根目录下的 `logs/`，或直接在「设置 → 启动器设置 → 日志」导出/分享）会好定位很多。

## 如何选择 Assets

| 平台 | 产物文件 | 说明 | 下载 |
| --- | --- | --- | --- |
| **Windows (x64)** | `copper-launcher-v0.5.0-alpha1-windows-x64-setup.exe` | 安装版（**推荐**），双击安装，支持应用内直接更新 | [下载安装包](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha1/copper-launcher-v0.5.0-alpha1-windows-x64-setup.exe) |
| **Windows (x64)** | `copper-launcher-v0.5.0-alpha1-windows-x64.zip` | 免安装版，解压后双击 exe 运行，退出后自动覆盖更新 | [下载免安装版](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha1/copper-launcher-v0.5.0-alpha1-windows-x64.zip) |
| **Linux (x64)** | `copper-launcher-v0.5.0-alpha1-linux-x64.AppImage` | 赋予可执行权限后直接运行 | [下载 AppImage](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha1/copper-launcher-v0.5.0-alpha1-linux-x64.AppImage) |
| **Linux (x64)** | `copper-launcher-v0.5.0-alpha1-linux-x64.tar.gz` | 解压后运行目录内的可执行文件 | [下载 tar.gz](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha1/copper-launcher-v0.5.0-alpha1-linux-x64.tar.gz) |
| **Android** | `copper-launcher-v0.5.0-alpha1-android-arm64-v8a.apk` | 绝大多数现代 64 位手机（**推荐**） | [下载 arm64-v8a](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha1/copper-launcher-v0.5.0-alpha1-android-arm64-v8a.apk) |
| **Android** | `copper-launcher-v0.5.0-alpha1-android-armeabi-v7a.apk` | 较老的 32 位设备 | [下载 armeabi-v7a](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha1/copper-launcher-v0.5.0-alpha1-android-armeabi-v7a.apk) |
| **Android** | `copper-launcher-v0.5.0-alpha1-android-x86_64.apk` | 模拟器与 x86 平板 | [下载 x86_64](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha1/copper-launcher-v0.5.0-alpha1-android-x86_64.apk) |
