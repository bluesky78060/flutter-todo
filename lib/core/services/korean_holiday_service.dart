/// Holiday info model for displaying holiday details
class HolidayInfo {
  final int day;
  final String nameKo;
  final String nameEn;
  final String descriptionKo;
  final String descriptionEn;

  HolidayInfo({
    required this.day,
    required this.nameKo,
    required this.nameEn,
    required this.descriptionKo,
    required this.descriptionEn,
  });
}

/// Service to provide Korean public holidays
///
/// 날짜와 이름을 [_holidaysOfYear] 한 곳에서 만든다. 따로 두었더니 한쪽만 갱신됐다.
class KoreanHolidayService {
  static final Map<int, Map<DateTime, List<HolidayInfo>>> _yearCache = {};

  /// Returns a Set of day numbers that are holidays
  static Future<Set<int>> getHolidaysForMonth(int year, int month) async =>
      (await getHolidayNamesForMonth(year, month)).keys.toSet();

  /// Check if a specific day is a holiday
  static Future<bool> isHoliday(int year, int month, int day) async =>
      (await getHolidaysForMonth(year, month)).contains(day);

  /// Returns a Map of day number to holiday name (Korean)
  static Future<Map<int, String>> getHolidayNamesForMonth(
      int year, int month) async {
    return {
      for (final entry in _holidaysOfYear(year).entries)
        if (entry.key.month == month)
          entry.key.day: entry.value.map((h) => h.nameKo).join('·'),
    };
  }

  /// 공휴일마다 하나씩, 날짜순. 선택한 날의 이름을 찾는 화면이 연휴 전부를 필요로 한다.
  static Future<List<HolidayInfo>> getHolidayInfoForMonth(
      int year, int month) async {
    final entries = _holidaysOfYear(year)
        .entries
        .where((e) => e.key.month == month)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return [
      for (final entry in entries)
        HolidayInfo(
          day: entry.key.day,
          nameKo: entry.value.map((h) => h.nameKo).join('·'),
          nameEn: entry.value.map((h) => h.nameEn).join(' / '),
          descriptionKo: entry.value.first.descriptionKo,
          descriptionEn: entry.value.first.descriptionEn,
        ),
    ];
  }

  /// Clear the cache
  static void clearCache() => _yearCache.clear();

  // 음력 명절의 양력 날짜(설날·부처님오신날·추석 당일).
  // 2027 은 월력요항과 대조했다. 2028~2030 은 공식 월력요항이 아직 없다.
  static const Map<int, List<(int, int)>> _lunar = {
    2024: [(2, 10), (5, 15), (9, 17)],
    2025: [(1, 29), (5, 5), (10, 6)],
    2026: [(2, 17), (5, 24), (9, 25)],
    2027: [(2, 7), (5, 13), (9, 15)],
    2028: [(1, 27), (5, 2), (10, 3)],
    2029: [(2, 13), (5, 20), (9, 22)],
    2030: [(2, 3), (5, 9), (9, 12)],
  };

  /// 규칙으로 만들 수 없는 선거일·임시공휴일. 새로 지정되면 여기에 더한다.
  static const Map<int, List<(int, int, String, String)>> _oneOff = {
    2024: [
      (4, 10, '국회의원선거일', 'Election Day'),
      (10, 1, '임시공휴일', 'Temporary Holiday'),
    ],
    2025: [
      (1, 27, '임시공휴일', 'Temporary Holiday'),
      (6, 3, '대통령선거일', 'Election Day'),
    ],
    2026: [(6, 3, '지방선거일', 'Election Day')],
    2028: [(4, 12, '국회의원선거일', 'Election Day')],
    2030: [
      (3, 27, '대통령선거일', 'Election Day'),
      (6, 12, '지방선거일', 'Election Day'),
    ],
  };

  static Map<DateTime, List<HolidayInfo>> _holidaysOfYear(int year) =>
      _yearCache.putIfAbsent(year, () => _build(year));

  static Map<DateTime, List<HolidayInfo>> _build(int year) {
    final days = <DateTime, List<HolidayInfo>>{};
    // 대체공휴일 대상. 연휴는 묶음 뒤에 붙고, weekend 는 휴일로 치는 요일이다.
    final substitutable = <(List<DateTime>, Set<int>)>[];

    void add(DateTime date, String ko, String en, String descKo, String descEn) {
      days.putIfAbsent(date, () => []).add(HolidayInfo(
            day: date.day,
            nameKo: ko,
            nameEn: en,
            descriptionKo: descKo,
            descriptionEn: descEn,
          ));
    }

    const satSun = {DateTime.saturday, DateTime.sunday};
    void single(int month, int day, String ko, String en, String descKo,
        String descEn,
        {bool substitute = true}) {
      final date = DateTime.utc(year, month, day);
      add(date, ko, en, descKo, descEn);
      if (substitute) substitutable.add(([date], satSun));
    }

    single(1, 1, '신정', "New Year's Day", '새해 첫날을 기념하는 날',
        'Celebration of the first day of the new year',
        substitute: false);
    single(3, 1, '삼일절', 'Independence Movement Day', '1919년 3월 1일 독립운동을 기념하는 날',
        'Commemorates the 1919 independence movement');
    single(5, 5, '어린이날', "Children's Day", '어린이의 인격을 존중하고 그 행복을 도모하기 위해 지정한 날',
        'A day to celebrate and respect children');
    single(6, 6, '현충일', 'Memorial Day', '국가를 위해 헌신한 분들을 추도하는 날',
        'Day of remembrance for those who died for the nation',
        substitute: false);
    single(8, 15, '광복절', 'Liberation Day', '1945년 8월 15일 한국 독립을 기념하는 날',
        'Celebrates Korean independence on August 15, 1945');
    single(10, 3, '개천절', 'National Foundation Day', '단군왕검이 고조선을 건국한 것을 기념하는 날',
        'Commemorates the founding of Gojoseon by Dangun');
    single(10, 9, '한글날', 'Hangul Day', '한글 창제를 기념하고 우리 글 한글의 우수성을 기리는 날',
        'Celebrates the creation and excellence of Hangul');
    single(12, 25, '성탄절', 'Christmas', '예수 그리스도의 탄생을 축하하는 날',
        'Celebrates the birth of Jesus Christ');
    // 2026년 개정으로 공휴일이 됐다.
    if (year >= 2026) {
      single(5, 1, '노동절', 'Labor Day', '노동의 가치를 기리는 날',
          'Honors the value of labor');
      single(7, 17, '제헌절', 'Constitution Day', '대한민국 헌법 공포를 기념하는 날',
          'Commemorates the promulgation of the Constitution');
    }

    final lunar = _lunar[year];
    if (lunar != null) {
      final [seollal, buddha, chuseok] = lunar;
      void threeDays((int, int) center, String ko, String en, String descKo,
          String descEn) {
        final block = [
          for (var offset = -1; offset <= 1; offset++)
            DateTime.utc(year, center.$1, center.$2 + offset),
        ];
        for (final date in block) {
          add(date, ko, en, descKo, descEn);
        }
        substitutable.add((block, const {DateTime.sunday}));
      }

      threeDays(seollal, '설날', 'Lunar New Year', '음력 1월 1일, 한 해를 시작하는 명절',
          'First day of Lunar calendar, Korean New Year celebration');
      single(buddha.$1, buddha.$2, '부처님오신날', "Buddha's Birthday",
          '불교의 창시자 석가모니 부처님의 탄생을 기념하는 명절', 'Celebrates the birth of Buddha');
      threeDays(chuseok, '추석', 'Chuseok', '음력 8월 15일, 가을 추수를 감사하는 명절',
          'Harvest festival celebrated on 15th day of lunar August');
    }

    for (final (month, day, ko, en) in _oneOff[year] ?? const <(int, int, String, String)>[]) {
      add(DateTime.utc(year, month, day), ko, en, ko, en);
    }

    // 대체공휴일: 쉬는 요일이나 다른 공휴일과 겹치면 뒤의 첫 평일.
    // 두 공휴일이 같은 날이면 한 번만 준다.
    substitutable.sort((a, b) => a.$1.first.compareTo(b.$1.first));
    final compensated = <DateTime>{};
    for (final (block, weekend) in substitutable) {
      for (final date in block) {
        final lost = weekend.contains(date.weekday) || days[date]!.length > 1;
        if (!lost || !compensated.add(date)) continue;

        var next = block.last.add(const Duration(days: 1));
        while (satSun.contains(next.weekday) || days.containsKey(next)) {
          next = next.add(const Duration(days: 1));
        }
        final origin = days[date]!.first;
        add(
          next,
          '${origin.nameKo} 대체공휴일',
          '${origin.nameEn} (Alternative)',
          '${origin.nameKo}이(가) 주말이나 다른 공휴일과 겹쳐 지정된 대체 공휴일',
          'Alternative holiday for ${origin.nameEn}',
        );
      }
    }

    return days;
  }
}
