import "package:flutter/material.dart";
import "package:intl/intl.dart";
import "package:skepr_ui/skepr_ui.dart";

extension DateTimeFormat on DateTime {
  String timeOnly([bool per = true]) {
    final isArabic = SkeprMaterial.isArabic;
    final e = isUtc ? toLocal() : this;
    final h = e.hour % 12 == 0 ? 12 : e.hour % 12;
    final p = e.hour >= 12 ? (isArabic ? "م" : "PM") : (isArabic ? "ص" : "AM");
    return "$h:${e.minute.toString().padLeft(2, "0")}${per ? " $p" : ""}";
  }

  String get timeOnlyP => timeOnly();

  String get dateOnlyy {
    final e = isUtc ? toLocal() : this;
    final now = DateTime.now();
    final String yearSuffix = now.year == e.year
        ? ""
        : "/${e.year.toString().substring(2)}";
    return "${e.day}/${e.month}$yearSuffix";
  }

  String get dateOnly {
    final e = isUtc ? toLocal() : this;
    final now = DateTime.now();
    return DateFormat("d MMMM ${now.year == e.year ? "" : "yy"}").format(e);
  }

  String get fullDateTime => "$dateOnly $timeOnlyP";

  String get smartFormat {
    final e = isUtc ? toLocal() : this;
    final now = DateTime.now();
    if (e.day == now.day && e.month == now.month && e.year == now.year) {
      return timeOnlyP;
    }
    return dateOnly;
  }

  String get fullDate {
    final e = isUtc ? toLocal() : this;
    return "${e.day}/${e.month}/${e.year}";
  }

  String get fullSmartFormat {
    final e = isUtc ? toLocal() : this;
    final now = DateTime.now();
    if (e.day == now.day && e.month == now.month && e.year == now.year) {
      return timeOnlyP;
    }
    return fullDateTime;
  }

  String get timeAgo {
    final date = this;
    final now = DateTime.now();
    var diff = now.difference(date);
    // A future time (clock skew, scheduled item) reads as "now".
    if (diff.isNegative) diff = Duration.zero;

    if (diff.inDays == 0) {
      if (diff.inHours == 0) {
        return diff.inMinutes <= 1 ? "الآن" : "منذ ${diff.inMinutes} دقيقة";
      }
      return "منذ ${diff.inHours} ساعة";
    } else if (diff.inDays < 7) {
      return "منذ ${diff.inDays} يوم";
    }
    return "${date.year}/${date.month}/${date.day}";
  }
}

extension TimeOfDayFormat on TimeOfDay {
  String timeOnly([bool per = true]) =>
      DateTime(0, 1, 1, hour, minute).timeOnly(per);

  String get timeOnlyP => timeOnly();

  DateTime get toDateTime {
    final now = DateTimeHelper.now;
    return DateTime(now.year, now.month, now.day, hour, minute);
  }
}

bool isDifferentLocalDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year != b.year || a.month != b.month || a.day != b.day;
}

extension FormateTimeDuration on Duration {
  // ساعة ودقيقتان
  String get formatDurationText {
    // A span that ran past zero (an exam timer after its end) reads as
    // an elapsed clock, never as a negative count.
    if (isNegative) return Duration.zero.formatDuration;
    if (inMinutes == 0) return l10n.notSpecified;

    final h = inHours;
    final m = inMinutes.remainder(60);

    final hoursStr = l10n.hoursCount(h);
    final minutesStr = l10n.minutesCount(m);

    if (h > 0 && m > 0) return "$hoursStr ${l10n.and} $minutesStr";
    if (h > 0) return hoursStr;
    return minutesStr;
  }

  /// تنسيق المدة: `MM:SS` أو `H:MM:SS`
  String get formatDuration {
    // A timer that ran past zero shows 00:00, never a negative value.
    final d = isNegative ? Duration.zero : this;
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, "0");
    final s = d.inSeconds.remainder(60).toString().padLeft(2, "0");
    return h > 0 ? "$h:$m:$s" : "$m:$s";
  }
}

class DateTimeHelper {
  static DateTime get now => DateTime.now().toUtc();

  static String get nowIso => now.toIso8601String();

  static DateTime afterMinutesIso(int minutes) {
    return now.add(Duration(minutes: minutes));
  }
}
