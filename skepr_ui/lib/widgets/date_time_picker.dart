import "package:flutter/cupertino.dart";
import "package:flutter/material.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:skepr_ui/skepr_ui.dart";

class PickerWrapper extends StatelessWidget {
  const PickerWrapper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final appLocale = Localizations.localeOf(context);
    final pickerLocale = appLocale.languageCode == "ar"
        ? const Locale("ar", "UA")
        : appLocale;
    final bodyStyle = Theme.of(context).textTheme.bodyMedium;

    final pickerStyle = TextStyle(
      fontFamily: bodyStyle?.fontFamily,
      fontSize: kLargeFont,
      color: bodyStyle?.color ?? context.text,
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: CupertinoTheme(
        data: CupertinoTheme.of(context).copyWith(
          textTheme: CupertinoTextThemeData(
            dateTimePickerTextStyle: pickerStyle,
            pickerTextStyle: pickerStyle,
          ),
        ),
        child: Localizations(
          locale: pickerLocale,
          delegates: const [
            DefaultCupertinoLocalizations.delegate,
            DefaultWidgetsLocalizations.delegate,
            DefaultMaterialLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          child: SizedBox(height: 200, child: child),
        ),
      ),
    );
  }
}

void showDatePickerDialog({
  required String title,
  required DateTime initialDate,
  DateTime? minimumDate,
  DateTime? maximumDate,
  required ValueChanged<DateTime> onConfirm,
}) {
  var selected = initialDate;
  showCustomDialog(
    title: title,
    onConfirm: () => onConfirm(selected),
    child: PickerWrapper(
      child: CupertinoDatePicker(
        mode: CupertinoDatePickerMode.date,
        initialDateTime: initialDate,
        minimumDate: minimumDate,
        maximumDate: maximumDate,
        onDateTimeChanged: (date) => selected = date,
      ),
    ),
  );
}

void showTimePickerDialog({
  required String title,
  required TimeOfDay initialTime,
  required ValueChanged<TimeOfDay> onConfirm,
}) {
  final now = DateTime.now();
  var selected = initialTime;

  showCustomDialog(
    title: title,
    onConfirm: () => onConfirm(selected),
    child: PickerWrapper(
      child: CupertinoDatePicker(
        mode: CupertinoDatePickerMode.time,
        use24hFormat: false,
        initialDateTime: DateTime(
          now.year,
          now.month,
          now.day,
          initialTime.hour,
          initialTime.minute,
        ),
        onDateTimeChanged: (date) {
          selected = TimeOfDay(hour: date.hour, minute: date.minute);
        },
      ),
    ),
  );
}

void showDurationPickerDialog({
  required String title,
  required int initialMinutes,
  int minMinutes = 15,
  int maxMinutes = 360,
  required ValueChanged<int> onConfirm,
}) {
  var selected = initialMinutes.clamp(minMinutes, maxMinutes);

  showCustomDialog(
    title: title,
    onConfirm: () => onConfirm(selected),
    child: PickerWrapper(
      child: CupertinoTimerPicker(
        mode: CupertinoTimerPickerMode.hm,
        initialTimerDuration: Duration(minutes: selected),
        onTimerDurationChanged: (duration) {
          selected = duration.inMinutes.clamp(minMinutes, maxMinutes);
        },
      ),
    ),
  );
}
