<p align="center">
  <img src="assets/images/copper.png" alt="Copper Launcher" width="96">
</p>

<h1 align="center">Copper Launcher</h1>

<p align="center">
  基于 <strong>Flutter</strong> 开发的 <a href="https://github.com/Anuken/Mindustry">Mindustry</a> 多平台第三方启动器<br>
  <sub>多版本隔离与原位转换 · Android ART / 桥双引擎 · 模组与地图 · 跨端增量云存档与联机 · 全新 Copper 界面体系</sub>
</p>

<p align="center">
  <a href="https://mdtcopper.github.io/launcher/">官网</a> ·
  <a href="https://github.com/MDTCopper/launcher/releases">下载构建</a> ·
  <a href="https://github.com/MDTCopper/launcher/issues">问题反馈</a> ·
  <a href="https://github.com/MDTCopper/loader">Copper 加载器</a> ·
  <strong>中文</strong> / <a href=".readme/README-en.md">English</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-Multi--Platform-C8A06E?style=flat-square&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Dart-%5E3.11.5-5C5C5C?style=flat-square&logo=dart&logoColor=white" alt="Dart">
  <img src="https://img.shields.io/github/license/MDTCopper/launcher?style=flat-square&color=6BAA6B" alt="License">
  <img src="https://img.shields.io/github/v/release/MDTCopper/launcher?include_prereleases&style=flat-square&color=D9A64A&label=build" alt="Release">
</p>

> [!WARNING]
> **当前处于积极开发与内测阶段**：功能与界面仍在持续迭代，尚未发布正式版本。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: light)" srcset="website/public/screenshots/home-light.png">
    <img src="website/public/screenshots/home-dark.png" alt="Copper Launcher 主页工作台：模数看板、漂移网格背景与底部悬浮启动岛" width="920">
  </picture>
</p>

## 界面一览

| 版本管理（多目录隔离 · 全时代识别） | 版本下载（193 版离线快照 · 时代分段） |
| :---: | :---: |
| <img src="website/public/screenshots/versions.png" alt="版本管理" width="460"> | <img src="website/public/screenshots/download.png" alt="版本下载" width="460"> |

| 模组中心（双轨启停 · 批量管理） | 游戏内可视化设置（直读 `settings.bin`） |
| :---: | :---: |
| <img src="website/public/screenshots/mods.png" alt="模组中心" width="460"> | <img src="website/public/screenshots/game-settings.png" alt="游戏内设置" width="460"> |

| 4 套矿石主题色与动态背景（钛蓝 + 蜂窝六边） | 手机竖屏自适应形态（底部悬浮导航岛） |
| :---: | :---: |
| <img src="website/public/screenshots/settings.png" alt="钛蓝主题与蜂窝六边背景" width="540"> | <img src="website/public/screenshots/mobile.png" alt="Android 竖屏界面" width="195"> |

## 支持平台

| 平台 | 支持情况 |
| :--- | :--- |
| **Windows** | 完整支持。提供安装包（Setup）与免安装 Zip，支持应用内自更新、系统托盘、桌面快捷方式与后台云同步代理 |
| **Linux** | 完整支持。提供 `AppImage` 与 `tar.gz`，支持应用内自更新 |
| **Android** | 完整支持。内置 **Copper ART Wrapper**（原生跑本地 / 已装 APK，享独立存档隔离）与 **安卓桥**（多版本 JRE + ANGLE 跑桌面 JAR 与 Copper 加载器）双引擎，支持应用内 APK 自更新与后台下载前台服务 |
| **macOS** | 源码构建与 `dmg` 打包脚本已备，尚未实机验证，暂不随预览版发布 |
| **iOS** | 不支持。系统限制较多且无法运行 Java 模组 |

## 核心特性

### 版本管理、原位转换与隔离护栏
- **多版本隔离共存**：按目录组织多个游戏版本，支持正式版、BE 预览版、Classic / 远古时代、Steam 正版自动识别与唤醒，以及本地 `.jar` / `.apk` 导入
- **原位版本更新与转换**：内置独立版本转换向导，转换前自动体检降级/跨分支存档风险、v126 隔离目录迁移、Copper 加载器与模组兼容性，支持自动备份存档并联动更新/禁用不兼容模组
- **隔离护栏与离线快照**：BE 与 Copper 加载器实例强制隔离存档；共享目录版本升降级或旧版本无法隔离前自动提示风险；内置官方全历史版本快照，断网也可浏览
- **游玩统计与 34 条崩溃诊断**：记录累计游玩时长与最近启动时间；支持桌面、安卓桥、Copper 加载器与 ART 崩溃日志采集、模组归因与日志查看器

### 桌面与 Android 双端运行环境
- **桌面端 Java 自动管理**：管理多版本 Java，缺失时自动从 Adoptium 下载并按时代匹配兼容版本；结合可用内存与已启用模组体积自动估算堆内存，支持系统托盘与独立快捷方式静默启动
- **Android 双引擎（ART Wrapper + 安卓桥）**：
  - **ART Wrapper**：直接抽取手机已安装的 Mindustry APK 或导入本地 APK，原生 ART 运行且享有独立存档隔离，下载/导入自动校验 APK 签名
  - **安卓桥（JVM）**：独立管理多版本 JRE（含自定义变体）与 ANGLE 图形库，每版本可单独覆写运行后端，支持运行桌面版 `.jar` 与 CopperModLoader
  - **格式标记与原地互转**：手机端自动为 `.jar` 实例标注 `JAR` 徽标，支持原地 `JAR ↔ APK` 转换且保留存档与云绑定
- **移动端专项打磨**：刷新率选择、启动器与游戏方向解耦及横屏锁定、后台下载前台服务保活，并移除高敏全局存储权限改走系统文件选择器

### 模组中心、地图与可视化游戏设置
- **数据索引驱动的模组中心**：接入 [`mindustry-data-index`](https://github.com/MDTCopper/mindustry-data-index)，按当前游戏版本标注兼容区间、热度与下载量排序，支持静默更新检查与批量更新
- **高效本地管理与 Copper 加载器**：卡片/列表双视图、多选批量浮舱（启停/更新/导出/分享/删除）、拖入导入、Windows 原生拖出分享与外部变更自动刷新；每版本独立管理 Copper 加载器版本并支持一键开启「原版模式（`--vanilla`）」
- **地图与可视化游戏设置**：内置 `mindustry.top` 地图资源站；游戏内设置直读参考版本 `settings.bin` 基线，支持跨分类搜索、逐项覆写、一键导入与完整键位捕获（Windows 自动避开中文输入法干扰）

### 跨端增量云存档与多人联机
- **文件级增量云存档**：接入 MDTBBS 账号体系（PKCE 登录），按数据目录绑定槽位，支持差量上传/恢复、历史快照回滚、恢复前自动本机备份、冲突覆盖/跳过与缺口模组自动补全
- **跨设备格式语义**：云端槽位自动标记桌面原版（`[pc·jar]`）、手机 APK（`[apk]`）、手机桥接 JAR（`[jar]`）与 Copper 加载器（`[jar+copper]`），PC 与手机互同步互不抢占格式
- **好友与中继联机**：内置账户抽屉（账号 / 好友 / 云存档 / 通知），支持创建房间、加入码、好友邀请与中继（Relay）联机；快捷启动遇同步偏慢自动拉起轻量同步代理小窗

### 网络加速与三端自更新
- **统一网络层（`CopperIO`）**：分块多线程下载、断点续传、限速与三模式代理；对 `github` / `raw` / `api` 三类分别维护镜像测速排名与故障转移；国内高速 CDN 支持 SHA-256 校验
- **灵活更新通道**：支持在正式 / 公测 / 内测通道间切换，可按重要度配置自动提醒策略与暂停期；Windows（Setup / Zip）、Linux（AppImage / tar.gz）与 Android 均支持应用内自更新

### 自研 Copper 界面体系
- **矿石色板与动态背景**：黄铜 / 钛蓝 / 钍粉 / 塑钢绿 4 套 HCT 种子主题色 + 深/浅色模式（Android 12+ 支持系统取色），搭配 4 种舞台联动动态几何背景与自定义 `CopperIcons` 图标字体
- **自适应交互与多语言**：主页模数栅格看板、三态悬浮启动岛、手机底部悬浮导航岛、集中式后台任务抽屉、桌面默认 Skia 渲染优化，以及完整简体中文 / English 应用内热切换

## 从源码构建

需要 **Flutter**（Dart SDK `^3.11.5`）。桌面端目标需在对应宿主系统上构建。

```bash
flutter pub get
flutter run -d windows     # 开发运行（Linux / macOS / Android 替换为对应目标）
flutter test --no-pub      # 单元测试与组件回归
flutter analyze --no-pub --no-fatal-infos lib/ test/
```

发布构建与打包使用 `tool/build_release.dart`（支持交互式与命令行传参，构建前默认执行全量测试门禁）：

```bash
dart tool/build_release.dart --version 0.5.0 --channel alpha --seq 1 --bump --platform windows,android --package both
```

- 构建目标：`windows` / `linux` / `android` / `macos`（自动跳过与当前宿主不匹配的目标）
- 打包产物：Windows 输出 Zip / Setup，Linux 输出 AppImage / tar.gz，Android 输出分 ABI APK，统一落在 `build/dist/`
- 热更新数据：版本快照、GitHub 镜像节点与设置适配表存放于 `remote/`，启动时自动拉取更新

## 鸣谢

- **PCL2** / **LauncherX** / **HMCL**：界面交互、后台任务体系与部分后端架构参考
- **wayzer**：提供地图资源站（`mindustry.top`）数据支持
- **MDTBBS 社区**：提供国内高速下载节点、账号与云存档 / 联机服务
- **各大 GitHub 镜像节点维护者**

## 需要帮助

- **蓝图数据源**：蓝图中心缺少稳定可用的公开蓝图列表 / 搜索 / 下载数据源（类似官方模组仓库与 `mindustry.top`）
- **Android APK 获取源**：ART Wrapper 目前仅支持导入本地 APK 或抽取手机已安装 APK，缺少可直连的官方 / 镜像 APK 下载源

如果你运营相关站点或了解合适的数据源，欢迎提交 Issue 联系。
