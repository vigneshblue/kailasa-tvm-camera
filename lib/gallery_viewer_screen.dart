import 'package:material_ui/material_ui.dart';

import 'device.dart';

/// Full screen photos: swipe for the next or previous one, pinch to zoom.
class GalleryViewerScreen extends StatefulWidget {
  const GalleryViewerScreen({
    super.key,
    required this.photos,
    required this.initialIndex,
  });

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.photos[_index].name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Text('${_index + 1} / ${widget.photos.length}'),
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
          itemCount: widget.photos.length,
          itemBuilder: (context, index) => InteractiveViewer(
            transformationController: index == _index ? _zoom : null,
            panEnabled: _zoomed,
            maxScale: 8,
            child: SizedBox.expand(
              child: Image(
                image: widget.photos[index].image,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
