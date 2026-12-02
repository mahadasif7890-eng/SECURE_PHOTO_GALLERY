import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/gallery_service.dart';
import '../services/vault_service.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/floating_bottom_bar.dart';
import '../widgets/locked_vault_screen.dart';
import '../widgets/vault_lock_setup_dialog.dart';
import 'collections_screen.dart';
import 'photos_screen.dart';
import 'search_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentTabIndex = 0;

  bool _isLoadingGallery = true;
  bool _hasGalleryPermission = false;

  List<MediaItem> _mediaItems = [];
  List<MediaItem> _photosOnly = [];
  List<MediaItem> _videosOnly = [];
  List<MediaItem> _screenshots = [];
  Map<String, List<MediaItem>> _albums = {};
  List<MediaItem> _lockedItems = [];
  List<MemoryStory> _stories = [];

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    setState(() => _isLoadingGallery = true);

    final galleryResult = await GalleryService.instance.loadDeviceGallery(userId: user.id);
    final vaultItems = await VaultService.instance.getVaultItems(user.id);

    if (!mounted) return;
    setState(() {
      _hasGalleryPermission = galleryResult.hasPermission;
      _mediaItems = galleryResult.allMedia;
      _photosOnly = galleryResult.photosOnly;
      _videosOnly = galleryResult.videosOnly;
      _screenshots = galleryResult.screenshots;
      _albums = galleryResult.albums;
      _lockedItems = vaultItems;
      _stories = _buildStories(galleryResult.photosOnly);
      _isLoadingGallery = false;
    });
  }

  List<MemoryStory> _buildStories(List<MediaItem> photos) {
    if (photos.isEmpty) return [];
    final List<MemoryStory> result = [];
    final recent = photos.take(5).toList();
    if (recent.isNotEmpty) {
      result.add(
        MemoryStory(
          id: 'recent_highlights',
          title: 'Recent Highlights',
          subtitle: 'Latest captures',
          coverItem: recent.first,
          items: recent,
          accentColor: const Color(0xFF4285F4),
        ),
      );
    }
    if (photos.length > 5) {
      final earlier = photos.skip(5).take(5).toList();
      result.add(
        MemoryStory(
          id: 'revisit_moment',
          title: 'Revisit the moment',
          subtitle: 'From your gallery',
          coverItem: earlier.first,
          items: earlier,
          accentColor: const Color(0xFF9C27B0),
        ),
      );
    }
    return result;
  }

  Future<void> _requestPermissionAndReload() async {
    final granted = await GalleryService.instance.requestPermission();
    if (!granted) {
      await GalleryService.instance.openSettings();
      return;
    }
    await _loadAllData();
  }

  Future<bool> _ensureVaultLockConfigured() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return false;

    final config = await VaultService.instance.getConfig(user.id);
    if (config.isConfigured) return true;

    if (!mounted) return false;
    return showVaultLockSetupDialog(context, userId: user.id);
  }

  Future<void> _moveItemsToVault(List<MediaItem> items) async {
    final user = AuthService.instance.currentUser;
    if (user == null || items.isEmpty) return;

    final configured = await _ensureVaultLockConfigured();
    if (!configured || !mounted) return;

    final result = await VaultService.instance.moveToVault(
      userId: user.id,
      items: items,
    );

    await _loadAllData();
    if (!mounted) return;

    if (result.movedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${result.movedCount} item(s) moved to Locked Folder'),
        ),
      );
    } else if (result.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.errorMessage!)),
      );
    }
  }

  Future<void> _unlockVaultItem(MediaItem item) async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    final restored = await VaultService.instance.restoreFromVault(
      userId: user.id,
      vaultItem: item,
    );
    await _loadAllData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            restored
                ? 'Restored to device gallery'
                : 'Could not restore item to gallery',
          ),
        ),
      );
    }
  }

  Future<void> _deleteGalleryItems(List<MediaItem> items) async {
    final ids = items.where((m) => m.assetEntity != null).map((m) => m.assetEntity!.id).toList();
    if (ids.isEmpty) return;
    final deleted = await GalleryService.instance.deleteDeviceAssets(ids);
    await _loadAllData();
    if (mounted && deleted.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${deleted.length} item(s) deleted from gallery')),
      );
    }
  }

  Future<void> _deleteVaultItem(MediaItem item) async {
    await VaultService.instance.deletePermanently(item);
    await _loadAllData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item permanently deleted from Locked Folder')),
      );
    }
  }

  Future<void> _toggleFavorite(MediaItem updated) async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    if (updated.isVaultItem) {
      await DatabaseService.instance.updateVaultItemFavorite(updated.id, updated.isFavorite);
    } else {
      await DatabaseService.instance.setFavorite(user.id, updated.id, updated.isFavorite);
    }

    setState(() {
      _updateItemInList(_mediaItems, updated);
      _updateItemInList(_photosOnly, updated);
      _updateItemInList(_videosOnly, updated);
      _updateItemInList(_screenshots, updated);
      _updateItemInList(_lockedItems, updated);
    });
  }

  void _updateItemInList(List<MediaItem> list, MediaItem updated) {
    final idx = list.indexWhere((m) => m.id == updated.id);
    if (idx != -1) {
      list[idx] = updated;
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      PhotosScreen(
        mediaItems: _mediaItems,
        stories: _stories,
        isLoading: _isLoadingGallery,
        hasPermission: _hasGalleryPermission,
        onRefresh: _loadAllData,
        onRequestPermission: _requestPermissionAndReload,
        onLockItem: (item) => _moveItemsToVault([item]),
        onDeleteItem: (item) => _deleteGalleryItems([item]),
        onBatchLock: _moveItemsToVault,
        onBatchDelete: _deleteGalleryItems,
        onToggleFavorite: _toggleFavorite,
      ),
      CollectionsScreen(
        allMedia: _mediaItems,
        photosOnly: _photosOnly,
        videosOnly: _videosOnly,
        screenshots: _screenshots,
        albums: _albums,
        lockedItems: _lockedItems,
        onOpenLockedFolder: () {
          setState(() => _currentTabIndex = 2);
        },
        onLockItem: (item) => _moveItemsToVault([item]),
        onDeleteItem: (item) => _deleteGalleryItems([item]),
        onBatchLock: _moveItemsToVault,
        onBatchDelete: _deleteGalleryItems,
        onToggleFavorite: _toggleFavorite,
      ),
      LockedVaultScreen(
        lockedItems: _lockedItems,
        galleryItems: _mediaItems,
        isActiveTab: _currentTabIndex == 2,
        onAddFromGallery: _moveItemsToVault,
        onUnlockItem: _unlockVaultItem,
        onDeleteVaultItem: _deleteVaultItem,
        onToggleFavorite: _toggleFavorite,
      ),
      SearchScreen(
        allMedia: _mediaItems,
        onLockItem: (item) => _moveItemsToVault([item]),
        onDeleteItem: (item) => _deleteGalleryItems([item]),
        onToggleFavorite: _toggleFavorite,
      ),
    ];

    return Scaffold(
      appBar: _currentTabIndex == 2 ? null : const CustomAppBar(),
      body: Stack(
        children: [
          IndexedStack(
            index: _currentTabIndex,
            children: pages,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingBottomBar(
              currentIndex: _currentTabIndex == 3 ? -1 : _currentTabIndex,
              onTabSelected: (index) {
                setState(() {
                  _currentTabIndex = index;
                });
              },
              onSearchLensTap: () {
                setState(() {
                  _currentTabIndex = 3;
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}
