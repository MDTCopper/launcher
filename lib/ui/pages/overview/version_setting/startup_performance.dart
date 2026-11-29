part of '../version_setting.dart';

/// 启动设置 · 性能卡的自定义内存上限滑条
///
/// Copper 风格滑条，组件在 `lib/ui/components/core/cu_slider.dart`
/// （`CuSlider`）：
/// 粗横条轨道 + 中间竖杠、长按聚拢加粗合并动效、磨砂调整浮窗面板、
/// 离散档位点（太密自动隐藏）、点击平滑滑动到最近档位与键盘步进；
///
/// 本文件保留为性能卡占位：GB 映射 / 档位吸附（`memoryRankList`）/ 配置保存的接线在
/// [startup_section.dart] 的 `_buildMemorySliderBlock` 里，组件只吃归一化值。
