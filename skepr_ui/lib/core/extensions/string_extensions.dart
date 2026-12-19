extension FormatDoubleExtension on num? {
  String get format {
    if (this == null) return "0";
    final String formatted = this!.toDouble().toStringAsFixed(2);
    final out = formatted.replaceAll(RegExp(r"\.?0+$"), "");
    return out == "-0" ? "0" : out;
  }
}
