import 'dart:async';
import 'dart:typed_data';

import 'package:bionz_look_lab/l10n/l10n.dart';
import 'package:bionz_look_lab/models/look_models.dart';
import 'package:bionz_look_lab/models/sync_models.dart';
import 'package:bionz_look_lab/screens/snapseed_editor_screen.dart';
import 'package:bionz_look_lab/services/sync_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Minimal valid 1x1 transparent PNG so Image.memory renders inside _framed().
final Uint8List _oneByOnePng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

class _EditorTestBridge implements SyncBridge {
  _EditorTestBridge(this._catalog);

  final StreamController<SyncSnapshot> _ctrl =
      StreamController<SyncSnapshot>.broadcast();
  final LookCatalog _catalog;
  LookPreset? lastExportedPreset;
  LookPreset? lastPreviewPreset;

  @override
  Stream<SyncSnapshot> get events => _ctrl.stream;

  @override
  Future<SyncSnapshot> getSnapshot() async => const SyncSnapshot();

  @override
  Future<SyncConfig> getConfig() async => const SyncConfig();

  @override
  Future<SyncConfig> saveConfig(SyncConfig config) async => config;

  @override
  Future<void> startService() async {}

  @override
  Future<void> stopService() async {}

  @override
  Future<void> syncNow() async {}

  @override
  Future<void> getItNow(String dcfName) async {}

  @override
  Future<void> clearLogs() async {}

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => true;

  @override
  Future<void> requestBatteryOptimizationExemption() async {}

  @override
  Future<void> openWifiSettings() async {}

  @override
  Future<LookCatalog> getLookCatalog() async => _catalog;

  @override
  Future<LookCatalog> saveLookPreset(LookPreset preset) async => _catalog;

  @override
  Future<LookCatalog> deleteLookPreset(String id) async => _catalog;

  @override
  Future<LookCatalog> setAutoApplyPreset(String? id) async => _catalog;

  @override
  Future<Set<String>> getGradedPhotos() async => const {};

  @override
  Future<Uint8List?> loadPhotoThumbnail(String dcfName) async => _oneByOnePng;

  @override
  Future<Uint8List?> renderPhotoPreview(
    String dcfName,
    LookPreset preset,
  ) async {
    lastPreviewPreset = preset;
    return _oneByOnePng;
  }

  @override
  Future<PreviewRenderResult?> renderPhotoPreviewWithHistogram(
    String dcfName,
    LookPreset preset,
  ) async {
    lastPreviewPreset = preset;
    return PreviewRenderResult(jpegBytes: _oneByOnePng);
  }

  @override
  Future<RawEditorSession?> loadRawEditorSession(String dcfName) async => null;

  @override
  Future<LookExportResult> exportGradedPhoto(
    String dcfName,
    LookPreset preset,
  ) async {
    lastExportedPreset = preset;
    return LookExportResult(
      localPath: 'DCIM/BionzLookLab/${dcfName}_out.JPG',
      elapsedMs: 12,
    );
  }

  @override
  Future<List<CameraHistory>> getCameraHistory() async => const [];

  @override
  Future<List<SyncedFile>?> getRecentFiles({
    String? cameraId,
    int limit = 50,
  }) async =>
      const [];

  @override
  Future<List<CameraHistory>> forgetCamera(String cameraId) async => const [];

  @override
  Future<List<CameraHistory>> clearSyncHistory() async => const [];

  void dispose() => _ctrl.close();
}

const _sampleJpeg = SyncedFile(
  cameraId: 'cam01',
  dcfName: 'DSC00100.JPG',
  seqId: 1,
  sizeBytes: 1024,
  crc32Hex: '12345678',
  localPath: 'DCIM/BionzLookLab/DSC00100.JPG',
  syncedAtMs: 1700000000,
);

Future<void> _pumpEditor(
  WidgetTester tester, {
  required _EditorTestBridge bridge,
  required LookCatalog catalog,
  LookPreset? initialPreset,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SnapseedEditorScreen(
        bridge: bridge,
        file: _sampleJpeg,
        initialCatalog: catalog,
        initialPreset: initialPreset,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Editor defaults to clean Neutral with no canvas tag or Paper strip',
    (WidgetTester tester) async {
      final catalog = LookCatalog.fallbackDefaults();
      final bridge = _EditorTestBridge(catalog);
      addTearDown(bridge.dispose);

      await _pumpEditor(tester, bridge: bridge, catalog: catalog);

      expect(find.text('NEUTRAL DIGITAL'), findsNothing);
      expect(find.text('PORTRA 400'), findsNothing);

      await tester.tap(find.byTooltip('Film'));
      await tester.pumpAndSettle();
      expect(find.text('PAPER'), findsNothing);
      expect(find.text('Kodak Endura'), findsNothing);
      expect(find.text('Halation'), findsOneWidget);
      expect(find.text('Grain'), findsOneWidget);
      expect(find.text('DIR Couplers'), findsOneWidget);

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      final exported = bridge.lastExportedPreset;
      expect(exported, isNotNull);
      expect(exported!.id, 'builtin_neutral');
      expect(exported.stockId, 'neutral');
      expect(exported.paperId, 'neutral_scan');
      expect(exported.dirCouplers, 0);
      expect(exported.halation, 0);
      expect(exported.grain, 0);
      expect(exported.exposure, 0);
    },
  );

  testWidgets(
    'Switching Film stock to Neutral auto-clears Paper and hides Paper strip',
    (WidgetTester tester) async {
      final catalog = LookCatalog.fallbackDefaults();
      final bridge = _EditorTestBridge(catalog);
      addTearDown(bridge.dispose);

      await _pumpEditor(tester, bridge: bridge, catalog: catalog);

      // Select Portra 400 stock -> film tag and Paper strip become visible.
      await tester.tap(find.byTooltip('Film'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Portra'));
      await tester.pumpAndSettle();

      expect(find.text('PORTRA 400'), findsOneWidget);
      expect(find.text('PAPER'), findsOneWidget);
      expect(find.text('Fuji Crystal Archive'), findsOneWidget);

      // Pick a non-neutral Print Paper.
      await tester.ensureVisible(find.text('Fuji Crystal Archive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fuji Crystal Archive'));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();
      expect(bridge.lastPreviewPreset?.paperId, 'crystal_archive');

      // Switch back to Neutral Digital stock -> paperId auto-clears and Paper hides.
      await tester.ensureVisible(find.text('Neutral'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Neutral'));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(find.text('PORTRA 400'), findsNothing);
      expect(find.text('NEUTRAL DIGITAL'), findsNothing);
      expect(find.text('PAPER'), findsNothing);
      expect(find.text('Fuji Crystal Archive'), findsNothing);

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      final exported = bridge.lastExportedPreset;
      expect(exported, isNotNull);
      expect(exported!.id, 'builtin_neutral');
      expect(exported.name, 'Neutral');
      expect(exported.stockId, 'neutral');
      expect(exported.paperId, 'neutral_scan');
      expect(exported.dirCouplers, 0);
      expect(exported.halation, 0);
      expect(exported.grain, 0);
    },
  );

  testWidgets(
    'Reset from a film preset restores clean Neutral with zeroed film controls',
    (WidgetTester tester) async {
      final catalog = LookCatalog.fallbackDefaults();
      final portra = catalog.presets.firstWhere(
        (p) => p.id == 'builtin_portra_400',
      );
      final bridge = _EditorTestBridge(catalog);
      addTearDown(bridge.dispose);

      await _pumpEditor(
        tester,
        bridge: bridge,
        catalog: catalog,
        initialPreset: portra,
      );

      expect(find.text('PORTRA 400'), findsOneWidget);
      await tester.tap(find.byTooltip('Film'));
      await tester.pumpAndSettle();
      expect(find.text('PAPER'), findsOneWidget);
      expect(find.text('Halation 18'), findsOneWidget);

      await tester.tap(find.byTooltip('Presets'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset'));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(find.text('PORTRA 400'), findsNothing);
      expect(find.text('PAPER'), findsNothing);
      expect(find.text('Halation'), findsOneWidget);

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      final exported = bridge.lastExportedPreset;
      expect(exported, isNotNull);
      expect(exported!.id, 'builtin_neutral');
      expect(exported.name, 'Neutral');
      expect(exported.stockId, 'neutral');
      expect(exported.paperId, 'neutral_scan');
      expect(exported.dirCouplers, 0);
      expect(exported.halation, 0);
      expect(exported.grain, 0);
      expect(exported.contrast, 0);
      expect(exported.structure, 0);
      expect(exported.fade, 0);
    },
  );

  test('LookPreset.resetAdjustments zeroes film controls for Neutral stock', () {
    const portra = LookPreset(
      id: 'builtin_portra_400',
      name: 'Kodak Portra 400',
      stockId: 'portra_400',
      paperId: 'endura',
      builtIn: true,
      exposure: 15,
      dirCouplers: 55,
      halation: 18,
      grain: 24,
    );
    final resetNeutral = portra.resetAdjustments(
      keepStockId: 'neutral',
      keepPaperId: 'neutral_scan',
    );
    expect(resetNeutral.stockId, 'neutral');
    expect(resetNeutral.paperId, 'neutral_scan');
    expect(resetNeutral.exposure, 0);
    expect(resetNeutral.dirCouplers, 0);
    expect(resetNeutral.halation, 0);
    expect(resetNeutral.grain, 0);

    final resetFilm = portra.resetAdjustments(keepStockId: 'portra_400');
    expect(resetFilm.stockId, 'portra_400');
    expect(resetFilm.exposure, 0);
    expect(resetFilm.dirCouplers, 50);
    expect(resetFilm.halation, 20);
    expect(resetFilm.grain, 25);
  });
}
