import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../widgets/media_grid_item.dart';

/// Full-gallery picker opened from the '+' button inside the Locked Folder.
/// Returns the selected [List<MediaItem>] to move into the Locked Folder.
class GalleryPickerScreen extends StatefulWidget {
  final List<MediaItem> galleryItems;

  const GalleryPickerScreen({
    super.key,
    required this.galleryItems,
  });

  @override
  State<GalleryPickerScreen> createState() => _GalleryPickerScreenState();
}

class _GalleryPickerScreenState extends State<GalleryPickerScreen> {
  final Set<String> _selectedIds = {};

  void _toggle(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedIds.isEmpty
              ? 'Select Photos & Videos'
              : '${_selectedIds.length} selected',
        ),
        actions: [
          if (widget.galleryItems.isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() {
                  if (_selectedIds.length == widget.galleryItems.length) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds.addAll(widget.galleryItems.map((e) => e.id));
                  }
                });
              },
              child: Text(
                _selectedIds.length == widget.galleryItems.length
                    ? 'Clear'
                    : 'Select All',
              ),
            ),
        ],
      ),
      body: widget.galleryItems.isEmpty
          ? const Center(
              child: Text(
                'No gallery photos or videos available to move.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(2, 2, 2, 90),
              physics: const BouncingScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              itemCount: widget.galleryItems.length,
              itemBuilder: (context, index) {
                final item = widget.galleryItems[index];
                final selected = _selectedIds.contains(item.id);
                return MediaGridItem(
                  item: item,
                  isSelected: selected,
                  isSelectionMode: true,
                  onTap: () => _toggle(item.id),
                  onLongPress: () => _toggle(item.id),
                );
              },
            ),
      bottomNavigationBar: _selectedIds.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A73E8),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.lock_outline_rounded),
                  label: Text(
                    'Move ${_selectedIds.length} to Locked Folder',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    final selected = widget.galleryItems
                        .where((m) => _selectedIds.contains(m.id))
                        .toList();
                    Navigator.of(context).pop(selected);
                  },
                ),
              ),
            ),
    );
  }
}
