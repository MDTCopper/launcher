import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

/// 造一个 **Steam 版 Mindustry 安装目录**：
/// `jre/desktop.jar`（真能被 `FileReader` 认成 `modifier=steam` 的 jar）
/// + `jre/bin/java[.exe]`（Steam 自带 JRE）+ `saves/`（Steam 版的数据目录）
Directory makeSteamInstall(
  Directory root, {
  String folder = 'Mindustry',
  String build = '157.4',
  String number = '8',
  String modifier = 'steam',
  bool withJava = true,
}) {
  final install = Directory(p.join(root.path, folder))
    ..createSync(recursive: true);

  final archive = Archive()
    ..add(
      ArchiveFile.string(
        'version.properties',
        'number=$number\n'
            'build=$build\n'
            'modifier=$modifier\n'
            'androidBuildCode=30428\n'
            'type=official\n'
            'commitHash=unknown\n',
      ),
    )
    ..add(
      ArchiveFile.string(
        'META-INF/MANIFEST.MF',
        'Manifest-Version: 1.0\n'
            'Main-Class: mindustry.desktop.DesktopLauncher\n',
      ),
    );
  File(p.join(install.path, 'jre', 'desktop.jar'))
    ..createSync(recursive: true)
    ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));

  if (withJava) {
    File(
      p.join(
        install.path,
        'jre',
        'bin',
        Platform.isWindows ? 'java.exe' : 'java',
      ),
    ).createSync(recursive: true);
  }
  Directory(p.join(install.path, 'saves')).createSync(recursive: true);
  return install;
}

/// 把 Windows 路径写成 VDF 里的形态（反斜杠要转义）
String vdfPath(String path) => path.replaceAll(r'\', r'\\');
