import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:scrollable_clean_calendar/controllers/clean_calendar_controller.dart';
import 'package:scrollable_clean_calendar/scrollable_clean_calendar.dart';
import 'package:scrollable_clean_calendar/utils/enums.dart';

/// Shows a bottom sheet with [ScrollableCleanCalendar] for single-date selection.
/// Returns the selected [DateTime] (date only) or null if dismissed.
///
/// Use for bookings and other calendar flows. For date-of-birth selection,
/// use [showDateOfBirthPicker] from [dob_bottom_picker].
Future<DateTime?> showCleanCalendarDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  DateTime? minDate,
  DateTime? maxDate,
  String? title,
}) {
  final now = DateTime.now();
  final min = minDate ?? DateTime(now.year - 120, 1, 1);
  final max = maxDate ?? DateTime(now.year + 10, 12, 31);

  DateTime? selected;

  final controller = CleanCalendarController(
    minDate: min,
    maxDate: max,
    rangeMode: false,
    initialDateSelected: initialDate,
    initialFocusDate: initialDate, // scroll to this month when opened
    onDayTapped: (date) {
      selected = DateTime(date.year, date.month, date.day);
      Navigator.of(context).pop(selected);
    },
    weekdayStart: DateTime.monday,
  );

  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
            ),
          ],
          Flexible(
            child: ScrollableCleanCalendar(
              calendarController: controller,
              layout: Layout.BEAUTY,
              daySelectedBackgroundColor: const Color(0xFF003B73),
              dayBackgroundColor: Colors.white,
              dayRadius: 8,
              monthTextStyle: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF003B73),
              ),
              weekdayTextStyle: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
              dayTextStyle: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
