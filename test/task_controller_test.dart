import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/auth/data/auth_repository.dart';
import 'package:school_life/features/tasks/data/task_repository.dart';
import 'package:school_life/features/tasks/domain/task.dart';

/// 서버 대신 쓰는 가짜 저장소. server 로 스트림 이벤트를 직접 흘린다.
class FakeTaskRepository implements TaskRepository {
  final server = StreamController<List<Task>>.broadcast();
  Completer<String>? createResult;
  Object? failWith;
  final updates = <Task>[];

  @override
  Stream<List<Task>> watchAll() => server.stream;

  @override
  Future<String> create(Task draft) => createResult!.future;

  @override
  Future<void> update(Task task) async {
    if (failWith != null) throw failWith!;
    updates.add(task);
  }

  @override
  Future<void> delete(String id) async {
    if (failWith != null) throw failWith!;
  }
}

void main() {
  late FakeTaskRepository repo;
  late ProviderContainer container;

  List<Task> visible() => container.read(tasksProvider).value ?? const [];
  Future<void> push(List<Task> rows) async {
    repo.server.add(rows);
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() async {
    repo = FakeTaskRepository();
    container = ProviderContainer(
      overrides: [
        taskRepositoryProvider.overrideWithValue(repo),
        authUserIdProvider.overrideWith((ref) => Stream.value('u1')),
      ],
    );
    container.listen(tasksProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
  });

  tearDown(() => container.dispose());

  const a = Task(id: 'a', title: 'A');

  test('완료 체크는 즉시 보이고, 서버에 반영되면 대기 항목이 정리된다', () async {
    await push([a]);
    final controller = container.read(taskControllerProvider.notifier);

    final future = controller.setDone(a, true);
    expect(visible().single.isDone, isTrue); // 응답 전에 이미 완료로 보임
    await future;

    // 서버가 아직 옛 값을 보내도 화면은 완료 유지
    expect(visible().single.isDone, isTrue);

    await push([a.withDone(true, now: DateTime.now())]);
    expect(container.read(taskControllerProvider), isEmpty);
    expect(visible().single.isDone, isTrue);
  });

  test('저장 실패 시 원래 값으로 되돌리고 예외를 던진다', () async {
    await push([a]);
    repo.failWith = Exception('network');
    final controller = container.read(taskControllerProvider.notifier);

    await expectLater(controller.setDone(a, true), throwsException);
    expect(visible().single.isDone, isFalse);
    expect(container.read(taskControllerProvider), isEmpty);
  });

  test('새 할 일: 임시 행이 보이고, 실제 행이 오면 중복 없이 교체된다', () async {
    await push([a]);
    repo.createResult = Completer();
    final controller = container.read(taskControllerProvider.notifier);

    final future = controller.create(const Task(id: '', title: '새 일'));
    expect(visible().map((t) => t.title), ['A', '새 일']);
    expect(isLocalTask(visible().last), isTrue);

    // 실시간 이벤트가 insert 응답보다 먼저 도착하는 경우
    await push([a, const Task(id: 'b', title: '새 일')]);
    expect(visible().map((t) => t.id), ['a', 'b']);

    repo.createResult!.complete('b');
    await future;
    expect(visible().map((t) => t.id), ['a', 'b']);
    expect(container.read(taskControllerProvider), isEmpty);
  });

  test('새 할 일 저장 실패 시 임시 행이 사라진다', () async {
    await push([a]);
    repo.createResult = Completer();
    final controller = container.read(taskControllerProvider.notifier);

    final future = controller.create(const Task(id: '', title: '실패'));
    expect(visible(), hasLength(2));
    repo.createResult!.completeError(Exception('network'));
    await expectLater(future, throwsException);
    expect(visible().map((t) => t.id), ['a']);
  });

  test('삭제는 즉시 사라지고, 서버에서도 없어지면 정리된다', () async {
    await push([a]);
    final controller = container.read(taskControllerProvider.notifier);
    await controller.delete(a);
    expect(visible(), isEmpty);
    await push([]);
    expect(container.read(taskControllerProvider), isEmpty);
  });
}
