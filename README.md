<p align="center">
  <img src="assets/images/copper.png" alt="Copper Launcher" width="96">
</p>

<h1 align="center">Copper Launcher</h1>

<p align="center">
  基于 <strong>Flutter</strong> 开发的 <a href="https://github.com/Anuken/Mindustry">Mindustry</a> 多平台第三方启动器<br>
  <sub>多版本隔离 · Android ART Wrapper · 模组与地图 · 增量云存档与中继联机 · 自研 Copper 界面体系</sub>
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
  <img src=".readme/UI-demo.png" alt="Copper Launcher 界面预览" width="900">
</p>

## 支持平台

| 平台 | 支持情况 |
|:--|:--|
| **Windows** | 完整支持（安装包 / 免安装 Zip，支持应用内自更新、系统托盘与独立脚本导出） |
| **Linux** | 完整支持（AppImage / tar.gz，支持应用内自更新） |
| **macOS** | 完整支持（源码构建 / dmg 打包） |
| **Android** | 完整支持。集成 **Copper ART Wrapper**，首次启动自动初始化运行环境，支持直接运行桌面版 JAR 与导入本地 APK，内置后台前台服务下载 |
| **iOS** | 不支持。平台限制较多且无法运行 Java 模组 |

## 核心特性

### 版本管理与诊断

- **多版本共存与隔离**：同时管理多个游戏版本，版本之间独立隔离存档与配置
- **多时代分段与快照**：按正式版 / Classic / 远古版分段并标注各时代能力差异；内置版本快照，弱网或断网仍可浏览历史版本
- **多元来源**：支持下载指定 build、BE 预览版、自动检测 Steam 正版，以及导入本地 JAR / APK 本体
- **游玩记录与崩溃诊断**：统计游玩时长与最近启动时间，内置崩溃日志诊断与模组归因规则；桌面端支持导出 `.bat` / `.sh` 独立启动脚本

### 启动与运行环境

- **桌面端 Java 自动管理**：支持多版本 Java 管理，缺失时自动从 Adoptium 下载，按游戏版本自动挑选兼容运行时（老版本优先 Java 8）
- **智能内存分配**：启动前自定义 JVM 参数，并结合系统可用内存与已启用模组体积自动估算堆内存
- **Android ART Wrapper**：移动端免折腾 Java 环境，自动接管桌面版 JAR 运行与跨设备格式适配
- **桌面交互细节**：支持启动后收进系统托盘、游戏退出自动弹回，以及单实例窗口唤回

### 模组、地图与游戏设置

- **模组中心**：直连官方 MindustryMods 仓库浏览与下载（jar / zip / 非 Java 源码直拉），对 **CopperModLoader** 提供专门支持
- **可靠启停与批量管理**：启用/禁用模组同步改写游戏设置与文件后缀，防止官方加载器误扫；支持多选、拖动连选、搜索筛选与桌面拖放导入
- **地图资源站**：内置 `mindustry.top` 地图浏览、搜索与一键下载
- **可视化游戏内设置**：直接读取版本 `settings.bin` 基线，支持跨分类搜索、逐项覆写、一键重置与跨版本导入

### 云存档与多人联机

- **Delta 增量云存档**：接入 MDTBBS 账号体系，支持增量上传/拉取存档，减少大存档传输开销
- **跨设备本体同步**：桌面端与 Android 之间拉取云存档时自动识别并转换/补全 JAR 与 APK 本体及模组依赖
- **好友与中继联机**：内置好友列表、在线状态、联机邀请与中继（Relay）联机，支持启动前覆盖多人用户名

### 网络加速与自动更新

- **统一网络层**：多线程分块下载、断点续传、限速、自动 UA 与 GitHub Token 注入；代理支持跟随系统 / 自定义 / 关闭三模式
- **GitHub 镜像测速排名**：对 `github.com` / `raw` / `api` 三类分别维护实测延迟排名，失败自动切换节点，支持自定义镜像
- **国内高速节点**：游戏本体支持 MDTBBS 国内 CDN 加速与 SHA-256 校验
- **应用内自更新**：Windows 安装包 / 免安装版与 Linux AppImage / tar.gz 均支持自动检测与更新

### 自研 Copper 界面体系

- **视觉与主题**：铜 / 钛 / 钍 / 塑钢 4 套矿石主题色 + HCT 种子色板，深色 / 浅色 / 跟随系统三档
- **动态几何背景**：内置漂移网格 / 六边形晶格 / 等高线 / 星场 4 种动态背景，并随路由切换触发平滑脉冲
- **统一动效与交互**：自研按压回弹按钮、磨砂浮层面板、舞台错峰入场动画、3×3 点阵加载器、底部悬浮启动岛 / 右下启动舱与集中式后台任务抽屉

## 从源码构建

需要 **Flutter**（Dart SDK `^3.11.5`）。桌面端目标需在对应宿主系统上构建。

```bash
flutter pub get
flutter run -d windows     # 开发运行（Linux / macOS 替换为对应目标）
flutter test               # 单元测试
flutter analyze --no-pub --no-fatal-infos lib/ test/
```

发布构建与打包使用 `tool/build_release.dart`（支持交互式与命令行传参）：

```bash
dart tool/build_release.dart --version 0.2.0 --channel alpha --bump --platform windows,android --package both
```

- 构建目标：`windows` / `android` / `linux` / `macos`（自动跳过与当前宿主不匹配的目标）
- 打包产物：Windows 输出 Zip / Setup，Linux 输出 AppImage / tar.gz，macOS 输出 dmg，统一落在 `build/dist/`
- 热更新数据：版本列表快照、GitHub 镜像节点与版本设置适配表存放于仓库 `remote/` 目录，启动时自动拉取覆盖内置副本

## 鸣谢

- **PCL2** / **LauncherX** / **HMCL**：界面设计、后台任务体系与部分后端逻辑参考
- **wayzer**：提供地图资源站（`mindustry.top`）数据支持
- **MDTBBS 社区**：提供国内高速下载节点、账号与云存档/联机服务
- **各大 GitHub 镜像节点维护者**

## 需要帮助

启动器的**蓝图中心**页面已完成，但仍缺少稳定可用的公开蓝图列表 / 搜索 / 下载数据源（类似官方模组仓库与 `mindustry.top`）。如果你运营此类站点或了解合适的数据源，欢迎提交 Issue 联系。
