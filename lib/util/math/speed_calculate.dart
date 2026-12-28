import 'dart:async';

import 'package:flutter/cupertino.dart';

class SpeedCalculator {
  final void Function(double) updateCallback;
  final Duration interval;
  ValueNotifier<int> dataNotifier;

  double speed = 0.0;
  late final Timer _timer;
  final List<int> _dataList = [];
  final List<DateTime> _timeList = [];

  SpeedCalculator({
    required this.dataNotifier,
    required this.updateCallback,
    this.interval = const Duration(milliseconds: 200),
  }) {
    _timer = Timer.periodic(interval, _updateSpeed);
  }

  void _updateSpeed(Timer _) {
    if (_timeList.length != _dataList.length) {
      _dataList.clear();
      _timeList.clear();
      speed = 0.0;
      return;
    }
    const sampleQuantity = 16;

    final now = DateTime.now();
    final current = dataNotifier.value;

    // 进度归零或回退（如 206→200 重下）时清空旧窗口，避免算出负速率
    if (_dataList.isNotEmpty && current < _dataList.last) {
      _dataList
        ..clear()
        ..add(current);
      _timeList
        ..clear()
        ..add(now);
      speed = 0.0;
      updateCallback.call(speed);
      return;
    }

    _timeList.add(now);
    _dataList.add(current);

    if (_timeList.length > sampleQuantity) {
      _timeList.removeAt(0);
      _dataList.removeAt(0);
    }

    final length = _timeList.length;
    if (length < 2) return;

    double timeDiffer = 0.0;
    double dataDiffer = 0.0;

    final half = length ~/ 2;

    for (int i = 0; i < half; i++) {
      dataDiffer += _dataList[i + half] - _dataList[i];
      timeDiffer +=
          _timeList[i + half].difference(_timeList[i]).inMilliseconds / 1000;
    }

    if (timeDiffer <= 0) return;
    final computed = dataDiffer / timeDiffer;
    speed = computed.isFinite && computed > 0 ? computed : 0.0;
    updateCallback.call(speed);
  }

  void cancel() {
    _timer.cancel();
  }
}
