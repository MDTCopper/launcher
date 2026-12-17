import 'package:copper_launcher/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

/// `Task` 上的最小子任务能力：父子关系、取消级联、可等待启动
class _Probe extends Task {
  _Probe(this.body);

  final Future<void> Function(_Probe task) body;

  @override
  Future<void> runTask() => body(this);
}

void main() {
  test('attachSubTask 建立父子关系，父任务取消会级联', () {
    final child = _Probe((_) async {});
    final parent = _Probe((_) async {});
    parent.attachSubTask(child);

    expect(child.isSubTask, isTrue);
    expect(parent.isSubTask, isFalse);
    expect(parent.subTasks, [child]);

    parent.cancel();

    expect(parent.status, TaskStatus.cancel);
    expect(child.status, TaskStatus.cancel);
  });

  test('startAsync 等 runTask 跑完才返回', () async {
    var finished = false;
    final task = _Probe((self) async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      finished = true;
      self.status = TaskStatus.completed;
    });

    await task.startAsync();

    expect(finished, isTrue);
    expect(task.status, TaskStatus.completed);
  });
}
