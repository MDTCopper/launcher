import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/future/readme_view.dart';
import 'package:copper_launcher/ui/components/future/readme_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;

ModOfficialListEntry _meta() => ModOfficialListEntry(
  repo: 'author/repo',
  name: 'demo',
  author: 'author',
  lastUpdated: DateTime(2026, 9, 12),
  stars: 0,
  minGameVersion: '136',
  hasScripts: true,
  hasJava: false,
  description: '',
);

/// 收集节点树里的纯文本（辅助断言）
String _textOf(dynamic node) {
  if (node is md.Text) return node.text;
  if (node is md.UnparsedContent) return node.textContent;
  if (node is md.Element) {
    return (node.children ?? const []).map(_textOf).join();
  }
  return '';
}

List<dynamic> _flatten(dynamic node) => [
  node,
  if (node is md.Element)
    for (final child in (node.children ?? const [])) ..._flatten(child),
];

void main() {
  group('resolveLink：README 链接解析', () {
    test('相对路径 → GitHub blob 地址', () {
      expect(
        ReadmeView.resolveLink(ReadmeSource.ofMod(_meta()), './docs/usage.md'),
        'https://github.com/author/repo/blob/main/docs/usage.md',
      );
      expect(
        ReadmeView.resolveLink(ReadmeSource.ofMod(_meta()), 'assets/icon.png'),
        'https://github.com/author/repo/blob/main/assets/icon.png',
      );
    });

    test('目录（以 / 结尾、无后缀）→ tree 地址', () {
      expect(
        ReadmeView.resolveLink(ReadmeSource.ofMod(_meta()), 'docs/'),
        'https://github.com/author/repo/tree/main/docs/',
      );
      expect(
        ReadmeView.resolveLink(ReadmeSource.ofMod(_meta()), 'changelog'),
        'https://github.com/author/repo/tree/main/changelog',
      );
    });

    test('缓存了实际分支时用该分支', () {
      final mod = _meta()..mainBranchCache = 'master';
      expect(
        ReadmeView.resolveLink(ReadmeSource.ofMod(mod), 'readme.md'),
        'https://github.com/author/repo/blob/master/readme.md',
      );
    });

    test('锚点返回 null（暂不支持页内跳转）', () {
      expect(ReadmeView.resolveLink(ReadmeSource.ofMod(_meta()), '#安装'), isNull);
    });

    test('绝对地址原样返回', () {
      expect(
        ReadmeView.resolveLink(ReadmeSource.ofMod(_meta()), 'https://example.com'),
        'https://example.com',
      );
      expect(
        ReadmeView.resolveLink(ReadmeSource.ofMod(_meta()), 'mailto:author@example.com'),
        'mailto:author@example.com',
      );
    });
  });

  group('parseHtml：直写 HTML 小解析器', () {
    test('嵌套标签构成节点树', () {
      final nodes = ReadmeView.parseHtml(
        '<div align="center"><b>hi</b></div>',
      )!;
      expect(nodes, hasLength(1));
      final div = nodes.first;
      expect(div.tag, 'div');
      expect(div.attributes['align'], 'center');
      final bold = div.children.first;
      expect(bold.tag, 'b');
      expect(bold.children.first.text, 'hi');
    });

    test('自闭合与 void 标签成为叶子节点', () {
      final nodes = ReadmeView.parseHtml('前<br><img src="a.png">')!;
      expect(nodes[0].tag, isNull, reason: '前缀文本');
      expect(nodes[1].tag, 'br');
      final img = nodes[2];
      expect(img.tag, 'img');
      expect(img.attributes['src'], 'a.png');
      expect(img.children, isEmpty);
    });

    test('未闭合标签自动收尾', () {
      final nodes = ReadmeView.parseHtml('<b>没闭合')!;
      expect(nodes, hasLength(1));
      expect(nodes.first.tag, 'b');
      expect(nodes.first.children.first.text, '没闭合');
    });

    test('实体被解码', () {
      final nodes = ReadmeView.parseHtml('a &amp; b &lt;tag&gt;')!;
      expect(nodes.first.text, 'a & b <tag>');
    });

    test('含注释 / 残缺标签时放弃解析', () {
      expect(ReadmeView.parseHtml('<!-- 注释 --><b>x</b>'), isNull);
      expect(ReadmeView.parseHtml('a < b'), isNull);
    });
  });

  group('真实 README 模式（NewHorizon / Asthosus / factoriodustry）', () {
    test('Asthosus：<div align = center>（无引号属性）跨块合并出一个容器', () {
      final nodes = ReadmeView.parseMarkdown(
        '<div align = center>\n\n<br>\n\n![Logo]\n<br>\n### 标题\n</div>\n\n'
        '[Logo]: github/logo.png',
      );
      final divs = [
        for (final node in nodes)
          if (node is md.Element && node.tag == 'div') node,
      ];
      expect(divs, hasLength(1), reason: '开标签与闭标签跨块合并成一个容器');
      expect(
        divs.first.attributes['align'],
        'center',
        reason: '无引号 / 等号两侧带空格的属性也要解析',
      );
      final flat = _flatten(divs.first);
      expect(
        flat.where((node) => node is md.Element && node.tag == 'img'),
        isNotEmpty,
        reason: 'div 里的引用图片应成为容器子内容',
      );
      expect(
        flat.where(
          (node) =>
              node is md.Element && RegExp(r'^h[1-6]$').hasMatch(node.tag),
        ),
        isNotEmpty,
        reason: 'div 里的 h3 标题应成为容器子内容',
      );
    });

    test('Asthosus：引用式图片 ![Logo] 能解析出真实 src', () {
      final nodes = ReadmeView.parseMarkdown(
        '![Logo]\n\n[Logo]: github/logo.png',
      );
      final flat = [for (final node in nodes) ..._flatten(node)];
      final srcs = [
        for (final node in flat)
          if (node is md.Element && node.tag == 'img') node.attributes['src'],
      ];
      expect(srcs, contains('github/logo.png'));
    });

    test('factoriodustry：<a href><img></a> 结构解析（链接可点击的前提）', () {
      final tree = ReadmeView.parseHtml(
        '<a href="https://ibb.co/x"><img src="https://i.ibb.co/y.png" alt="i"></a>',
      )!;
      expect(tree, hasLength(1));
      expect(tree.first.tag, 'a');
      expect(tree.first.attributes['href'], 'https://ibb.co/x');
      final img = tree.first.children.first;
      expect(img.tag, 'img');
      expect(img.attributes['src'], 'https://i.ibb.co/y.png');
    });

    test('GFM：任务清单 / 表格 / emoji / 提示框的结构', () {
      final nodes = ReadmeView.parseMarkdown(
        '- [x] 完成\n\n| a | b |\n|---|---|\n| 1 | 2 |\n\n:tada:\n\n'
        '> [!IMPORTANT]\n> 内容',
      );
      final flat = [for (final node in nodes) ..._flatten(node)];

      expect(
        flat.where(
          (node) =>
              node is md.Element &&
              node.tag == 'input' &&
              node.attributes.containsKey('checked'),
        ),
        isNotEmpty,
        reason: '任务清单',
      );
      expect(
        flat.where((node) => node is md.Element && node.tag == 'table'),
        isNotEmpty,
        reason: '表格',
      );
      expect(nodes.map(_textOf).join(), contains('🎉'), reason: 'emoji 短代码');
      expect(
        flat.where((node) => node is md.Element && node.tag == 'blockquote'),
        isNotEmpty,
        reason: '提示框的引用块',
      );
    });
  });

  group('真实样本（本机 build/ 下有 fixture 才跑）', () {
    final fixtures = {
      'NewHorizonMod': 'build/readme_NewHorizonMod.md',
      'Asthosus': 'build/readme_Asthosus.md',
      'factoriodustry': 'build/readme_factoriodustry.md',
    };

    for (final entry in fixtures.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;

      test('${entry.key}：解析并统计渲染单元', () {
        final nodes = ReadmeView.parseMarkdown(file.readAsStringSync());
        final flat = [for (final node in nodes) ..._flatten(node)];
        int count(bool Function(md.Node) test) =>
            flat.where((node) => node is md.Element && test(node)).length;

        final images = count((it) => it is md.Element && it.tag == 'img');
        final links = count((it) => it is md.Element && it.tag == 'a');
        final headings = count(
          (it) => it is md.Element && RegExp(r'^h[1-6]$').hasMatch(it.tag),
        );
        final tables = count((it) => it is md.Element && it.tag == 'table');
        // ignore: avoid_print
        print(
          '${entry.key}: 顶层块=${nodes.length} 图=$images 链接=$links '
          '标题=$headings 表格=$tables',
        );
        expect(nodes, isNotEmpty);
      });
    }
  });

  group('Community 列表：标题与嵌套图片分行（NewHorizon）', () {
    test('每个 li 含「标题段落 + 图片段落」两个块级子节点', () {
      final nodes = ReadmeView.parseMarkdown(
        '+ **Discord Server**\n\n'
        '  [![Discord](https://img.shields.io/discord/1.svg)](https://discord.gg/x)\n\n'
        '+ **QQ Group | QQ群**\n\n'
        '  ![QQ](github-pictures/qq-code.png)',
      );
      final list = nodes.whereType<md.Element>().firstWhere(
        (node) => node.tag == 'ul' || node.tag == 'ol',
      );
      final items = [
        for (final node in list.children ?? const [])
          if (node is md.Element && node.tag == 'li') node,
      ];
      expect(items, hasLength(2));

      for (final item in items) {
        final childBlocks = [
          for (final node in item.children ?? const [])
            if (node is md.Element && node.tag == 'p') node,
        ];
        expect(childBlocks, hasLength(2), reason: '标题一段、图片一段');
        final images = [
          for (final block in childBlocks)
            ..._flatten(
              block,
            ).where((node) => node is md.Element && node.tag == 'img'),
        ];
        expect(images, isNotEmpty, reason: '第二个段落里应有图片');
      }
    });
  });
}
