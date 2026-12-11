import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'history_screen.dart';
import 'item_store.dart';
import 'photo_metadata.dart';
import 'photo_stamper.dart';
import 'photo_view_screen.dart';
import 'stamp_text.dart';

/// Shows a "Take photo" button, or the details form once a photo is taken.
/// Location is read after the photo. Later than this, the user may have moved.
const _maxLocationDelay = Duration(minutes: 2);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.device});

  final Device device;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = ItemStore();
  final _quantity = TextEditingController();
  final _placeName = TextEditingController(text: defaultPlaceName);

  Map<String, String> _items = {};
  Photo? _photo;
  Place? _place;
  String? _locationError;
  String? _item;
  String _unit = units.first;
  bool _saving = false;
  bool _tooLate = false;
  bool _busy = true; // Starting up, or the camera is open.

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _quantity.dispose();
    _placeName.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final items = await _store.load();
    final placeName = await _store.loadPlaceName();
    if (!mounted) return;
    setState(() {
      _items = items;
      _placeName.text = placeName ?? defaultPlaceName;
    });
    Photo? recovered;
    try {
      recovered = await widget.device.recoverPhoto();
    } catch (_) {
      // Nothing to recover.
    }
    if (!mounted) return;
    setState(() => _busy = false);
    recovered == null ? await _capture() : _use(recovered);
  }

  Future<void> _capture() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final photo = await widget.device.takePhoto();
      if (photo != null && mounted) _use(photo);
    } catch (_) {
      _tell('Could not open the camera.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _retake() async {
    setState(() => _photo = null);
    await _capture();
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
      _tooLate =
          photo != null &&
          DateTime.now().difference(photo.takenAt) > _maxLocationDelay;
    });
    if (_tooLate) {
      setState(
        () => _locationError =
            'Too long since the photo was taken. Please take it again.',
      );
      return;
    }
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
    // An item already in the list keeps its own unit.
    final lower = name.trim().toLowerCase();
    final known = _items.keys.where((n) => n.toLowerCase() == lower);
    final stored = known.isNotEmpty
        ? known.first
        : await _store.put(name, _unit);
    final items = await _store.load();
    if (!mounted) return;
    setState(() {
      _items = items;
      _item = stored;
      _unit = items[stored] ?? _unit;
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
      return _tell('Enter the weight as a number, with a dot for decimals.');
    }
    // Read everything now, so later changes cannot affect this save.
    final photo = _photo!;
    final place = _place!;
    final unit = _unit;
    final placeName = _placeName.text.trim();
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final time = DateFormat('yyyyMMdd_HHmmss').format(photo.takenAt);
    final safeName = item.replaceAll(RegExp(r'[/\\:*?"<>|]'), '-');
    final name = '${safeName}_$time';
    final Uint8List jpeg;
    try {
      jpeg = await stampPhoto(
        photo.bytes,
        stampLines(
          item: item,
          quantity: quantity,
          unit: unit,
          placeName: placeName,
          takenAt: photo.takenAt,
          place: place,
        ),
        photoMetadata(photo.takenAt, place),
      );
      await widget.device.saveToGallery(jpeg, name);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      return _tell('Could not save the photo. Try again.');
    }
    // The photo is in the gallery now, so a failure here must not say it isn't.
    var message = 'Saved: $item';
    try {
      await widget.device.keepCopy(jpeg, name);
      await _store.put(item, unit);
      await _store.savePlaceName(placeName);
    } catch (_) {
      message = 'Saved to the gallery, but not to the app\'s own list.';
    }
    final items = await _store.load();
    if (!mounted) return;
    setState(() {
      _items = items;
      _photo = null;
      _saving = false;
    });
    _tell(message);
    await _capture();
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => HistoryScreen(device: widget.device),
      ),
    );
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
            IconButton(
              tooltip: 'Saved photos',
              icon: const Icon(Icons.photo_library_outlined),
              onPressed: _saving ? null : _openHistory,
            ),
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
                    onPressed: _busy ? null : _capture,
                  ),
                )
              : AbsorbPointer(absorbing: _saving, child: _details(photo)),
        ),
      ),
    );
  }

  Widget _details(Photo photo) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (context) =>
                  PhotoViewScreen(image: MemoryImage(photo.bytes)),
            ),
          ),
          child: Image.memory(photo.bytes, height: 240, fit: BoxFit.contain),
        ),
        const Text('Tap the photo to zoom', textAlign: TextAlign.center),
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
        TextField(
          controller: _placeName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Location name'),
          onChanged: _store.savePlaceName,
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
          TextButton(
            onPressed: _tooLate ? _retake : _locate,
            child: Text(_tooLate ? 'Retake' : 'Retry'),
          ),
        ],
      );
    }
    if (place == null) return const Text('Getting location...');
    // Read only: the position always comes from the phone.
    return Text(
      'Lat ${place.latitude.toStringAsFixed(6)}, '
      'Long ${place.longitude.toStringAsFixed(6)}',
    );
  }
}
