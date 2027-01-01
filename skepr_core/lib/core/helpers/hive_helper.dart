import "package:flutter/foundation.dart";
import "package:hive_ce_flutter/hive_ce_flutter.dart";
import "package:path_provider/path_provider.dart";

class HiveHelper {
  static const String _syncBoxName = "sync_metadata";
  static const String _syncSuffix = "_last_sync";

  static final Map<String, dynamic> _memoryIdMaps = {};

  static Future<void> init({
    required List<String> boxes,
    void Function()? registerAdapters,
  }) async {
    if (kIsWeb) {
      await Hive.initFlutter();
    } else {
      final dir = await getApplicationSupportDirectory();
      await Hive.initFlutter(dir.path);
    }

    registerAdapters?.call();
    await _openAllBoxes(boxes);
  }

  static Future<void> _openAllBoxes(List<String> boxes) async {
    final allBoxes = {_syncBoxName, ...boxes};
    await Future.wait(allBoxes.map(openBoxSafely));
  }

  static Future<void> openBoxSafely(String boxName) async {
    try {
      await Hive.openBox(boxName);
    } catch (e) {
      debugPrint("Error opening Hive box $boxName: $e. Re-creating box...");
      try {
        await Hive.deleteBoxFromDisk(boxName);
        await Hive.openBox(boxName);
      } catch (fatalError) {
        debugPrint("Fatal error creating Hive box $boxName: $fatalError");
        rethrow;
      }
    }
  }

  static Box getBox(String boxName) => Hive.box(boxName);

  static bool isOpen(String boxName) => Hive.isBoxOpen(boxName);

  // فتح صندوق مؤجل عند الحاجة، بالتوازي مع غيره.
  static Future<void> openBoxes(List<String> boxes) =>
      Future.wait(boxes.map(openBoxSafely));

  static Future<void> ensureOpen(String boxName) async {
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely(boxName);
  }

  /// ينفّذ العملية فورًا لو الصندوق مفتوح، ويفتحه الأول بس لو مقفول.
  static Future<void> _withBox(
    String boxName,
    Future<void> Function(Box box) action,
  ) {
    if (Hive.isBoxOpen(boxName)) return action(Hive.box(boxName));
    return openBoxSafely(boxName).then((_) => action(Hive.box(boxName)));
  }

  static Future<void> clear({required List<String> boxes}) async {
    _memoryIdMaps.clear();
    for (var boxName in [_syncBoxName, ...boxes]) {
      if (Hive.isBoxOpen(boxName)) {
        await Hive.box(boxName).clear();
      }
    }
  }

  static Map<K, T> getIdMap<K, T>(
    String boxName, {
    required K Function(T item) keySelector,
    bool forceRefresh = false,
  }) {
    if (!forceRefresh && _memoryIdMaps.containsKey(boxName)) {
      return _memoryIdMaps[boxName] as Map<K, T>;
    }

    final items = getListData<T>(boxName);
    final map = <K, T>{for (final item in items) keySelector(item): item};

    _memoryIdMaps[boxName] = map;
    return map;
  }

  static void invalidateIdMap([String? boxName]) {
    if (boxName != null) {
      _memoryIdMaps.remove(boxName);
    } else {
      _memoryIdMaps.clear();
    }
  }

  static bool isListEmpty(String boxName) =>
      !Hive.isBoxOpen(boxName) || Hive.box(boxName).isEmpty;

  static Future<void> saveListData<T>(String boxName, List<T> data) {
    return _withBox(boxName, (box) async {
      await box.clear();
      if (data.isNotEmpty) await box.addAll(data);
      _memoryIdMaps.remove(boxName);
    });
  }

  static List<T> getListData<T>(String boxName) {
    if (!Hive.isBoxOpen(boxName)) return [];
    final box = Hive.box(boxName);
    if (box.isEmpty) return [];

    final result = <T>[];
    for (final value in box.values) {
      if (value is List) {
        result.addAll(value.whereType<T>());
      } else if (value is T) {
        result.add(value);
      }
    }
    return result;
  }

  static List<T> getListDataByKey<T>(String boxName, String key) {
    if (!Hive.isBoxOpen(boxName)) return [];
    final box = Hive.box(boxName);
    final data = box.get(key);
    if (data == null) return [];
    return List<T>.from(data);
  }

  static Future<void> saveListDataByKey<T>(
    String boxName,
    String key,
    List<T> data,
  ) {
    return _withBox(boxName, (box) async {
      await box.put(key, data);
      _memoryIdMaps.remove(boxName);
    });
  }

  @visibleForTesting
  static Future<void> Function(String boxName, Object? data, String? key)?
  debugSaveData;

  static Future<void> saveData<T>(String boxName, T data, {String? key}) {
    final override = debugSaveData;
    if (override != null) return override(boxName, data, key);
    return _withBox(boxName, (box) async {
      await box.put(key ?? 0, data);
      _memoryIdMaps.remove(boxName);
    });
  }

  static T? getData<T>(String boxName, {String? key}) {
    if (!Hive.isBoxOpen(boxName)) return null;
    final box = Hive.box(boxName);
    final data = box.get(key ?? 0);
    if (data == null) return null;
    return data as T;
  }

  static T? getTDataByKey<T>(String boxName, [dynamic key]) {
    if (!Hive.isBoxOpen(boxName)) return null;
    final box = Hive.box(boxName);
    final data = box.get(key ?? 0);
    if (data == null) return null;
    return data as T;
  }

  static Future<void> saveTDataByKey<T>(T data, String boxName, [dynamic key]) {
    return _withBox(boxName, (box) async {
      await box.put(key ?? 0, data);
      _memoryIdMaps.remove(boxName);
    });
  }

  static Future<void> saveLastSyncTime(String tableName, String isoTimestamp) {
    return _withBox(_syncBoxName, (box) async {
      await box.put("$tableName$_syncSuffix", isoTimestamp);
    });
  }

  static Future<void> deleteData(String boxName, {String? key}) {
    return _withBox(boxName, (box) async {
      await box.delete(key ?? 0);
      _memoryIdMaps.remove(boxName);
    });
  }

  static Future<void> deleteTDataByKey<T>(String boxName, [dynamic key]) {
    return _withBox(boxName, (box) async {
      await box.delete(key ?? 0);
      _memoryIdMaps.remove(boxName);
    });
  }

  static Future<void> deleteListDataByKey(String boxName, String key) {
    return _withBox(boxName, (box) async {
      await box.delete(key);
      _memoryIdMaps.remove(boxName);
    });
  }

  static Future<void> deleteAllData(String boxName) {
    return _withBox(boxName, (box) async {
      await box.clear();
      _memoryIdMaps.remove(boxName);
    });
  }

  static String? getLastSyncTime(String tableName) {
    if (!Hive.isBoxOpen(_syncBoxName)) return null;
    final box = Hive.box(_syncBoxName);
    return box.get("$tableName$_syncSuffix") as String?;
  }
}
