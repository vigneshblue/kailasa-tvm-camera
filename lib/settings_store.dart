import 'package:shared_preferences/shared_preferences.dart';

import 'stamp_text.dart';

/// The choices remembered between photos.
class SettingsStore {
  static const _placeKey = 'place_name';
  static const _positionKey = 'stamp_position';

  /// The location name written on photos, or null if never changed.
  Future<String?> loadPlaceName() async =>
      (await SharedPreferences.getInstance()).getString(_placeKey);

  Future<void> savePlaceName(String name) async {
    await (await SharedPreferences.getInstance()).setString(_placeKey, name);
  }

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
}
