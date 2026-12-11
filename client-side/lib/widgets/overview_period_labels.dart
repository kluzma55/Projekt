import 'diary_date_header.dart';

String overviewDayLabel(DateTime date) =>
    '${date.day}. ${date.month}. ${date.year}';

String overviewShortRange(DateTime start, DateTime end) =>
    start == end ? '${start.day}.' : '${start.day}.–${end.day}.';

String overviewLongRange(DateTime start, DateTime end) {
  final range = DiaryDateUtils.formatDateRange(start, end);
  return start == end
      ? range.split(' – ').last
      : range.replaceFirst(' – ', '–');
}
