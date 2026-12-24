import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const galleryChannel = MethodChannel(
    'io.github.copper.launcher/android_gallery_picker',
  );

  tearDown(() {
    PathSelector.debugForceAndroidGallery = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(galleryChannel, null);
  });

  test('Android 端 selectImage 直达原生图库通道并返回选中路径', () async {
    PathSelector.debugForceAndroidGallery = true;
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(galleryChannel, (call) async {
          calls.add(call.method);
          return '/data/user/0/io.github.copper.launcher/cache/picked_images/icon_1.png';
        });

    final picked = await PathSelector.selectImage(
      confirmButtonText: '选择图标',
      typeLabel: '图片',
    );

    expect(calls, ['pickImage']);
    expect(
      picked,
      '/data/user/0/io.github.copper.launcher/cache/picked_images/icon_1.png',
    );
  });

  test('Android 端用户在图库取消选图时直接返回 null，不再弹出文件选择器', () async {
    PathSelector.debugForceAndroidGallery = true;
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(galleryChannel, (call) async {
          calls.add(call.method);
          return null;
        });

    final picked = await PathSelector.selectImage(
      confirmButtonText: '选择图标',
      typeLabel: '图片',
    );

    expect(calls, ['pickImage']);
    expect(picked, isNull);
  });
}
