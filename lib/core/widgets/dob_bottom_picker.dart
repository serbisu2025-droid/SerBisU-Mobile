import 'dart:async';
import 'package:bottom_picker/bottom_picker.dart';
import 'package:bottom_picker/resources/arrays.dart';
import 'package:flutter/cupertino.dart';

/// Shows a bottom sheet date picker for date of birth selection using
/// [bottom_picker]. Returns the selected [DateTime] (date only) or null if
/// dismissed without selecting.
///
/// Use for date-of-birth fields only. For bookings and other calendar
/// flows, use [showCleanCalendarDatePicker] from [clean_calendar_date_picker].
Future<DateTime?> showDateOfBirthPicker(
  BuildContext context, {
  required DateTime initialDate,
  DateTime? minDate,
  DateTime? maxDate,
  String title = 'Date of Birth',
}) {
  final now = DateTime.now();
  final min = minDate ?? DateTime(now.year - 120, 1, 1);
  final max = maxDate ?? DateTime(now.year, now.month, now.day);

  final completer = Completer<DateTime?>();

  BottomPicker.date(
    headerBuilder: (context) => Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
    ),
    initialDateTime: initialDate.isBefore(min)
        ? min
        : (initialDate.isAfter(max) ? max : initialDate),
    minDateTime: min,
    maxDateTime: max,
    dateOrder: DatePickerDateOrder.ymd,
    onSubmit: (date) {
      if (!completer.isCompleted) {
        completer.complete(date is DateTime ? date : null);
      }
    },
    onDismiss: (_) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    },
    bottomPickerTheme: BottomPickerTheme.blue,
  ).show(context);

  return completer.future;
}
