import "package:flutter/material.dart";
import "package:skepr_ui/generated/skepr_localizations.dart";

export "package:lucide_icons_flutter/lucide_icons.dart";

// extensions
export "./core/extensions/extensions.dart";
// services
export "./core/services/vibration_services.dart";
// theme
export "./core/theme/colors.dart";
export "./core/theme/material.dart";
// utils
export "./core/utils/platform_utils.dart";
export "./core/utils/show_message.dart";
// ----------------
export "./generated/skepr_localizations.dart";
// widgets
export "./widgets/custom_list_tile.dart";
export "./widgets/dynamic_island.dart";
export "./widgets/inputs/input.dart";
export "./widgets/section/section.dart";
export "./widgets/show_dialog.dart";
export "./widgets/text_icon.dart";
export "widgets/date_time_picker.dart";
export "widgets/markdown/markdown.dart";

// constants
const String kSkeprWebsite = "https://skepr.me";

SkeprLocalizations get l10n => SkeprMaterial.l10n;

class SkeprMaterial {
  static BuildContext? Function()? _contextGetter;
  static UserData Function()? _userInfoProvider;
  static String Function()? _appVersionProvider;
  static void Function(String screenName, [String? hostRouteName])?
  onScreenTracked;

  static void setup({
    required BuildContext? Function() getContext,
    UserData Function()? userInfoProvider,
    String Function()? appVersionProvider,
    void Function(String screenName, [String? hostRouteName])? onScreenTracked,
  }) {
    _contextGetter = getContext;
    _userInfoProvider = userInfoProvider;
    _appVersionProvider = appVersionProvider;
    SkeprMaterial.onScreenTracked = onScreenTracked;
  }

  static BuildContext? get currentContext {
    try {
      return _contextGetter?.call() ?? messengerKey.currentContext;
    } catch (_) {
      return messengerKey.currentContext;
    }
  }

  static NavigatorState? get navigator {
    final context = currentContext;
    return context == null ? null : Navigator.maybeOf(context);
  }

  static GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static TextDirection get textDirection {
    final context = currentContext;
    return context == null ? TextDirection.rtl : Directionality.of(context);
  }

  static bool get isRTL => textDirection == TextDirection.rtl;

  static SkeprLocalizations get l10n => SkeprLocalizations.of(currentContext!)!;
  static bool get isArabic =>
      Localizations.localeOf(currentContext!).languageCode == "ar";

  static UserData? get currentUser => _userInfoProvider?.call();
  static String get appVersion => _appVersionProvider?.call() ?? "1.0.0";
}

class UserData {
  final int? id;
  final String name;
  final String email;
  final String type;

  const UserData({
    this.id,
    required this.name,
    required this.email,
    required this.type,
  });
}
