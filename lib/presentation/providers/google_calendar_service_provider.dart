/// Google Calendar 서비스 프로바이더.
///
/// 별도 파일인 이유: 이 프로바이더는 google_calendar_provider.dart 안에
/// 있었는데, 그 파일이 todo_providers.dart 를 import 한다. 그래서
/// todo_providers 쪽에서 캘린더 서비스를 쓰려면 순환 import 가 됐다.
///
/// 아무것도 의존하지 않는 리프 프로바이더를 리프 파일로 내려 두면
/// 양쪽이 순환 없이 참조할 수 있다.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:todo_app/core/services/google_calendar_service.dart';

final googleCalendarServiceProvider = Provider<GoogleCalendarService>((ref) {
  return GoogleCalendarService();
});

/// 캘린더 연결의 주인으로 기록할 앱 사용자 ID.
/// 값이 아니라 함수다. 값을 돌려주면 처음 읽은 ID 가 캐시돼 계정이 바뀌어도 그대로다.
final calendarOwnerIdProvider = Provider<String? Function()>(
    (ref) => () => Supabase.instance.client.auth.currentUser?.id);
