import "dart:async";

import "package:flutter/material.dart";

enum MessageType { info, success, warning, error }

/// A notice rendered by [DynamicIsland], or by the fallback overlay on pages
/// without one.
@immutable
class IslandNotice {
  const IslandNotice({required this.message, required this.type, this.icon});

  final String message;
  final MessageType type;
  final IconData? icon;
}

/// The notice every island currently listens to.
final ValueNotifier<IslandNotice?> islandNotice = ValueNotifier(null);

IslandNotice? _transientNotice;
IslandNotice? _persistentNotice;
Timer? _debounceTimer;
Timer? _hideTimer;

void _publish() {
  islandNotice.value = _transientNotice ?? _persistentNotice;
}

void showMessage(
  String msg, {
  MessageType? type,
  @Deprecated("Use `type: MessageType.xxx` instead. Will be removed.")
  bool? isError,
  bool isPersistent = false,
  IconData? icon,
}) {
  final resolved =
      type ??
      (isError == true
          ? MessageType.error
          : isError == false
          ? MessageType.success
          : MessageType.info);

  debugPrint("${resolved.name}: $msg ${DateTime.now()}");
  _debounceTimer?.cancel();

  _debounceTimer = Timer(const Duration(milliseconds: 50), () {
    _hideTimer?.cancel();
    _transientNotice = IslandNotice(message: msg, type: resolved, icon: icon);
    _publish();
    if (isPersistent) return;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      _transientNotice = null;
      _publish();
    });
  });
}

/// Sets a persistent status (for example the offline connection state) that
/// stays visible until cleared or replaced. Transient messages temporarily
/// cover it, then it returns.
void setIslandStatus(
  String? message, {
  MessageType type = MessageType.error,
  IconData? icon,
}) {
  _persistentNotice = message == null
      ? null
      : IslandNotice(message: message, type: type, icon: icon);
  _publish();
}

void hideMessage() {
  _debounceTimer?.cancel();
  _hideTimer?.cancel();
  _transientNotice = null;
  _persistentNotice = null;
  _publish();
}
