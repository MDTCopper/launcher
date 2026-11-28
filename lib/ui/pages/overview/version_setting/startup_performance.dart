part of '../version_setting.dart';

/// 启动设置 · 性能卡的自定义内存上限滑条
///
/// 2026-11-28 用户定稿为 M3 竖杠风格，组件已抽到
/// `lib/ui/components/core/cu_memory_slider.dart`（`CuMemorySlider`）：
/// 中间竖杠 + 左右横线轨道（固定间隙、激活/未激活分色）、离散档位点（太密自动隐藏）、
/// 点击动画到最近档位、长按合并（横线靠拢 + 竖杠变高 + 上方数值气泡）。
///
/// 本文件保留为性能卡占位：GB 映射 / 档位吸附（`memoryRankList`）/ 配置保存的接线在
/// [startup_section.dart] 的 `_buildMemorySliderBlock` 里，组件只吃归一化值。
