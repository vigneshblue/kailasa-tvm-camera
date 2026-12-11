import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'history_screen.dart';
import 'photo_view_screen.dart';
import 'saved_stamp.dart';
import 'settings_store.dart';
import 'stamp_preview.dart';
import 'stamp_text.dart';
import 'theme.dart';

/// Location is read after the photo. Later than this, the user may have moved.
const _maxLocationDelay = Duration(minutes: 2);

/// How far the phone's clock may differ from the location's time.
const _clockTolerance = Duration(minutes: 10);

/// Shows the home tiles, or the details form once a photo is taken.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.device});

  final Device device;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = SettingsStore();
  final _itemDetails = TextEditingController();
  final _placeName = TextEditingController(text: defaultPlaceName);

  StampPosition _position = StampPosition.bottomLeft;
  Photo? _photo;
  Place? _place;
  String? _locationError;
  bool _saving = false;
  bool _clockWrong = false;
  bool _busy = true; // Starting up, or the camera is open.

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _itemDetails.dispose();
    _placeName.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final placeName = await _store.loadPlaceName();
    final position = await _store.loadPosition();
    if (!mounted) return;
    setState(() {
      _placeName.text = placeName ?? defaultPlaceName;
      _position = position;
    });
    Photo? recovered;
    try {
      recovered = await widget.device.recoverPhoto();
    } catch (_) {
      // Nothing to recover.
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (recovered != null) _use(recovered);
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
      _itemDetails.clear();
    });
    _locate();
  }

  Future<void> _locate() async {
    final photo = _photo;
    setState(() {
      _place = null;
      _locationError = null;
      _clockWrong = false;
    });
    // A location read much later may not be where the photo was taken.
    if (photo != null &&
        DateTime.now().difference(photo.takenAt) > _maxLocationDelay) {
      setState(
        () => _locationError =
            'Too long since the photo was taken to add the location.',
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
    final fixTime = place?.fixTime;
    if (fixTime != null &&
        DateTime.now().difference(fixTime).abs() > _clockTolerance) {
      setState(() {
        _clockWrong = true; // The photo's time is wrong, so retake it.
        _locationError =
            'Phone date or time is wrong. Correct it, then retake the photo.';
      });
      return;
    }
    setState(() {
      _place = place;
      _locationError = error;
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

  Future<void> _discard() async {
    if (!await _confirm('Discard this photo?', 'Discard')) return;
    if (mounted) setState(() => _photo = null);
  }

  Future<void> _save() async {
    if (_place == null && _locationError == null) {
      // Still looking for the location.
      if (!await _confirm('Save without location?', 'Save')) return;
      if (!mounted) return;
    }
    if (_clockWrong) return;
    // Read everything now, so later changes cannot affect this save.
    final photo = _photo!;
    final stamp = SavedStamp(
      details: _itemDetails.text.trim(),
      placeName: _placeName.text.trim(),
      takenAt: photo.takenAt,
      position: _position,
      place: _place,
    );
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final name = stamp.fileName;
    final Uint8List jpeg;
    try {
      jpeg = await stamp.draw(widget.device, photo.bytes);
      await widget.device.saveToGallery(jpeg, name);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      return _tell('Could not save the photo. Try again.');
    }
    // The photo is in the gallery now, so a failure here must not say it isn't.
    var message = stamp.details.isEmpty
        ? 'Photo saved'
        : 'Saved: ${stamp.details}';
    try {
      await widget.device.keepCopy(jpeg, name, photo.bytes, stamp);
      await _store.savePlaceName(stamp.placeName);
    } catch (_) {
      message = 'Saved to the gallery, but not to the app\'s own list.';
    }
    if (!mounted) return;
    setState(() {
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
          title: const Row(
            children: [
              Image(image: logo, width: 36, height: 36),
              SizedBox(width: 8),
              Flexible(child: Text('Kailasa TVM Camera')),
            ],
          ),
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
              ? _home()
              : AbsorbPointer(absorbing: _saving, child: _details(photo)),
        ),
      ),
    );
  }

  Widget _home() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Image(image: logo, height: 160),
        const SizedBox(height: 24),
        _tile(Icons.camera_alt, 'Take photo', _busy ? null : _capture),
        const SizedBox(height: 16),
        _tile(Icons.photo_library, 'Gallery', _openHistory),
      ],
    );
  }

  Widget _tile(IconData icon, String label, VoidCallback? onTap) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: brandGradient),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 140,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 56, color: Colors.white),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(Photo photo) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(
          height: 300,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (context) => PhotoViewScreen(child: _preview(photo)),
              ),
            ),
            // Redrawn as the typed details change.
            child: ListenableBuilder(
              listenable: Listenable.merge([_itemDetails, _placeName]),
              builder: (context, _) => _preview(photo),
            ),
          ),
        ),
        const Text('Tap the photo to zoom', textAlign: TextAlign.center),
        const SizedBox(height: 16),
        TextField(
          controller: _itemDetails,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Item details (optional)',
            hintText: 'Rice 25 kg',
          ),
        ),
        TextField(
          controller: _placeName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Location name'),
          onChanged: _store.savePlaceName,
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<StampPosition>(
          initialValue: _position,
          decoration: const InputDecoration(labelText: 'Text position'),
          items: [
            for (final position in StampPosition.values)
              DropdownMenuItem(value: position, child: Text(position.label)),
          ],
          onChanged: (position) {
            setState(() => _position = position!);
            _store.savePosition(position!);
          },
        ),
        const SizedBox(height: 16),
        _locationStatus(),
        const SizedBox(height: 16),
        FilledButton.icon(
          icon: const Icon(Icons.save),
          label: Text(_saving ? 'Saving...' : 'Save'),
          onPressed: _saving || _clockWrong ? null : _save,
        ),
      ],
    );
  }

  Widget _preview(Photo photo) {
    return StampPreview(
      photo: photo.bytes,
      position: _position,
      lines: stampLines(
        details: _itemDetails.text,
        placeName: _placeName.text,
        takenAt: photo.takenAt,
        place: _place,
      ),
    );
  }

  Widget _locationStatus() {
    final place = _place;
    if (_locationError != null) {
      return Row(
        children: [
          Expanded(child: Text(_locationError!)),
          TextButton(
            onPressed: _clockWrong ? _retake : _locate,
            child: Text(_clockWrong ? 'Retake' : 'Retry'),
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
