import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'item_store.dart';
import 'photo_stamper.dart';
import 'stamp_text.dart';

/// Shows a "Take photo" button, or the details form once a photo is taken.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.device});

  final Device device;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = ItemStore();
  final _quantity = TextEditingController();

  Map<String, String> _items = {};
  Photo? _photo;
  Place? _place;
  String? _locationError;
  String? _item;
  String _unit = units.first;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final items = await _store.load();
    if (!mounted) return;
    setState(() => _items = items);
    final recovered = await widget.device.recoverPhoto();
    if (!mounted) return;
    recovered == null ? await _capture() : _use(recovered);
  }

  Future<void> _capture() async {
    try {
      final photo = await widget.device.takePhoto();
      if (photo != null && mounted) _use(photo);
    } catch (_) {
      _tell('Could not open the camera.');
    }
  }

  void _use(Photo photo) {
    setState(() {
      _photo = photo;
      _item = null;
      _quantity.clear();
    });
    _locate();
  }

  Future<void> _locate() async {
    final photo = _photo;
    setState(() {
      _place = null;
      _locationError = null;
    });
    Place? place;
    String? error;
    try {
      place = await widget.device.locate();
    } on LocationProblem catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not get the location. Try again.';
    }
    // Ignore the result if this photo has since been saved or discarded.
    if (!mounted || !identical(photo, _photo)) return;
    setState(() {
      _place = place;
      _locationError = error;
    });
  }

  Future<void> _addItem() async {
    var typed = '';
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New item'),
        content: TextField(
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Item name'),
          onChanged: (value) => typed = value,
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, typed),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final stored = await _store.put(name, _unit);
    final items = await _store.load();
    if (!mounted) return;
    setState(() {
      _items = items;
      _item = stored;
    });
  }

  Future<bool> _confirm(String question, String action) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  Future<void> _removeItem() async {
    final name = _item!;
    if (!await _confirm('Remove "$name" from the list?', 'Remove')) return;
    await _store.remove(name);
    final items = await _store.load();
    if (!mounted) return;
    setState(() {
      _items = items;
      _item = null;
    });
  }

  Future<void> _discard() async {
    if (!await _confirm('Discard this photo?', 'Discard')) return;
    if (mounted) setState(() => _photo = null);
  }

  Future<void> _save() async {
    final item = _item;
    if (item == null) return _tell('Pick an item.');
    final quantity = _quantity.text.trim();
    if (quantity.isNotEmpty && parseQuantity(quantity) == null) {
      return _tell('Enter the weight as a number, or leave it empty.');
    }
    final photo = _photo!;
    setState(() => _saving = true);
    try {
      final jpeg = await stampPhoto(
        photo.bytes,
        stampLines(
          item: item,
          quantity: quantity,
          unit: _unit,
          takenAt: photo.takenAt,
          place: _place!,
        ),
      );
      final time = DateFormat('yyyyMMdd_HHmmss').format(photo.takenAt);
      final safeName = item.replaceAll(RegExp(r'[/\\:*?"<>|]'), '-');
      await widget.device.saveToGallery(jpeg, '${safeName}_$time');
      await _store.put(item, _unit);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      return _tell('Could not save the photo. Try again.');
    }
    final items = await _store.load();
    if (!mounted) return;
    setState(() {
      _items = items;
      _photo = null;
      _saving = false;
    });
    _tell('Saved: $item');
    await _capture();
  }

  void _tell(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    return PopScope(
      canPop: photo == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _discard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kailasa TVM Camera'),
          actions: [
            if (photo != null)
              IconButton(
                tooltip: 'Discard photo',
                icon: const Icon(Icons.delete_outline),
                onPressed: _saving ? null : _discard,
              ),
          ],
        ),
        body: SafeArea(
          child: photo == null
              ? Center(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Take photo'),
                    onPressed: _capture,
                  ),
                )
              : _details(photo),
        ),
      ),
    );
  }

  Widget _details(Photo photo) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Image.memory(photo.bytes, height: 240, fit: BoxFit.contain),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey('item-$_item-${_items.length}'),
                initialValue: _item,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Item'),
                items: [
                  for (final name in _items.keys)
                    DropdownMenuItem(value: name, child: Text(name)),
                ],
                onChanged: (name) => setState(() {
                  _item = name;
                  _unit = _items[name] ?? _unit;
                }),
              ),
            ),
            IconButton(
              tooltip: 'Add new item',
              icon: const Icon(Icons.add),
              onPressed: _addItem,
            ),
            if (_item != null)
              IconButton(
                tooltip: 'Remove item from list',
                icon: const Icon(Icons.playlist_remove),
                onPressed: _removeItem,
              ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Weight / quantity (optional)',
                ),
              ),
            ),
            const SizedBox(width: 16),
            DropdownButton<String>(
              value: _unit,
              items: [
                for (final unit in units)
                  DropdownMenuItem(value: unit, child: Text(unit)),
              ],
              onChanged: (unit) => setState(() => _unit = unit!),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _locationStatus(),
        const SizedBox(height: 16),
        FilledButton.icon(
          icon: const Icon(Icons.save),
          label: Text(_saving ? 'Saving...' : 'Save'),
          onPressed: _saving || _place == null ? null : _save,
        ),
      ],
    );
  }

  Widget _locationStatus() {
    final place = _place;
    if (_locationError != null) {
      return Row(
        children: [
          Expanded(child: Text(_locationError!)),
          TextButton(onPressed: _locate, child: const Text('Retry')),
        ],
      );
    }
    if (place == null) return const Text('Getting location...');
    return Text(place.address ?? 'Location found (no address)');
  }
}
