import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'stamp_text.dart';

/// The previously entered items, each with the unit last used for it.
class ItemStore {
  static const _key = 'items';
  static const _placeKey = 'place_name';
  static const _positionKey = 'stamp_position';

  Future<StampPosition> loadPosition() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_positionKey);
    return StampPosition.values.asNameMap()[name] ?? StampPosition.bottomLeft;
  }

  Future<void> savePosition(StampPosition position) async {
    await (await SharedPreferences.getInstance()).setString(
      _positionKey,
      position.name,
    );
  }

  /// The location name written on photos, or null if never changed.
  Future<String?> loadPlaceName() async =>
      (await SharedPreferences.getInstance()).getString(_placeKey);

  Future<void> savePlaceName(String name) async {
    await (await SharedPreferences.getInstance()).setString(_placeKey, name);
  }

  Future<Map<String, String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(_key) ?? '{}') as Map;
    final names = saved.keys.cast<String>().toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return {for (final name in names) name: saved[name] as String};
  }

  /// Adds [name] or updates its unit. Returns the name as stored, so that
  /// "rice" and "Rice" stay one item.
  Future<String> put(String name, String unit) async {
    final items = await load();
    final trimmed = name.trim();
    final stored = items.keys.firstWhere(
      (n) => n.toLowerCase() == trimmed.toLowerCase(),
      orElse: () => trimmed,
    );
    items[stored] = unit;
    await _save(items);
    return stored;
  }

  Future<void> remove(String name) async {
    await _save((await load())..remove(name));
  }

  Future<void> _save(Map<String, String> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(items));
  }
}
