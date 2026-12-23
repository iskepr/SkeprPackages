import "package:flutter/material.dart";
import "package:intl/intl.dart" hide TextDirection;

export "date_time.dart";
export "string_extensions.dart";

extension StringExtension on String {
  /// Drops the Arabic definite article only when the word starts with it.
  String get removeEl => startsWith("ال") ? substring(2) : this;

  /// Adds the Arabic definite article unless the word already has it.
  String addEl(String lang) {
    if (lang != "ar" || startsWith("ال")) return this;
    return "ال$this";
  }
}

extension DirectionalityExtension on BuildContext {
  TextDirection get reverseDirection =>
      Directionality.of(this) == TextDirection.rtl
      ? TextDirection.ltr
      : TextDirection.rtl;
}

extension TimeExtension on String {
  /// Stored weekday 1 (Sunday) .. 7 (Saturday); Arabic-Indic digits accepted.
  int? get weekDayNumber {
    const arabic = "٠١٢٣٤٥٦٧٨٩";
    final ascii = trim().split("").map((c) {
      final i = arabic.indexOf(c);
      return i < 0 ? c : "$i";
    }).join();
    return int.tryParse(ascii);
  }

  String get weekDayName {
    final index = weekDayNumber;
    if (index == null || index < 1 || index > 7) return "";
    return DateFormat.EEEE().format(
      DateTime(2024, 1, (index == 1) ? 7 : index - 1),
    );
  }

  DateTime timeFromHours([DateTime? date]) {
    if (isEmpty || this == "null") {
      return DateTime(2024, 1, 1);
    }

    final time = split(":");
    if (time.length < 2) return DateTime(2024, 1, 1);

    final hour = int.tryParse(time[0]) ?? 0;
    final minute = int.tryParse(time[1]) ?? 0;

    final targetDate = date ?? DateTime.now();
    return targetDate.copyWith(hour: hour, minute: minute);
  }
}

extension NavigationHelpers on BuildContext {
  Future<void> close<T>([T? result]) async {
    if (!mounted) return;

    final navigator = Navigator.maybeOf(this);
    if (navigator != null && navigator.canPop()) {
      await navigator.maybePop(result);
    }
  }
}

extension FormateNames on String {
  String userName({int length = 2}) {
    final parts = trim()
        .split(RegExp(r"\s+"))
        .where((p) => p.isNotEmpty)
        .toList();
    final finalLength = parts.length <= length ? parts.length : length;
    final List<String> names = [];
    for (var i = 0; i < finalLength; i++) {
      names.add(parts[i]);
    }
    return names.join(" ");
  }
}

extension BytsToString on int {
  String get formatBytes {
    if (this <= 0) return "0 B";
    const units = ["B", "KB", "MB", "GB", "TB", "PB"];
    var value = toDouble();
    var i = 0;

    while (value >= 1024 && i < units.length - 1) {
      value /= 1024;
      i++;
    }

    return "${i == 0 ? value.toInt() : value.toStringAsFixed(1)} ${units[i]}";
  }
}
