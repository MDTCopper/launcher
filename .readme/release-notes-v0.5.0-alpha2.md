<!-- update: critical -->
# v0.5.0 alpha 2 发布 - 下载引擎升级、稳定性大修与移动端打磨

这是一次面向 `v0.5.0 alpha 1` 实测反馈的集中修复与体验打磨版：重点重做了下载探测与断点续传机制，全面支持下载任务暂停/继续，补齐 16 类任务的详细诊断日志，修掉了窗口缩放内存泄漏、Java 下载超时误报、解压卡界面等一批高频问题，并对 Android 端准备页动画、布局与设置分流做了精简和打磨。

> [!warning]
> - 当前版本发布 **Windows / Linux / Android** 三个平台；**macOS 仍未实机验证，暂不随本版发布**
> - **未做代码签名**：Windows 安装包与 exe 会触发 SmartScreen，提示时选「更多信息 → 仍要运行」即可
> - Windows 程序目录里的 **`update.cmd`** 为更新引导脚本，**请不要删除**

## 新增

- **下载任务暂停与继续**：游戏、模组、Java 与安卓运行时等下载任务全部支持随时暂停与断点续传
- **512KB Range 真实吞吐测速与自动切镜**：`cio` 节点探测改为 512KB 分段实测吞吐，告别「直连握手快但实际下载龟速」；下载中途直连持续过慢时自动切换至可用镜像
- **全量任务诊断日志与日志快捷分享**：为 16 类后台任务补齐分步流程与异常明细日志；日志查看页支持一键分享与桌面端直接拖出日志文件
- **帮助页专题与设置 `?` 直达**：补齐 7 个常见帮助专题，设置页关键项新增 `?` 快捷跳转入口

## 优化

- **Mindustry 下载列表切入公共数据索引**：优先从 `mindustry-data-index` 拉取游戏版本列表，降低 GitHub API 限流触发概率
- **后台流式解压不卡界面**：压缩包解压迁至后台 Isolate 流式执行，解压大型 JDK 与运行环境时界面保持流畅
- **移动端设置与准备页打磨**：精简 Android 端启动与版本设置（按 ART APK / 安卓桥 JAR 清晰分流）；为 Android 运行环境准备页补全入场、阶段切换与进入主界面的过渡动画，修正摘要行对齐与错误框圆角裁切
- **中英文界面文案精简**：连续三轮精简冗余长句，提升窄屏与弹窗可读性

## 修复

- **内存与资源泄漏**：修复在设置页快速拖拽调整窗口大小后返回主页导致的内存持续上涨问题；清理 5 处动画控制器泄漏、顶栏路由释放竞态与临时导出日志残留
- **Java 下载与环境配置**：修复 Java 17 下载接收超时被误报为「用户手动取消」的表里不一问题；补齐 Linux / macOS 解压 JDK 后的可执行权限（`+x`）；修复 Windows 写入用户 `PATH` 的安全隐患
- **下载、续传与代理链路**：修复分片续传进度与测速异常、目标父目录缺失、Windows 分协议系统代理解析、200 HTML 错误页被误判为有效镜像、以及 4xx / 磁盘写入错误误降镜像评分的问题
- **模组、版本与云存档任务**：修复模组下载 `.jar` 资源未优先选 `dexed`、源码模组 `.zip.zip` 404、暂停后残留 0 字节文件、跨盘符安装失败、模组更新取消无效、启动检查步骤显示 `(5/4)`、更新安装期间误关窗、云存档上传进度与纯文本响应解析，以及默认存档休眠提示双书名号显示问题
- **安全加固**：补齐路径穿越校验、压缩包条目数与解压体积上限、临时日志文件安全与多处并发竞态防护

## 反馈

遇到问题欢迎开 Issue，**附上启动器日志**（数据根目录下的 `logs/`，或直接在「设置 → 启动器设置 → 日志」拖出/分享，任务弹窗也可直接复制诊断日志）会好定位很多。

## 如何选择 Assets

| 平台 | 产物文件 | 说明 | 下载 |
| --- | --- | --- | --- |
| **Windows (x64)** | `copper-launcher-v0.5.0-alpha2-windows-x64-setup.exe` | 安装版（**推荐**），双击安装，支持应用内直接更新 | [下载安装包](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha2/copper-launcher-v0.5.0-alpha2-windows-x64-setup.exe) |
| **Windows (x64)** | `copper-launcher-v0.5.0-alpha2-windows-x64.zip` | 免安装版，解压后双击 exe 运行，退出后自动覆盖更新 | [下载免安装版](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha2/copper-launcher-v0.5.0-alpha2-windows-x64.zip) |
| **Linux (x64)** | `copper-launcher-v0.5.0-alpha2-linux-x64.AppImage` | 赋予可执行权限后直接运行 | [下载 AppImage](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha2/copper-launcher-v0.5.0-alpha2-linux-x64.AppImage) |
| **Linux (x64)** | `copper-launcher-v0.5.0-alpha2-linux-x64.tar.gz` | 解压后运行目录内的可执行文件 | [下载 tar.gz](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha2/copper-launcher-v0.5.0-alpha2-linux-x64.tar.gz) |
| **Android** | `copper-launcher-v0.5.0-alpha2-android-arm64-v8a.apk` | 绝大多数现代 64 位手机（**推荐**） | [下载 arm64-v8a](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha2/copper-launcher-v0.5.0-alpha2-android-arm64-v8a.apk) |
| **Android** | `copper-launcher-v0.5.0-alpha2-android-armeabi-v7a.apk` | 较老的 32 位设备 | [下载 armeabi-v7a](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha2/copper-launcher-v0.5.0-alpha2-android-armeabi-v7a.apk) |
| **Android** | `copper-launcher-v0.5.0-alpha2-android-x86_64.apk` | 模拟器与 x86 平板 | [下载 x86_64](https://github.com/MDTCopper/launcher/releases/download/v0.5.0-alpha2/copper-launcher-v0.5.0-alpha2-android-x86_64.apk) |
