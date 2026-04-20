import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:photoid/src/features/editor/models/photo_preset.dart';
import 'package:photoid/src/features/editor/services/print_sheet_service.dart';
import 'package:photoid/src/features/result/result_screen.dart';

/// Result 화면 widget 테스트 — "JPG 시트 저장" CTA 회귀 방지.
///
/// 주목적:
///   1. JPG 저장 버튼이 렌더링되는가
///   2. 버튼 탭 시 PrintSheetService.buildJpgLayout 이 호출되고 결과가
///      ResultFileWriter.writeBytes(...) 로 전달되는가
///   3. 저장 성공 시 SnackBar 에 파일 경로가 표시되는가
///   4. 저장 실패 시 에러 배너 + SnackBar 가 표시되는가
///
/// 주의: mocktail 을 도입하지 않기 위해 테스트 전용 페이크를 직접 구현했다.
void main() {
  const preset = PhotoPreset(
    key: 'kr_passport',
    country: 'KR',
    type: 'passport',
    label: '한국 여권 (35×45)',
    mmW: 35,
    mmH: 45,
  );

  const savedPhotoPath = '/tmp/photoid-test/edited.jpg';
  const fakeDocsPath = '/tmp/photoid-test-docs';
  final fixedNow = DateTime.utc(2026, 4, 17, 9, 0, 0);

  Widget buildSubject({
    required PrintSheetService printSheetService,
    required _FakeFileWriter fileWriter,
  }) {
    final router = GoRouter(
      initialLocation: '/result',
      routes: [
        GoRoute(
          path: '/result',
          builder: (_, __) => ResultScreen(
            savedPath: savedPhotoPath,
            preset: preset,
            printSheetService: printSheetService,
            fileWriter: fileWriter,
            clock: () => fixedNow,
          ),
        ),
      ],
    );
    return MaterialApp.router(routerConfig: router);
  }

  testWidgets('JPG 시트 저장 버튼이 렌더링된다', (tester) async {
    final writer = _FakeFileWriter(documentsPath: fakeDocsPath);
    await tester.pumpWidget(
      buildSubject(
        printSheetService: _FakePrintSheetService(),
        fileWriter: writer,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('JPG 시트 저장'), findsOneWidget);
    expect(find.text('PDF 저장하기'), findsOneWidget);
    expect(find.text('바로 인쇄'), findsOneWidget);
  });

  testWidgets('JPG 저장 탭 → buildJpgLayout 호출 + writeBytes + SnackBar',
      (tester) async {
    final service = _FakePrintSheetService();
    final writer = _FakeFileWriter(documentsPath: fakeDocsPath);

    await tester.pumpWidget(
      buildSubject(printSheetService: service, fileWriter: writer),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('JPG 시트 저장'));
    await tester.pump(); // setState → busy
    await tester.pumpAndSettle(); // future 완료

    // 서비스가 올바른 preset 으로 호출됐는지.
    expect(service.calls, hasLength(1));
    expect(service.calls.single.preset.key, preset.key);
    expect(service.calls.single.imageBytes, _FakeFileWriter.stubSourceBytes);

    // 파일이 Documents 디렉터리 하위에 올바른 이름으로 저장됐는지.
    expect(writer.writes, hasLength(1));
    final written = writer.writes.single;
    final expectedPath =
        '$fakeDocsPath/photoid_sheet_${preset.key}_${fixedNow.millisecondsSinceEpoch}.jpg';
    expect(written.path, expectedPath);
    expect(written.bytes, _FakePrintSheetService.stubSheetBytes);

    // SnackBar 에 저장 경로가 노출됐는지.
    expect(
      find.textContaining('JPG 시트를 저장했어요'),
      findsOneWidget,
    );
    expect(find.textContaining(expectedPath), findsOneWidget);
  });

  testWidgets('JPG 저장 실패 → inline 에러 배너 + SnackBar', (tester) async {
    final service = _FakePrintSheetService(
      error: StateError('synthetic decode failure'),
    );
    final writer = _FakeFileWriter(documentsPath: fakeDocsPath);

    await tester.pumpWidget(
      buildSubject(printSheetService: service, fileWriter: writer),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('JPG 시트 저장'));
    await tester.pump();
    await tester.pumpAndSettle();

    // 디스크 쓰기는 일어나지 않아야 한다.
    expect(writer.writes, isEmpty);

    // 에러 메시지가 두 군데 표시 — 배너 + SnackBar.
    expect(find.textContaining('JPG 저장 실패'), findsWidgets);
  });
}

// ── Test doubles ────────────────────────────────────────────────────────────

class _FakePrintSheetService implements PrintSheetService {
  _FakePrintSheetService({this.error});

  static final Uint8List stubSheetBytes =
      Uint8List.fromList(List<int>.generate(64, (i) => i));

  final Object? error;
  final List<_JpgCall> calls = [];

  @override
  Future<Uint8List> buildJpgLayout({
    required Uint8List imageBytes,
    required PhotoPreset preset,
    bool showCropMarks = true,
  }) async {
    calls.add(_JpgCall(imageBytes: imageBytes, preset: preset));
    if (error != null) throw error!;
    return stubSheetBytes;
  }
}

class _JpgCall {
  _JpgCall({required this.imageBytes, required this.preset});
  final Uint8List imageBytes;
  final PhotoPreset preset;
}

class _FakeFileWriter implements ResultFileWriter {
  _FakeFileWriter({required this.documentsPath});

  static final Uint8List stubSourceBytes =
      Uint8List.fromList(List<int>.generate(16, (i) => 0xA0 + i));

  final String documentsPath;
  final List<_WriteCall> writes = [];

  @override
  Future<Uint8List> readBytes(String path) async => stubSourceBytes;

  @override
  Future<void> writeBytes(String path, Uint8List bytes) async {
    writes.add(_WriteCall(path: path, bytes: bytes));
  }

  @override
  Future<Directory> documentsDirectory() async => Directory(documentsPath);
}

class _WriteCall {
  _WriteCall({required this.path, required this.bytes});
  final String path;
  final Uint8List bytes;
}
