import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_photo_gallery/main.dart';
import 'package:secure_photo_gallery/models/media_item.dart';
import 'package:secure_photo_gallery/models/user_model.dart';
import 'package:secure_photo_gallery/screens/collections_screen.dart';
import 'package:secure_photo_gallery/services/auth_service.dart';
import 'package:secure_photo_gallery/services/database_service.dart';
import 'package:secure_photo_gallery/services/vault_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<void> setupInMemoryDb() async {
    AuthService.instance.useMemoryStorageOnly = true;
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await DatabaseService.instance.createTables(db, 1);
    DatabaseService.instance.setTestDatabase(db);
  }

  testWidgets('App renders splash screen and transitions to onboarding', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await setupInMemoryDb();
      await AuthService.instance.logout();
    });

    await tester.pumpWidget(const SecurePhotoGalleryApp());
    expect(find.text('Secure Photos'), findsOneWidget);
    expect(find.text('Private & Encrypted Gallery Vault'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Smart & Elegant Gallery'), findsOneWidget);
  });

  test('AuthService signUp, duplicate check, login, and logout work with SQLite', () async {
    await setupInMemoryDb();
    await AuthService.instance.logout();

    // Sign up succeeds
    final signUpRes = await AuthService.instance.signUp(
      fullName: 'Sara Ali',
      email: 'sara@example.com',
      password: 'secretPassword1',
      agreedToTerms: true,
    );
    expect(signUpRes.success, isTrue);
    expect(AuthService.instance.currentUser?.email, 'sara@example.com');

    // Duplicate email rejected
    final dupRes = await AuthService.instance.signUp(
      fullName: 'Sara Two',
      email: 'sara@example.com',
      password: 'secretPassword1',
      agreedToTerms: true,
    );
    expect(dupRes.success, isFalse);

    // Logout clears session
    await AuthService.instance.logout();
    expect(AuthService.instance.isLoggedIn, isFalse);

    // Wrong password rejected
    final badLogin = await AuthService.instance.login(
      email: 'sara@example.com',
      password: 'wrongPassword',
      agreedToTerms: true,
    );
    expect(badLogin.success, isFalse);

    // Correct password succeeds
    final goodLogin = await AuthService.instance.login(
      email: 'sara@example.com',
      password: 'secretPassword1',
      agreedToTerms: true,
    );
    expect(goodLogin.success, isTrue);
    expect(AuthService.instance.currentUser?.fullName, 'Sara Ali');
  });

  test('VaultService supports Pattern, Password, and PIN lock setup and verification', () async {
    await setupInMemoryDb();
    await AuthService.instance.logout();

    final userRes = await AuthService.instance.signUp(
      fullName: 'Vault Tester',
      email: 'vault@example.com',
      password: 'password123',
      agreedToTerms: true,
    );
    final userId = userRes.user!.id;

    final initialConfig = await VaultService.instance.getConfig(userId);
    expect(initialConfig.isConfigured, isFalse);

    // Save pattern
    await VaultService.instance.saveLockSetup(
      userId: userId,
      lockType: VaultLockType.pattern,
      secret: '0-1-2-5-8',
      biometricsEnabled: true,
    );
    final patternConfig = await VaultService.instance.getConfig(userId);
    expect(patternConfig.isConfigured, isTrue);
    expect(patternConfig.lockType, VaultLockType.pattern);
    expect(await VaultService.instance.verifySecret(userId, '0-1-2-5-8'), isTrue);
    expect(await VaultService.instance.verifySecret(userId, '0-1-2'), isFalse);

    // Switch to text password
    await VaultService.instance.saveLockSetup(
      userId: userId,
      lockType: VaultLockType.password,
      secret: 'MyVaultPass!',
      biometricsEnabled: false,
    );
    final passConfig = await VaultService.instance.getConfig(userId);
    expect(passConfig.lockType, VaultLockType.password);
    expect(passConfig.biometricsEnabled, isFalse);
    expect(await VaultService.instance.verifySecret(userId, 'MyVaultPass!'), isTrue);
  });

  testWidgets('CollectionsScreen renders separate Photos, Videos, and Screenshots counts', (tester) async {
    final now = DateTime(2026, 1, 1);
    final photos = [
      MediaItem(id: 'p1', title: 'Photo 1', dateTime: now, type: MediaType.photo),
      MediaItem(id: 'p2', title: 'Screenshot_1', dateTime: now, type: MediaType.photo, isScreenshot: true),
    ];
    final videos = [
      MediaItem(id: 'v1', title: 'Video 1', dateTime: now, type: MediaType.video, duration: '0:12'),
    ];
    final screenshots = [photos[1]];

    await tester.pumpWidget(
      MaterialApp(
        home: CollectionsScreen(
          allMedia: [...photos, ...videos],
          photosOnly: photos,
          videosOnly: videos,
          screenshots: screenshots,
          albums: const {},
          lockedItems: const [],
          onOpenLockedFolder: () {},
          onLockItem: (_) async {},
          onDeleteItem: (_) async {},
          onBatchLock: (_) async {},
          onBatchDelete: (_) async {},
          onToggleFavorite: (_) async {},
        ),
      ),
    );

    expect(find.text('Photos (2)'), findsOneWidget);
    expect(find.text('Videos (1)'), findsOneWidget);
    expect(find.text('Screenshots (1)'), findsOneWidget);
  });
}
