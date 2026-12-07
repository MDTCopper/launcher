# Copper 崩溃测试模组

给启动器的崩溃诊断做真机测试用：按规则 id 故意让游戏在启动后崩掉，启动器读到崩溃报告后
就会给出对应的通知、归因与建议动作。**这是测试模组，别留在日常玩的版本里。**

## 装法

```powershell
# 编译 + 打成 jar
powershell -File tool/crash_test_mod/build.ps1

# 顺手装进某个版本的数据目录（mods 目录会被创建）
powershell -File tool/crash_test_mod/build.ps1 -InstallTo "data\versions\v8 Build 160.3\data"
```

有 PowerShell 7 就把 `powershell` 换成 `pwsh`。`-JdkHome` 指定 JDK 17+，`-MindustryJar`
指定 v8 游戏本体；都不给时自动找 `data\mindustrys` 里的 jar。编译目标 Java 17，
`minGameVersion` 154，在 v8 各版本通用。

## 选用例

模组第一次运行会在数据目录下建 `mods\copper-crash-lab\crash-target.txt`，默认内容是 `cycle`。
改第一行（`#` 开头是注释）：

| 内容 | 行为 |
| --- | --- |
| `<规则 id>` | 只跑这一条，比如 `OUT_OF_MEMORY` |
| `cycle` | 每次启动跑下一条，全部跑完就停住并提示；删掉 `cursor.txt` 从头再来 |
| `selftest` | 把全部用例的报告一次写进 `crashes`，然后正常退出；只用来离线核对规则，别在真实数据目录跑 |
| `off` | 不触发，正常进游戏 |

## 用例表

| id | 触发方式 | 备注 |
| --- | --- | --- |
| `JAVA_MISSING` | 抛「找不到 java 可执行文件」的 IOException | 模拟：进程已经起来了，只能伪造日志行 |
| `JVM_START_FAILED` | 伪造 JVM 参数报错 | 模拟：真实场景进程起不来，模组没法参与 |
| `OUT_OF_MEMORY` | 真分配一个堆大小的数组 | 真 OOM；内存大时退化成构造 OutOfMemoryError |
| `MOD_GAME_VERSION_MISMATCH` | 抛 `NoSuchMethodError: 'mindustry.net.Net registerPacket(...)'` | 真异常类型 + 典型签名 |
| `MIXIN_FAILED` | 伪造 MixinTransformerError | 模拟：真实 Mixin 类在加载器里，不在游戏 jar |
| `JAVA_VERSION_MISMATCH` | 抛 `UnsupportedClassVersionError` | 真异常类型 |
| `MOD_RUNTIME_ERROR` | 模组代码里真解引用 null | 真 NPE，栈里有模组帧 |
| `ARC_NATIVE_MISSING` | 抛 `NoClassDefFoundError: arc/graphics/GL20` | 真异常类型 |
| `DATA_DIR_NOT_WRITABLE` | 抛「写 launchid.dat 失败」的 ArcRuntimeException | 模拟写盘失败 |
| `BRIDGE_RUNTIME_FAILED` | 抛 `UnsatisfiedLinkError`（dlopen / abi） | 模拟桥载荷问题 |
| `CONTENT_INIT_FAILED` | 伪造内容初始化资源加载失败 | 模拟 |
| `SETTINGS_OR_SAVE_CORRUPT` | 真解析 `−` 触发 NumberFormatException | 真异常 |
| `MOD_ASSET_MISSING` | 抛模组语言文件缺失的 FileNotFoundException | 真异常类型 + 典型路径 |
| `GL_DRIVER` | 伪造建不起 GL 上下文 | 模拟 |
| `PORT_IN_USE` | 真把 6567 绑定两次 | 真 BindException；端口已被占用时同样命中 |
| `NON_FATAL_NETWORK` | 抛 `SocketException: Connection reset` | 真异常类型；只应出 info |
| `NON_FATAL_GL_FALLBACK` | 伪造 OpenGL 2 降级日志行 | 只应出 info |
| `NON_FATAL_SAVE_DUPLICATE` | 伪造同区块两份存档 | 只应出 info |
| `NON_FATAL_MOD_NOISE` | 伪造模组不兼容提示 | 只应出 info |
| `MOD_ATTRIBUTED_CRASH` | 抛没归类的 RuntimeException | 验证报告归因兜底规则 |

能真抛的用例都真抛；`JAVA_MISSING`、`JVM_START_FAILED`、`GL_DRIVER` 这类环境错误在游戏
已经跑起来之后没法真实发生，只能用一个真实异常类型带上典型报错文案，让诊断规则有文本可认。

## 验证

- 跑 `cycle`：每次启动退出后回启动器看通知标题与动作，再启动就换下一条。
- 跑 `selftest`：用临时数据目录起游戏，再把 `crashes\crash-report-selftest-*.txt` 丢给
  `diagnose()` 逐条核对，文件名里的 id 就是期望命中的规则。
- 模组会在退出前删掉 `launchid.dat`，否则游戏下次启动会进入「上次没正常退出」的跳过模组
  模式，测试没法连续跑；要测哨兵残留这条链路就把它加回来。

## 已知限制

- 报告是游戏自己的 `CrashHandler.createReport` 生成、再由模组写盘的，所以游戏不会弹崩溃
  对话框，进程直接以退出码 1 结束；启动器侧看到的就是一局异常退出 + 本局崩溃报告。
- 归因靠栈里有 `crashlab` 帧；模组目录名、包名别改成 `mindustry` / `arc` / `copper` 开头。
- 只测启动器崩溃诊断与通知链路，不覆盖「游戏内崩溃对话框」本身的观感。
