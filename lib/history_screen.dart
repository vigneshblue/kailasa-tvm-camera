import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'gallery_viewer_screen.dart';

/// The photos saved by this app, newest first.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.device});

  final Device device;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late var _photos = widget.device.savedPhotos();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gallery')),
      body: FutureBuilder(
        future: _photos,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load the photos.'));
          }
          final photos = snapshot.data;
          if (photos == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (photos.isEmpty) {
            return const Center(child: Text('No saved photos yet.'));
          }
          return GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              childAspectRatio: 0.7,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: photos.length,
            itemBuilder: (context, index) {
              final photo = photos[index];
              return InkWell(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => GalleryViewerScreen(
                        device: widget.device,
                        photos: photos,
                        initialIndex: index,
                      ),
                    ),
                  );
                  // A photo may have been edited.
                  if (mounted) {
                    setState(() {
                      _photos = widget.device.savedPhotos();
                    });
                  }
                },
                child: Column(
                  children: [
                    Expanded(
                      child: Image(
                        // Small thumbnails keep memory use low.
                        image: ResizeImage(photo.image, width: 400),
                        fit: BoxFit.contain,
                      ),
                    ),
                    Text(
                      photo.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
