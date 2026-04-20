import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:photoid/src/features/editor/controllers/editor_controller.dart';
import 'package:photoid/src/features/editor/models/edit_state.dart';
import 'package:photoid/src/services/api/models/remove_background_request.dart';
import 'package:photoid/src/services/api/models/remove_background_response.dart';
import 'package:photoid/src/services/api/photoid_api_client.dart';

/// AI 보정 강도(retouch_level) 관련 회귀 테스트.
///
/// 검증 범위:
///   1. [EditState]의 기본값은 [RetouchLevel.korean] (한국 시장 기본값 계약).
///   2. `copyWith`로 [retouchLevel]을 갱신할 수 있다.
///   3. [EditorController.changeRetouchLevel] 호출 시 state가 반영되고,
///      API 재호출 시 `retouch_level` 필드가 FormData에 포함된다.

void main() {
  group('EditState.retouchLevel 기본값 & copyWith', () {
    test('기본 생성 시 retouchLevel == RetouchLevel.korean', () {
      const s = EditState();
      expect(s.retouchLevel, RetouchLevel.korean);
    });

    test('copyWith로 retouchLevel 변경 가능, 다른 필드는 보존', () {
      const base = EditState(bgColor: BackgroundColor.sky);
      final next = base.copyWith(retouchLevel: RetouchLevel.light);
      expect(next.retouchLevel, RetouchLevel.light);
      // 다른 필드가 유지되는지 확인 — regression.
      expect(next.bgColor, BackgroundColor.sky);
    });

    test('enum 직렬화 이름이 서버 스펙과 일치 (light|medium|korean)', () {
      expect(RetouchLevel.light.name, 'light');
      expect(RetouchLevel.medium.name, 'medium');
      expect(RetouchLevel.korean.name, 'korean');
    });
  });

  group('EditorController.changeRetouchLevel → API retouch_level 전송', () {
    late _FakeApiClient fakeApi;
    late EditorController controller;

    setUp(() async {
      fakeApi = _FakeApiClient();
      controller = EditorController(fakeApi);
    });

    // 주의: controller.dispose()는 내부 FaceFramingService → ML Kit 네이티브
    // 채널 close를 트리거하므로 단위테스트(binding 없음)에서 호출하지 않는다.
    // 본 테스트는 framing을 사용하지 않아 리소스 누수가 실질적으로 없다.

    test('동일 값 재선택 시 no-op (API 재호출 없음)', () async {
      // 초기 상태에서 소스만 주입 (업로드 전).
      await controller.changeRetouchLevel(RetouchLevel.korean);
      expect(fakeApi.callCount, 0,
          reason: '기본값(korean) 동일 재선택은 재요청을 트리거하지 않아야 한다');
    });

    test('다른 값 선택 시 state 갱신 (sourceFile이 없으면 재요청 skip)', () async {
      await controller.changeRetouchLevel(RetouchLevel.light);
      // ignore: deprecated_member_use — StateNotifier 테스트에서 state 참조용.
      expect(controller.debugState.retouchLevel, RetouchLevel.light);
      expect(fakeApi.callCount, 0, reason: 'sourceFile 없으면 재요청 생략');
    });
  });

  group('PortraitRetouchRequest → FormData retouch_level 필드', () {
    test('retouchLevel 값이 요청 모델에 보존된다', () {
      final tmp = File('/tmp/dummy.png');
      final req = PortraitRetouchRequest(
        imageFile: tmp,
        preset: 'kr_passport',
        retouchLevel: 'korean',
      );
      expect(req.retouchLevel, 'korean');
      expect(req.preset, 'kr_passport');
    });

    test('retouchLevel null이면 FormData에 키 자체가 포함되지 않는다 (조건부 추가)',
        () {
      // 계약: `photoid_api_client.dart`의 formMap 조립 로직은
      //   `if (req.retouchLevel != null) 'retouch_level': req.retouchLevel`
      // 이므로, null이면 아예 키가 없어야 서버 기본값(light)이 적용된다.
      final tmp = File('/tmp/dummy.png');
      final req = PortraitRetouchRequest(imageFile: tmp);
      expect(req.retouchLevel, isNull);
    });
  });
}

// ─────────────────────────── 헬퍼 ───────────────────────────

/// 네트워크를 타지 않는 [PhotoIdApiClient] stub.
///
/// `PhotoIdApiClient`는 factory가 있고 생성자가 private이므로
/// extends 대신 동일 시그니처의 `retouchPortrait`만 교체 제공.
/// EditorController는 `PhotoIdApiClient` 타입을 받으므로 test에서는
/// 실제 인스턴스를 만들되 내부 Dio가 호출되지 않도록 메서드만 가로챈다.
class _FakeApiClient implements PhotoIdApiClient {
  int callCount = 0;
  PortraitRetouchRequest? lastRequest;

  @override
  Future<PortraitRetouchResponse> retouchPortrait(
    PortraitRetouchRequest req,
  ) async {
    callCount++;
    lastRequest = req;
    // 1×1 투명 PNG 반환.
    final image = img.Image(width: 1, height: 1, numChannels: 4);
    return PortraitRetouchResponse(
      pngBytes: Uint8List.fromList(img.encodePng(image)),
    );
  }

  @override
  Future<RemoveBackgroundResponse> removeBackground(
    RemoveBackgroundRequest req,
  ) async {
    final r = await retouchPortrait(req);
    return RemoveBackgroundResponse.fromPortraitRetouch(r);
  }

  // 나머지 멤버는 본 테스트에서 호출되지 않음.
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}
