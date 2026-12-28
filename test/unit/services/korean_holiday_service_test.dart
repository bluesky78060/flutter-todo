import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/services/korean_holiday_service.dart';

Future<List<String>> holidaysOf(int year) async {
  final result = <String>[];
  for (var month = 1; month <= 12; month++) {
    final days = await KoreanHolidayService.getHolidaysForMonth(year, month);
    result.addAll((days.toList()..sort()).map((d) => '$month/$d'));
  }
  return result;
}

void main() {
  setUp(KoreanHolidayService.clearCache);

  // 우주항공청 「2027년 월력요항」(2026-06-29)의 관공서 공휴일 목록.
  test('2027년은 월력요항과 일치한다', () async {
    expect(await holidaysOf(2027), [
      '1/1', '2/6', '2/7', '2/8', '2/9', '3/1', '5/1', '5/3', '5/5', '5/13', //
      '6/6', '7/17', '7/19', '8/15', '8/16', '9/14', '9/15', '9/16', '10/3',
      '10/4', '10/9', '10/11', '12/25', '12/27',
    ]);
  });

  test('2024~2030년의 모든 공휴일에 이름이 있다', () async {
    for (var year = 2024; year <= 2030; year++) {
      for (var month = 1; month <= 12; month++) {
        final days = await KoreanHolidayService.getHolidaysForMonth(year, month);
        final names =
            await KoreanHolidayService.getHolidayNamesForMonth(year, month);
        expect(names.keys.toSet(), days, reason: '$year-$month');
      }
    }
  });

  test('연휴의 모든 날을 눌러도 이름이 있다', () async {
    final feb = await KoreanHolidayService.getHolidayInfoForMonth(2027, 2);
    expect(feb.map((h) => h.day), [6, 7, 8, 9]);
    expect(feb[1].nameKo, '설날');
  });

  test('2030년 선거일이 들어 있다', () async {
    expect(await holidaysOf(2030), containsAll(['3/27', '6/12']));
  });

  test('겹치는 날은 대체공휴일이 하루만 생긴다', () async {
    final may2025 = await KoreanHolidayService.getHolidayNamesForMonth(2025, 5);
    expect(may2025.keys.toSet(), {5, 6});
    final oct2028 = await KoreanHolidayService.getHolidayNamesForMonth(2028, 10);
    expect(oct2028.keys.toSet(), {2, 3, 4, 5, 9});
  });

  test('제헌절·노동절은 2026년부터 공휴일이다', () async {
    expect(await holidaysOf(2025), isNot(contains('7/17')));
    expect(await holidaysOf(2025), isNot(contains('5/1')));
    expect(await holidaysOf(2026), containsAll(['5/1', '7/17']));
  });
}
