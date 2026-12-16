part of 'bridge_library.dart';

/// Android 桥底层原生库（JRE / GDX / Arc 原生库 / 加载器适配层 / bridge.jar）下载与解包实现
abstract final class _BridgeLibraryNatives {
  /// JRE：两个包（ABI 无关 + 该 ABI 的分包）都要，解到 `bridge/java/<Java 大版本>/`
  ///
  /// [pinnedVersion] 是设置里钉住的 Java 大版本（不给就跟随上游最新的 `jre<版本>`；
  /// 上游读不到就看本地已经装好的）；[force] 为 true 时无条件重下；解包与换目录
  /// 交给 [JreLibrary.installJreFromArchive]
  static Future<void> _installJre({
    required String abi,
    String? pinnedVersion,
    bool force = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
  }) async {
    var targetVersion = pinnedVersion;
    // 跟随最新：问上游有哪些 jre<版本> 的 release，取最大的一个。
    // 读不到就退回本地已装的那份，别因为一次网络抖动重下几百 MB
    targetVersion ??= await fetchLatestJreVersion(cancelToken: cancelToken);
    targetVersion ??= JreLibrary.selectedVersion();
    if (targetVersion == null) {
      throw StateError('查不到可用的 Java 版本：上游没有 jre<版本> 的 release，本地也没装过');
    }

    if (!force && JreLibrary.hasVersion(targetVersion)) {
      onStatus?.call('Java $targetVersion 已就绪');
      return;
    }

    final assets = BridgePayload.jreAssets(targetVersion, abi);
    if (assets.isEmpty) {
      throw StateError('不支持的设备 ABI：$abi（JRE 只有 arm64 / arm / x86_64 分包）');
    }

    onStatus?.call('正在下载 Java $targetVersion 运行环境…');
    final tempDir = Directory(p.join(AppPaths.bridge, 'tmp'))
      ..createSync(recursive: true);
    final archivePaths = <String>[];
    for (final asset in assets) {
      final savePath = p.join(tempDir.path, asset.name);
      await cio.download(
        url: asset.url,
        savePath: savePath,
        cancelToken: cancelToken,
        onStatus: onProgress,
      );
      archivePaths.add(savePath);
    }

    await JreLibrary.installJreFromArchive(
      version: targetVersion,
      archivePaths: archivePaths,
      onStatus: onStatus,
    );
    addLogAndPrint(
      .info,
      'Android 桥：Java $targetVersion 运行环境装好了（$abi）',
      tag: 'Bridge',
    );
  }

  /// 上游最新的 Java 大版本（读 release tag；读不到返回 null，不抛）
  static Future<String?> fetchLatestJreVersion({
    CancelToken? cancelToken,
  }) async {
    try {
      final tags = await GitRefs.fetchTags(BridgePayload.jreRepo);
      return BridgePayload.latestJreVersionOfTags(tags);
    } catch (error) {
      if (cancelToken?.isCancelled == true) return null;
      addLogAndPrint(
        .warning,
        '查 Java 版本失败：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
      return null;
    }
  }

  /// 按 [plan] 取这个版本需要的原生库，返回装好的文件名
  ///
  /// GDX 时代（v33–v104.6）下 `android-gdx` 的 release zip，解出当前 ABI 的
  /// `libgdx.so` / `libgdx-freetype.so`；arc 时代走 [installArcNatives]
  static Future<List<String>> installNatives({
    required NativeLibPlan plan,
    required String abi,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
  }) {
    final gdxVersion = plan.gdxVersion;
    if (gdxVersion != null) {
      return _installGdxNatives(
        gdxVersion: gdxVersion,
        abi: abi,
        cancelToken: cancelToken,
        onStatus: onStatus,
      );
    }
    return installArcNatives(
      arcRef: plan.arcRef!,
      abi: abi,
      includeBox2d: plan.includeBox2d,
      cancelToken: cancelToken,
      onStatus: onStatus,
    );
  }

  /// GDX 原生库：下载 `libgdx-<版本>-android.zip`，只解当前 ABI 的两个 `.so`
  ///
  /// zip 里已经是 `arm64-v8a/`、`armeabi-v7a/`、`x86_64/` 这样的目录，不需要
  /// 按 Maven 的 natives jar 再拆；下载走统一网络层，镜像节点同样生效
  static Future<List<String>> _installGdxNatives({
    required String gdxVersion,
    required String abi,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
  }) async {
    final ref = BridgePayload.gdxRef(gdxVersion);
    final targetDir = Directory(AppPaths.bridgeArcDirPath(ref, abi));
    await targetDir.create(recursive: true);

    final installed = <String>[];
    for (final name in BridgePayload.gdxAndroidLibNames) {
      if (File(p.join(targetDir.path, name)).existsSync()) installed.add(name);
    }
    if (installed.length == BridgePayload.gdxAndroidLibNames.length) {
      return installed;
    }

    // 临时目录放桥根下：Android 上系统临时目录不一定可写，桥根一定在应用内部
    final temp = Directory(p.join(AppPaths.bridgeRoot, 'tmp'))
      ..createSync(recursive: true);
    final work = temp.createTempSync('gdx-$gdxVersion-');
    try {
      final zipPath = p.join(work.path, 'libgdx-$gdxVersion-android.zip');
      onStatus?.call('正在下载 GDX $gdxVersion 原生库…');
      await cio.download(
        url: BridgePayload.gdxAndroidZipUrl(gdxVersion),
        savePath: zipPath,
        cancelToken: cancelToken,
      );

      final extractDir = p.join(work.path, 'extract');
      await Directory(extractDir).create(recursive: true);
      await extractArchive(zipPath, extractDir);

      for (final name in BridgePayload.gdxAndroidLibNames) {
        final target = File(p.join(targetDir.path, name));
        if (target.existsSync()) {
          if (!installed.contains(name)) installed.add(name);
          continue;
        }
        final source = File(p.join(extractDir, abi, name));
        if (!source.existsSync()) {
          addLogAndPrint(
            .warning,
            'GDX $gdxVersion 的 zip 里没有 $abi/$name',
            tag: 'Bridge',
          );
          continue;
        }
        await source.copy(target.path);
        installed.add(name);
      }
      addLogAndPrint(
        .info,
        'Android 桥：GDX $gdxVersion 原生库装好了（$abi：${installed.join('、')}）',
        tag: 'Bridge',
      );
    } finally {
      // 解压出来的文件可能只读；删不掉也不影响下次，只是别把错误抛到启动路径
      try {
        work.deleteSync(recursive: true);
      } catch (error) {
        addLogAndPrint(
          .warning,
          '清理 GDX 下载临时目录失败：${removeNewlines('$error')}',
          tag: 'Bridge',
        );
      }
    }
    return installed;
  }

  /// arc 原生库：按 ref + ABI 取进共享库目录，返回装好的文件名
  ///
  /// 名单先按**常规文件名**铺底（`libarc.so` / `libarc-freetype.so`），再尽力列一次
  /// 目录补上多出来的库 —— 列目录走 api，镜像节点常常不代理它（或共享 IP 被限流），
  /// 所以它失败只记一条警告，不能因此一个 `.so` 都不下
  ///
  /// 跟具体游戏版本走（v8 是该版本的 `archash`、v9 起是本体提交，见
  /// [BridgePayload.arcNativeLibUrl]），所以不在首次运行的安装页里做。
  /// [includeBox2d] 由 [NativeLibPlan] 按版本给（v105–v126.2 才多这份库）。
  static Future<List<String>> installArcNatives({
    required String arcRef,
    required String abi,
    bool includeBox2d = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
  }) async {
    final arcDir = Directory(AppPaths.bridgeArcDirPath(arcRef, abi));
    await arcDir.create(recursive: true);

    final names = <String>[];
    for (final module in BridgePayload.arcNativeModulesFor(
      arcRef,
      includeBox2d: includeBox2d,
    )) {
      final moduleNames = <String>{
        ...BridgePayload.arcNativeDefaultLibs(module),
      };
      try {
        final body = await fetchJsonBody(
          BridgePayload.arcNativeContentsUrl(arcRef, abi, module: module),
        );
        moduleNames.addAll(BridgePayload.arcNativeLibNames(body));
      } catch (error) {
        addLogAndPrint(
          .warning,
          '列 arc 原生库失败（$module）：${removeNewlines('$error')}，按常规名单下',
          tag: 'Bridge',
        );
      }

      for (final name in moduleNames) {
        if (!names.contains(name)) names.add(name);
        final target = File(p.join(arcDir.path, name));
        // 已经在库里就直接复用；要重下时才删旧文件（旧的只读，覆盖写不进去）
        if (target.existsSync()) continue;
        onStatus?.call('正在下载 arc 原生库：$name');
        try {
          await cio.download(
            url: BridgePayload.arcNativeLibUrl(
              arcRef,
              abi,
              name,
              module: module,
            ),
            savePath: target.path,
            cancelToken: cancelToken,
          );
        } catch (error) {
          // 该 ref 里没有这个文件（404）不该拖垮整份安装：记一条，继续下一个
          names.remove(name);
          addLogAndPrint(
            .warning,
            'arc 原生库 $name 下载失败：${removeNewlines('$error')}',
            tag: 'Bridge',
          );
        }
      }
    }
    return names;
  }

  /// 装 loader-wrapper（走 mod 时才需要）：库里已有一份就直接复用，一份都没有才下
  ///
  /// 返回可用的 jar 路径；桌面 loader 缺失才返回 null。
  /// **不再检查 wrapper 与 loader / 游戏版本的匹配**：wrapper 是薄适配层，
  /// 自适配任意 loader 版本，读两份 jar 的版本属性再比对只会多两次 IO 和一张误报
  static Future<String?> ensureLoaderWrapper({
    required String? desktopLoaderPath,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
  }) async {
    var wrapper = BridgeLibrary.selectedLoaderWrapper();
    if (wrapper == null) {
      try {
        await BridgeLibrary.installLoaderWrapper(
          cancelToken: cancelToken,
          onStatus: onStatus,
        );
      } catch (error) {
        // 下不到就按「不注入 loader」处理（调用方会按原版起），别把启动直接掀了
        addLogAndPrint(
          .warning,
          '模组加载器适配层下载失败：${removeNewlines('$error')}',
          tag: 'Bridge',
        );
        return null;
      }
      wrapper = BridgeLibrary.selectedLoaderWrapper();
    }
    if (wrapper == null) return null;

    // 没有桌面 loader 就没法注入（调用方按原版起）
    if (desktopLoaderPath == null) return null;

    addLogAndPrint(
      .info,
      'Android 桥：模组加载器适配层就绪'
      '（wrapper ${BridgeLibrary.wrapperVersionOf(wrapper) ?? '（读不出版本）'}）',
      tag: 'Bridge',
    );
    return wrapper.path;
  }

  /// 桥自己的 jar：同一个版本已存在就直接复用（[force] 时删掉重下）
  static Future<void> _installBridgeJar({
    required String tag,
    bool force = false,
    CancelToken? cancelToken,
    void Function(String status)? onStatus,
    void Function(HttpDownloadState state)? onProgress,
  }) async {
    final target = File(BridgePayload.bridgeJarFilePath(tag));
    if (target.existsSync()) {
      if (!force) {
        onStatus?.call('桥已就绪：$tag');
        return;
      }
      // 旧的那份可能已被桥改成只读，重装先删掉
      try {
        target.deleteSync();
      } catch (error) {
        addLogAndPrint(
          .warning,
          '删旧的桥 jar 失败：${removeNewlines('$error')}',
          tag: 'Bridge',
        );
      }
    }

    onStatus?.call('正在下载桥（$tag）…');
    await target.parent.create(recursive: true);
    await cio.download(
      url: BridgePayload.bridgeJarUrl(tag: tag),
      savePath: target.path,
      cancelToken: cancelToken,
      onStatus: onProgress,
    );
    addLogAndPrint(.info, 'Android 桥：装好了 $tag', tag: 'Bridge');
  }
}
