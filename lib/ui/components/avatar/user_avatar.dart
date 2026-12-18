import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/util/io/avatar_cache.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 用户头像：有 `avatar_url` 就加载（**落盘缓存**，下次启动秒出），
/// 没有 / 加载失败退回一个圆底图标
///
/// BBS 的 `/me` 与好友在线聚合都带 `avatar_url`（站内相对路径，要按 [MdtbbsConfig.resolveUrl] 补全）
class UserAvatar extends StatefulWidget {
  const UserAvatar({
    super.key,
    this.url,
    this.size = 28,
    this.fallbackIcon = CuIcons.person,
  });

  final String? url;
  final double size;
  final IconData fallbackIcon;

  /// 按物理像素（逻辑尺寸 × DPR）挑选服务端缩略图档位，避免高分手机拉 32/64px 缩略图发糊：
  /// - 物理像素 <= 64 → `?size=64`
  /// - 物理像素 <= 128 → `?size=128`
  /// - 物理像素 > 128 → 直接拉原图（大头像高 DPR 场景，落盘缓存只下一次）
  @visibleForTesting
  static String sizedUrl(
    String url,
    double logicalSize, {
    double devicePixelRatio = 1.0,
  }) {
    final uri = Uri.tryParse(url);
    final physicalPx = (logicalSize * devicePixelRatio).ceil();
    final existingSize = int.tryParse(uri?.queryParameters['size'] ?? '');
    if (physicalPx > 128) {
      if (uri == null || existingSize == null || existingSize >= physicalPx) {
        return url;
      }
      final next = Map<String, String>.from(uri.queryParameters)
        ..remove('size');
      if (next.isEmpty) {
        return Uri(
          scheme: uri.scheme,
          userInfo: uri.userInfo,
          host: uri.host,
          port: uri.hasPort ? uri.port : null,
          path: uri.path,
          fragment: uri.hasFragment ? uri.fragment : null,
        ).toString();
      }
      return uri.replace(queryParameters: next).toString();
    }
    final bucket = physicalPx <= 64 ? 64 : 128;
    if (existingSize != null && existingSize >= bucket) return url;
    if (uri == null) return '$url?size=$bucket';
    return uri
        .replace(
          queryParameters: {
            ...uri.queryParameters,
            'size': '$bucket',
          },
        )
        .toString();
  }

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  File? _file;
  String? _resolvedUrl;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(UserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.size != widget.size) {
      _resolve();
    }
  }

  void _resolve() {
    final raw = widget.url;
    if (raw == null || raw.isEmpty) {
      _resolvedUrl = null;
      _file = null;
      return;
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final url = UserAvatar.sizedUrl(
      MdtbbsConfig.resolveUrl(raw),
      widget.size,
      devicePixelRatio: dpr,
    );
    if (url == _resolvedUrl && _file != null) return;
    _resolvedUrl = url;
    final cached = AvatarCache.cached(url);
    if (cached != null) {
      _file = cached;
      return;
    }
    _file = null;
    AvatarCache.load(url).then((file) {
      if (!mounted || _resolvedUrl != url || file == null) return;
      setState(() => _file = file);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final size = widget.size;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        shape: BoxShape.circle,
      ),
      child: Icon(
        widget.fallbackIcon,
        size: size * 0.6,
        color: colors.itemSecondary,
      ),
    );
    final file = _file;
    if (file == null) return fallback;
    // FittedBox 兜住父级的挤压：不然高度被压小、ClipOval 就成了椭圆
    return SizedBox(
      width: size,
      height: size,
      child: FittedBox(
        fit: BoxFit.contain,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: size,
          height: size,
          child: ClipOval(
            child: Image.file(
              file,
              cacheWidth: (size * dpr).ceil().clamp(64, 512),
              filterQuality: FilterQuality.medium,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
          ),
        ),
      ),
    );
  }
}
