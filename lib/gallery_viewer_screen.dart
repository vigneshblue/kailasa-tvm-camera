import 'package:material_ui/material_ui.dart';

import 'device.dart';

/// Full screen photos: swipe for the next or previous one, pinch to zoom.
class GalleryViewerScreen extends StatefulWidget {
  const GalleryViewerScreen({
    super.key,
    required this.device,
    required this.photos,
    required this.initialIndex,
  });

  final Device device;
  final List<SavedPhoto> photos;
  final int initialIndex;

  @override
  State<GalleryViewerScreen> createState() => _GalleryViewerScreenState();
}

class _GalleryViewerScreenState extends State<GalleryViewerScreen> {
  late final _pages = PageController(initialPage: widget.initialIndex);
  final _zoom = TransformationController();
  late int _index = widget.initialIndex;
  bool _zoomed = false;
  int _fingers = 0;
  bool _saving = false;
  late final _photos = [...widget.photos];

  @override
  void initState() {
    super.initState();
    _zoom.addListener(() {
      final zoomed = _zoom.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    _zoom.dispose();
    super.dispose();
  }

  Future<void> _edit() async {
    final index = _index;
    final old = _photos[index];
    final stamp = old.stamp!;
    var typed = stamp.details;
    final details = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit item details'),
        content: TextFormField(
          initialValue: typed,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Rice 25 kg'),
          onChanged: (value) => typed = value,
          onFieldSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, typed),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (details == null || details.trim() == stamp.details || !mounted) return;
    setState(() => _saving = true);
    final edited = stamp.withDetails(details.trim());
    // A new name, so that removing the old photo cannot remove the new one.
    var name = edited.fileName;
    if (name == old.name) name = '${name}_2';
    try {
      final original = await widget.device.originalPhoto(old.name);
      final jpeg = await edited.draw(widget.device, original);
      await widget.device.saveToGallery(jpeg, name);
      await widget.device.keepCopy(jpeg, name, original, edited);
      await widget.device.removeCopy(old.name);
      if (mounted) {
        setState(() {
          _photos[index] = SavedPhoto(name, MemoryImage(jpeg), edited);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      return _tell('Could not save the change. Try again.');
    }
    var message = 'Photo updated';
    try {
      await widget.device.deleteFromGallery(old.name);
    } catch (_) {
      message = 'Updated, but the old photo is still in the phone gallery.';
    }
    if (mounted) setState(() => _saving = false);
    _tell(message);
  }

  void _tell(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(_photos[_index].name),
        actions: [
          if (_photos[_index].stamp != null)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit),
              onPressed: _saving ? null : _edit,
            ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Text('${_index + 1} / ${_photos.length}'),
          ),
        ],
      ),
      body: Listener(
        onPointerDown: (_) => setState(() => _fingers++),
        onPointerUp: (_) => setState(() => _fingers--),
        onPointerCancel: (_) => setState(() => _fingers--),
        child: PageView.builder(
          controller: _pages,
          // Two fingers or a zoomed photo move the photo, not the page.
          physics: _zoomed || _fingers > 1
              ? const NeverScrollableScrollPhysics()
              : const PageScrollPhysics(),
          onPageChanged: (index) {
            _zoom.value = Matrix4.identity();
            setState(() => _index = index);
          },
          itemCount: _photos.length,
          itemBuilder: (context, index) => InteractiveViewer(
            transformationController: index == _index ? _zoom : null,
            panEnabled: _zoomed,
            maxScale: 8,
            child: SizedBox.expand(
              child: Image(
                // Enough to zoom into, without filling the memory.
                image: ResizeImage(
                  _photos[index].image,
                  width: 3000,
                  height: 3000,
                  policy: ResizeImagePolicy.fit,
                ),
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
