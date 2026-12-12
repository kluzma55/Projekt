import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';

/// Shared Czech date formatting and comparison helpers used by
/// [DiaryDateHeader] and [DiaryDatePickerDialog].
abstract class DiaryDateUtils {
  static const List<String> _shortWeekdays = [
    'Po',
    'Út',
    'St',
    'Čt',
    'Pá',
    'So',
    'Ne',
  ];

  static const List<String> _monthsNominative = [
    'Leden',
    'Únor',
    'Březen',
    'Duben',
    'Květen',
    'Červen',
    'Červenec',
    'Srpen',
    'Září',
    'Říjen',
    'Listopad',
    'Prosinec',
  ];

  static const List<String> _monthsGenitive = [
    'ledna',
    'února',
    'března',
    'dubna',
    'května',
    'června',
    'července',
    'srpna',
    'září',
    'října',
    'listopadu',
    'prosince',
  ];

  /// Normalizes [date] to local midnight (`year`, `month`, `day`).
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Returns `true` when [a] and [b] fall on the same calendar day.
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Returns weekday header abbreviations (`Po`..`Ne`).
  static List<String> get shortWeekdays => _shortWeekdays;

  /// Formats e.g. `St 28. října`.
  static String formatWeekdayDayMonth(DateTime date) =>
      '${_shortWeekdays[date.weekday - 1]} ${date.day}. ${_monthsGenitive[date.month - 1]}';

  /// Formats e.g. `2026 · Dnes`, `2026 · Včera`, or `2026`.
  static String formatYearWithRelative(DateTime date, DateTime today) {
    final normalizedDate = dateOnly(date);
    final normalizedToday = dateOnly(today);
    final yesterday = DateTime(
      normalizedToday.year,
      normalizedToday.month,
      normalizedToday.day - 1,
    );

    if (isSameDay(normalizedDate, normalizedToday)) {
      return '${normalizedDate.year} · Dnes';
    }
    if (isSameDay(normalizedDate, yesterday)) {
      return '${normalizedDate.year} · Včera';
    }
    return '${normalizedDate.year}';
  }

  /// Formats e.g. `Říjen 2026`.
  static String formatMonthYear(DateTime date) =>
      '${_monthsNominative[date.month - 1]} ${date.year}';

  /// Formats an inclusive range, repeating the month or year when it changes.
  static String formatDateRange(DateTime start, DateTime end) {
    final endLabel =
        '${end.day}. ${_monthsGenitive[end.month - 1]} ${end.year}';
    if (start.year == end.year && start.month == end.month) {
      return '${start.day}. – $endLabel';
    }

    final startLabel = '${start.day}. ${_monthsGenitive[start.month - 1]}';
    final startYear = start.year == end.year ? '' : ' ${start.year}';
    return '$startLabel$startYear – $endLabel';
  }

  /// Formats e.g. `Dnes · 29. 10.`.
  static String formatTodayShort(DateTime today) =>
      'Dnes · ${today.day}. ${today.month}.';

  /// Formats e.g. `Zobrazit 28. října`.
  static String formatViewDateCta(DateTime date) =>
      'Zobrazit ${date.day}. ${_monthsGenitive[date.month - 1]}';

  /// Formats [date] as `YYYY-MM-DD`.
  static String formatDateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

/// Reusable diary header with optional [title], day-switcher arrows,
/// a calendar modal trigger, and a ">>|" jump-to-today button.
class DiaryDateHeader extends StatelessWidget {
  final String? title;
  final DateTime selectedDate;
  final DateTime today;
  final VoidCallback onPreviousDay;
  final VoidCallback onNextDay;
  final VoidCallback onBackToToday;
  final VoidCallback onOpenCalendar;

  const DiaryDateHeader({
    super.key,
    this.title,
    required this.selectedDate,
    required this.today,
    required this.onPreviousDay,
    required this.onNextDay,
    required this.onBackToToday,
    required this.onOpenCalendar,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedSelected = DiaryDateUtils.dateOnly(selectedDate);
    final normalizedToday = DiaryDateUtils.dateOnly(today);
    final isToday = !normalizedSelected.isBefore(normalizedToday);
    final showYear = normalizedSelected.year != normalizedToday.year;
    final dateRowHeight = MediaQuery.textScalerOf(context).scale(29.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final useBalancedSides = constraints.maxWidth >= 340;
        final prevButton = _CircleNavButton(
          buttonKey: const ValueKey('diary_prev_day_button'),
          icon: Icons.chevron_left,
          tooltip: 'Předchozí den',
          onTap: onPreviousDay,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null && title!.isNotEmpty) ...[
              Text(title!, style: AppTextStyles.screenTitle),
              const SizedBox(height: AppSpacing.sectionGap),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (useBalancedSides)
                    SizedBox(
                      width: 90,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: prevButton,
                      ),
                    )
                  else
                    prevButton,
                  const SizedBox(width: AppSpacing.smallGap),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          button: true,
                          label: 'Kalendář',
                          child: InkWell(
                            key: const ValueKey('diary_calendar_button'),
                            onTap: onOpenCalendar,
                            borderRadius: BorderRadius.circular(AppRadii.chip),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: SizedBox(
                                height: dateRowHeight,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.calendar_month_outlined,
                                          size: 20,
                                          color: AppColors.green,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          DiaryDateUtils.formatWeekdayDayMonth(
                                            normalizedSelected,
                                          ),
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.darkGreen,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        const Icon(
                                          Icons.keyboard_arrow_down,
                                          size: 21,
                                          color: AppColors.darkGreen,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (showYear) ...[
                          const SizedBox(height: 1),
                          Text(
                            '${normalizedSelected.year}',
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.summaryMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.smallGap),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CircleNavButton(
                        buttonKey: const ValueKey('diary_next_day_button'),
                        icon: Icons.chevron_right,
                        tooltip: 'Následující den',
                        onTap: isToday ? null : onNextDay,
                      ),
                      const SizedBox(width: 6),
                      _JumpToTodayButton(
                        buttonKey: const ValueKey('diary_back_to_today_button'),
                        tooltip: 'Zpět na dnešek',
                        onTap: isToday ? null : onBackToToday,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Opens [DiaryDatePickerDialog] and returns the confirmed [DateTime], or `null`
/// if the user dismissed the dialog.
Future<DateTime?> showDiaryDatePickerDialog({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime today,
  Future<Set<String>> Function(int year, int month)? loadDatesWithEntries,
}) {
  return showDialog<DateTime>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (_) => DiaryDatePickerDialog(
      initialDate: initialDate,
      today: today,
      loadDatesWithEntries: loadDatesWithEntries,
    ),
  );
}

/// Centered modal calendar dialog matching the "Vybrat den" mockup.
///
/// Prevents selecting or navigating into dates after [today] and optionally
/// renders entry-indicator dots under dates returned by [loadDatesWithEntries].
class DiaryDatePickerDialog extends StatefulWidget {
  final DateTime initialDate;
  final DateTime today;
  final Future<Set<String>> Function(int year, int month)? loadDatesWithEntries;

  const DiaryDatePickerDialog({
    super.key,
    required this.initialDate,
    required this.today,
    this.loadDatesWithEntries,
  });

  @override
  State<DiaryDatePickerDialog> createState() => _DiaryDatePickerDialogState();
}

class _DiaryDatePickerDialogState extends State<DiaryDatePickerDialog> {
  late DateTime _today;
  late DateTime _pendingDate;
  late DateTime _displayedMonth;
  Set<String> _datesWithEntries = const {};
  int _monthLoadToken = 0;

  @override
  void initState() {
    super.initState();
    _today = DiaryDateUtils.dateOnly(widget.today);
    final initial = DiaryDateUtils.dateOnly(widget.initialDate);
    _pendingDate = initial.isAfter(_today) ? _today : initial;
    _displayedMonth = DateTime(_pendingDate.year, _pendingDate.month, 1);
    _fetchMonthIndicators();
  }

  Future<void> _fetchMonthIndicators() async {
    final loader = widget.loadDatesWithEntries;
    if (loader == null) return;
    final token = ++_monthLoadToken;
    try {
      final dates = await loader(_displayedMonth.year, _displayedMonth.month);
      if (!mounted || token != _monthLoadToken) return;
      setState(() {
        _datesWithEntries = dates;
      });
    } catch (_) {
      // Indicator dots are non-critical; ignore isolated lookup failures.
    }
  }

  bool get _canGoNextMonth =>
      _displayedMonth.year < _today.year ||
      (_displayedMonth.year == _today.year &&
          _displayedMonth.month < _today.month);

  void _previousMonth() {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month - 1,
        1,
      );
      _datesWithEntries = const {};
    });
    _fetchMonthIndicators();
  }

  void _nextMonth() {
    if (!_canGoNextMonth) return;
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + 1,
        1,
      );
      _datesWithEntries = const {};
    });
    _fetchMonthIndicators();
  }

  void _jumpSelectionToToday() {
    final monthChanged =
        _displayedMonth.year != _today.year ||
        _displayedMonth.month != _today.month;
    setState(() {
      _pendingDate = _today;
      if (monthChanged) {
        _displayedMonth = DateTime(_today.year, _today.month, 1);
        _datesWithEntries = const {};
      }
    });
    if (monthChanged) {
      _fetchMonthIndicators();
    }
  }

  static const int _calendarWeekCount = 6;
  static const int _calendarCellCount = _calendarWeekCount * 7;

  List<DateTime> _buildCalendarGridDays() {
    final firstDayOfMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1);
    final leadingDays = firstDayOfMonth.weekday - 1; // 0 (Mon) .. 6 (Sun)

    return List<DateTime>.generate(
      _calendarCellCount,
      (index) => DateTime(
        _displayedMonth.year,
        _displayedMonth.month,
        1 - leadingDays + index,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = _buildCalendarGridDays();
    final weekCount = days.length ~/ 7;

    return Dialog(
      backgroundColor: AppColors.background,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.dialog),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Modal title + close button.
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Vybrat den',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ),
                  _CircleNavButton(
                    buttonKey: const ValueKey('calendar_close_button'),
                    icon: Icons.close,
                    tooltip: 'Zavřít',
                    iconColor: AppColors.darkGreen,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sectionGap),

              // Month switcher.
              Row(
                children: [
                  _CircleNavButton(
                    buttonKey: const ValueKey('calendar_prev_month_button'),
                    icon: Icons.chevron_left,
                    tooltip: 'Předchozí měsíc',
                    onTap: _previousMonth,
                  ),
                  const SizedBox(width: AppSpacing.smallGap),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          DiaryDateUtils.formatMonthYear(_displayedMonth),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.smallGap),
                  _CircleNavButton(
                    buttonKey: const ValueKey('calendar_next_month_button'),
                    icon: Icons.chevron_right,
                    tooltip: 'Následující měsíc',
                    onTap: _canGoNextMonth ? _nextMonth : null,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sectionGap),

              // Weekday column headers (Po..Ne).
              Row(
                children: [
                  for (final label in DiaryDateUtils.shortWeekdays)
                    Expanded(
                      child: Center(
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.smallGap),

              // Day grid rows.
              for (int week = 0; week < weekCount; week++) ...[
                if (week > 0) const SizedBox(height: 4),
                Row(
                  children: [
                    for (int col = 0; col < 7; col++)
                      Expanded(
                        child: _buildDayCell(days[week * 7 + col]),
                      ),
                  ],
                ),
              ],

              const SizedBox(height: AppSpacing.itemGap),

              // Today indicator & quick jump.
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  key: const ValueKey('calendar_today_shortcut'),
                  onTap: _jumpSelectionToToday,
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Text(
                      DiaryDateUtils.formatTodayShort(_today),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.green,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),

              // Primary confirmation button.
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const ValueKey('calendar_confirm_button'),
                  onPressed: () => Navigator.of(context).pop(_pendingDate),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(50),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.button),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      DiaryDateUtils.formatViewDateCta(_pendingDate),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDayCell(DateTime cellDate) {
    final isInMonth = cellDate.month == _displayedMonth.month &&
        cellDate.year == _displayedMonth.year;
    final isFuture = cellDate.isAfter(_today);
    final isSelectable = isInMonth && !isFuture;
    final isSelected = DiaryDateUtils.isSameDay(cellDate, _pendingDate);
    final isTodayCell = DiaryDateUtils.isSameDay(cellDate, _today);
    final dateKey = DiaryDateUtils.formatDateKey(cellDate);
    final hasEntry = isInMonth && _datesWithEntries.contains(dateKey);

    Color textColor;
    if (isSelected) {
      textColor = AppColors.white;
    } else if (!isInMonth || isFuture) {
      textColor = AppColors.hint.withValues(alpha: isInMonth ? 0.55 : 0.7);
    } else {
      textColor = AppColors.darkGreen;
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 40, maxHeight: 40),
        child: AspectRatio(
          aspectRatio: 1,
          child: InkWell(
            key: isInMonth ? ValueKey('calendar_day_${cellDate.day}') : null,
            onTap: isSelectable
                ? () {
                    setState(() {
                      _pendingDate = cellDate;
                    });
                  }
                : null,
            customBorder: const CircleBorder(),
            child: Container(
              decoration: BoxDecoration(
                color: isSelected ? AppColors.green : Colors.transparent,
                shape: BoxShape.circle,
                border: !isSelected && isTodayCell
                    ? Border.all(color: AppColors.green, width: 1.5)
                    : null,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${cellDate.day}',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isSelected || isTodayCell
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: textColor,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                  if (hasEntry)
                    Positioned(
                      bottom: 4,
                      child: Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected ? AppColors.white : AppColors.green,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleNavButton extends StatelessWidget {
  final Key? buttonKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color iconColor;

  const _CircleNavButton({
    this.buttonKey,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor = AppColors.green,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;

    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Material(
        color: enabled
            ? AppColors.lightGreen
            : AppColors.lightGreen.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(
              icon,
              size: 24,
              color: enabled ? iconColor : AppColors.hint.withValues(alpha: 0.6),
            ),
          ),
        ),
      ),
    );
  }
}

class _JumpToTodayButton extends StatelessWidget {
  final Key? buttonKey;
  final String tooltip;
  final VoidCallback? onTap;

  const _JumpToTodayButton({
    this.buttonKey,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = enabled
        ? AppColors.green
        : AppColors.hint.withValues(alpha: 0.55);

    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: Material(
          color: Colors.transparent,
          shape: CircleBorder(
            side: BorderSide(color: color, width: 1.0),
          ),
          child: InkWell(
            key: buttonKey,
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 42,
              height: 42,
              child: Center(
                child: CustomPaint(
                  size: const Size(20, 20),
                  painter: _JumpToTodayIconPainter(color: color),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _JumpToTodayIconPainter extends CustomPainter {
  final Color color;

  const _JumpToTodayIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final sx = size.width / 24.0;
    final sy = size.height / 24.0;

    final path = Path()
      ..moveTo(4 * sx, 6 * sy)
      ..lineTo(10 * sx, 12 * sy)
      ..lineTo(4 * sx, 18 * sy)
      ..moveTo(11 * sx, 6 * sy)
      ..lineTo(17 * sx, 12 * sy)
      ..lineTo(11 * sx, 18 * sy)
      ..moveTo(20 * sx, 6 * sy)
      ..lineTo(20 * sx, 18 * sy);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _JumpToTodayIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
