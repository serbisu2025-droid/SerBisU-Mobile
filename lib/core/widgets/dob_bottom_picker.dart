import 'dart:async';

import 'package:bottom_picker/bottom_picker.dart';
import 'package:bottom_picker/resources/arrays.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart'
    show
        BoxDecoration,
        BorderRadius,
        Color,
        Colors,
        EdgeInsets,
        FontWeight,
        MediaQuery,
        Padding,
        Text,
        TextStyle;

/// Primary blue used for the picker button (matches app primary buttons).
const Color _kPickerButtonColor = Color(0xFF003B73);

/// Shows a bottom sheet date picker for date of birth selection using
/// [bottom_picker]. Returns the selected [DateTime] (date only) or null if
/// dismissed without selecting.
///
/// Use for date-of-birth fields only. For bookings and other calendar
/// flows, use [showCleanCalendarDatePicker] from [clean_calendar_date_picker].
///
/// Note: bottom_picker supports [buttonContent], [buttonStyle], [buttonSingleColor],
/// and [buttonWidth]. Its default button width is 100px; we pass full width so
/// the button matches other app buttons.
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
  final screenWidth = MediaQuery.of(context).size.width;

  BottomPicker.date(
    headerBuilder: (context) => Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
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
    buttonSingleColor: _kPickerButtonColor,
    buttonStyle: BoxDecoration(
      color: _kPickerButtonColor,
      borderRadius: BorderRadius.circular(12),
    ),
    buttonWidth: screenWidth - 48,
    buttonPadding: 16,
    buttonContent: const Center(
      child: Text(
        'Select',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),
      ),
    ),
    height: 340,
  ).show(context);

  return completer.future;
}
