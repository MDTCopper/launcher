# Copper 崩溃测试模组

给启动器的崩溃诊断做真机测试用：**默认不触发**，在游戏里点按钮或带启动参数才让游戏崩一次，
启动器读到崩溃报告后就会给出对应的通知、归因与建议动作。只模拟模组可能导致的问题，Java
缺失 / 数据目录不可写 / 显卡驱动这类环境问题不是模组能造出来的，不在这里伪造。

**这是测试模组，别留在日常玩的版本里。**

## 装法

```powershell
# 编译 + 打成 jar
powershell -File tool/crash_test_mod/build.ps1

# 顺手装进某个版本的数据目录（mods 目录会被创建）
powershell -File tool/crash_test_mod/build.ps1 -InstallTo "data\versions\v160.7\data"
```

有 PowerShell 7 就把 `powershell` 换成 `pwsh`。`-JdkHome` 指定 JDK 17+，`-MindustryJar`
指定 v8 游戏本体；都不给时优先找 `data\mindustrys` 里的 v160.3。编译目标 Java 17，
`minGameVersion` 154，在 v8 各版本通用。

## 用法一：游戏内按钮（默认）

装好后正常启动游戏，**默认不会崩**。主菜单 → 设置 → 左侧最下面的「崩溃测试」，
里面每条用例一个按钮；点哪条就先写本局崩溃报告再以退出码 1 退出。

按顺序过一遍：点第一条 → 回启动器看诊断 → 再启动游戏 → 点下一条。

## 用法二：启动参数自动触发

- **JVM 参数（推荐，走启动器）**：版本设置 → 高级 → JVM 参数里加
  `-Dcrashlab.target=<id>`。优先级最高，每次启动都自动跑那一条。
- **游戏参数（直接命令行起游戏时）**：`--crashlab=<id>`，例如
  `java -Xmx2g -Dmindustry.data.dir=... -jar mindustry.jar --crashlab=MOD_RUNTIME_ERROR`。
  启动器界面目前只透传 JVM 参数，游戏参数用于自己起进程的场合。

批量扫一遍：`-Dcrashlab.target=cycle` 每次启动跑下一条，9 条跑完就停住（删
`mods\copper-crash-lab\cursor.txt` 可从头再来）。只想生成报告不崩游戏：`selftest`，
会写进 `crashes` 后正常退出。

## 用法三：配置文件（可选）

`<数据目录>\mods\copper-crash-lab\crash-target.txt`，第一行写 id 即可；默认内容 `off`
表示不触发。启动参数优先级高于它。

## 用例表

| id | 触发方式 | 说明 |
| --- | --- | --- |
| `MOD_GAME_VERSION_MISMATCH` | 反射调用 v8 已移除的游戏方法 | 真 `NoSuchMethodException`，对应模组按老版本游戏编 |
| `JAVA_VERSION_MISMATCH` | 抛出 `UnsupportedClassVersionError` | 模拟模组按更高 Java 版本编译 |
| `MOD_RUNTIME_ERROR` | 模组代码里真解引用 null | 真 NPE，栈里有模组帧 |
| `MIXIN_FAILED` | 伪造 `MixinTransformerError` | 模拟模组 Mixin 与加载器 / 游戏版本对不上 |
| `CONTENT_INIT_FAILED` | 伪造 `Couldn't load dependencies of asset: contentinit` | 模拟模组内容初始化失败 |
| `MOD_ASSET_MISSING` | 真读模组自己缺失的 `assets/definitely-missing.png` | Arc 的读文件异常，自带路径 |
| `OUT_OF_MEMORY` | 模组真分配一个堆大小的数组 | 真 OOM，对应模组内存泄漏 / 巨量分配 |
| `MOD_ATTRIBUTED_CRASH` | 抛一个没归类的 RuntimeException | 验证报告归因兜底规则 |
| `NON_FATAL_MOD_NOISE` | 伪造模组不兼容提示 | 只应出 info，对应模组元数据提示类噪声 |

能真出的都真出；`JAVA_VERSION_MISMATCH`、`MIXIN_FAILED`、`CONTENT_INIT_FAILED` 这几类要
特定加载器 / 更高 Java 或损坏内容包才能真实复现，用真实异常类型带上典型报错文案模拟。

## 验证

- 点按钮：每次退出后回启动器看通知标题与动作。
- 批量：`-Dcrashlab.target=cycle` 连续启动；每局报告在 `crashes\crash-report-*.txt`。
- `selftest`：用临时数据目录起游戏，再把 `crashes\crash-report-selftest-*.txt` 丢给
  `diagnose()` 逐条核对，文件名里的 id 就是期望命中的规则。
- 模组会在退出前删掉 `launchid.dat`，否则游戏下次启动会进入「上次没正常退出」的跳过模组
  模式，测试没法连续跑；要测哨兵残留这条链路就把它加回来。

## 已知限制

- 报告是游戏自己的 `CrashHandler.createReport` 生成、再由模组写盘的，所以游戏不会弹崩溃
  对话框，进程直接以退出码 1 结束；启动器侧看到的就是一局异常退出 + 本局崩溃报告。
- 归因靠栈里有 `crashlab` 帧；模组目录名、包名别改成 `mindustry` / `arc` / `copper` 开头。
- 只测启动器崩溃诊断与通知链路，不覆盖「游戏内崩溃对话框」本身的观感。
