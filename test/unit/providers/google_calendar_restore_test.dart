import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_app/core/services/google_calendar_service.dart';
import 'package:todo_app/presentation/providers/database_provider.dart';
import 'package:todo_app/presentation/providers/google_calendar_provider.dart';
import 'package:todo_app/presentation/providers/google_calendar_service_provider.dart';

/// 조용한 로그인이 항상 성공하는 상황(Android 의 signOut 이후 포함).
class _StubCalendarService extends GoogleCalendarService {
  _StubCalendarService() : super.forTesting();

  @override
  Future<bool> connect() async => true;

  @override
  Future<bool> restore() async => true;

  @override
  Future<void> disconnect() async {}

  @override
  void detach() {}

  @override
  String? get currentUserEmail => null;
}

void main() {
  late SharedPreferences prefs;

  var currentUser = 'a';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  /// 앱을 새로 켠 것처럼 컨테이너를 만든다.
  Future<ProviderContainer> start(String userId) async {
    currentUser = userId;
    final container = ProviderContainer(overrides: [
      googleCalendarServiceProvider.overrideWithValue(_StubCalendarService()),
      calendarOwnerIdProvider.overrideWithValue(() => currentUser),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    addTearDown(container.dispose);
    container.read(googleCalendarProvider);
    await Future<void>.delayed(Duration.zero);
    return container;
  }

  bool connected(ProviderContainer c) =>
      c.read(googleCalendarProvider).isConnected;

  Future<void> connectAs(String userId) async {
    final c = await start(userId);
    await c.read(googleCalendarProvider.notifier).connect();
  }

  test('연결한 사용자는 다시 켜도 연결 상태다', () async {
    await connectAs('a');
    expect(connected(await start('a')), isTrue);
  });

  test('연결한 적이 없으면 복원하지 않는다', () async {
    expect(connected(await start('a')), isFalse);
  });

  test('연결 해제한 뒤에는 복원하지 않는다', () async {
    await connectAs('a');
    final c = await start('a');
    await c.read(googleCalendarProvider.notifier).disconnect();
    expect(connected(await start('a')), isFalse);
  });

  test('켜 둔 채 계정을 바꾸면 연결이 끊기고, 새 연결은 새 사용자 것이 된다', () async {
    await connectAs('a');
    final c = await start('a');
    expect(connected(c), isTrue);

    currentUser = 'b';
    await c.read(googleCalendarProvider.notifier).onUserChanged();
    expect(connected(c), isFalse);

    await c.read(googleCalendarProvider.notifier).connect();
    expect(prefs.getString(calendarOwnerKey), 'b');
  });

  test('다른 앱 사용자에게는 복원하지 않는다', () async {
    await connectAs('a');
    expect(connected(await start('b')), isFalse);
  });
}
