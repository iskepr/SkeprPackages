import "package:flutter/foundation.dart";

/// Counts in-flight network requests so the UI can show one shared loading
/// indicator (the app wires [isBusy] to `DynamicIsland.activity`).
abstract final class NetworkActivity {
  static int _pending = 0;
  static final ValueNotifier<bool> _busy = ValueNotifier(false);

  /// True while at least one tracked request is running.
  static ValueListenable<bool> get isBusy => _busy;

  /// Runs [future] as a tracked request and returns its result.
  static Future<T> track<T>(Future<T> future) async {
    _pending++;
    _busy.value = true;
    try {
      return await future;
    } finally {
      _pending--;
      if (_pending == 0) _busy.value = false;
    }
  }
}
