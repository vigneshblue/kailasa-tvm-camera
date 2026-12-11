import 'package:flutter_test/flutter_test.dart';
import 'package:kailasa_tvm_camera/item_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('keeps items sorted, without duplicates, with the last unit', () async {
    final store = ItemStore();
    await store.put('Toor dal', 'kg');
    await store.put('Rice', 'kg');
    expect(await store.put(' rice ', 'g'), 'Rice');

    expect((await store.load()).keys, ['Rice', 'Toor dal']);
    expect((await store.load())['Rice'], 'g');

    await store.remove('Rice');
    expect((await store.load()).keys, ['Toor dal']);
  });
}
