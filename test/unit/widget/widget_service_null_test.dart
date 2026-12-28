import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_app/core/errors/failures.dart';
import 'package:todo_app/core/widget/widget_service.dart';
import 'package:todo_app/domain/entities/todo.dart';
import 'package:todo_app/domain/repositories/todo_repository.dart';

class _EmptyRepository implements TodoRepository {
  @override
  Future<Either<Failure, List<Todo>>> getTodos() async => right(<Todo>[]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Object?> savedEmptySlotText(TargetPlatform platform) async {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final saved = <String, Object?>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('home_widget'),
            (call) async {
      if (call.method == 'saveWidgetData') {
        saved[call.arguments['id'] as String] = call.arguments['data'];
      }
      return true;
    });

    SharedPreferences.setMockInitialValues({});
    await WidgetService(
      todoRepository: _EmptyRepository(),
      preferences: await SharedPreferences.getInstance(),
    ).updateWidget();

    expect(saved, contains('todo_1_text'));
    return saved['todo_1_text'];
  }

  // home_widget 의 iOS 구현은 null(NSNull)을 UserDefaults 에 넣으려다 앱을 종료시킨다.
  test('iOS 는 빈 슬롯에 빈 문자열을 쓴다', () async {
    expect(await savedEmptySlotText(TargetPlatform.iOS), '');
  });

  // Android 위젯은 null 과 빈 문자열을 다르게 읽는다.
  test('Android 는 빈 슬롯을 null 로 지운다', () async {
    expect(await savedEmptySlotText(TargetPlatform.android), isNull);
  });
}
