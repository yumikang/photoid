import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../../../services/api/models/api_error.dart';
import '../../../services/api/models/remove_background_request.dart';
import '../../../services/api/photoid_api_client.dart';
import '../models/edit_state.dart';
import '../models/photo_preset.dart';
import '../services/angle_validator.dart';
import '../services/face_framing_service.dart';

/// 편집 화면의 핵심 상태관리. Riverpod Notifier.
///
/// 상태 전이:
///   initial → uploading → processing → ready → saving → saved
///   어디서든 → error (복구 가능)
class EditorController extends StateNotifier<EditState> {
  final PhotoIdApiClient _api;
  final FaceFramingService _framingService;
  final AngleValidatorService _angleValidator;

  /// 슬라이더 연속 이벤트 debounce. 매 프레임 재합성은 과부하라서
  /// 200ms 정지 후 1회만 `_recompose`가 실행되도록 모은다.
  Timer? _adjustDebounce;

  /// 서버 보정 직후 원본 cutout (프레이밍 *전*). preset 변경 시 다시 프레이밍
  /// 하기 위해 보관 — 이미 cropped된 state.cutoutPng로 재크롭하면 손실 누적.
  Uint8List? _rawCutoutPng;

  EditorController(
    this._api, {
    FaceFramingService? framingService,
    AngleValidatorService? angleValidator,
  })  : _framingService = framingService ?? FaceFramingService(),
        _angleValidator = angleValidator ?? AngleValidatorService(),
        super(const EditState());

  @override
  void dispose() {
    _adjustDebounce?.cancel();
    _adjustDebounce = null;
    // framing 서비스는 ML Kit 네이티브 핸들을 들고 있으므로 정리.
    _framingService.dispose();
    // 각도 검증 서비스도 별도 ML Kit 핸들을 가진다.
    _angleValidator.dispose();
    super.dispose();
  }

  /// 갤러리/카메라에서 파일이 도착하면 호출. 인물 보정 후 인쇄용 이미지를 준비한다.
  ///
  /// 흐름:
  ///   1) state 초기화 + uploading.
  ///   2) 측면 각도 사전 검증 (ML Kit). 경고 있으면 **API 호출 중단**.
  ///      - state.angleWarning 에 저장, status=initial 로 복귀.
  ///      - 사용자가 [proceedAnyway] 호출 시 검증을 건너뛰고 재진입.
  ///   3) 경고 없거나 사용자가 수락했으면 기존대로 API 호출 → framing → 합성.
  Future<void> preparePortraitForPrint(
    File source, {
    PhotoPreset? preset,
  }) async {
    final effectivePreset = preset ?? state.preset;
    state = state.copyWith(
      status: EditStatus.uploading,
      sourceFile: source,
      preset: effectivePreset,
      clearError: true,
      clearAngleWarning: true,
    );

    // 사용자가 이미 경고를 수락한 상태로 재진입한 경우는 검증 스킵.
    if (!state.proceedDespiteWarning) {
      AngleValidationResult? warning;
      try {
        final bytes = await source.readAsBytes();
        final result = await _angleValidator.validate(bytes);
        if (result.hasWarning) {
          warning = result;
        }
      } catch (_) {
        // 검증 실패(파일 읽기/ML Kit 오류)는 치명적이지 않음 — 폴백으로
        // 그대로 진행. 서버가 얼굴 못 찾으면 별도 에러 경로로 처리된다.
      }
      if (!mounted) return;
      if (warning != null) {
        // API 호출 보류. status 를 initial 로 돌려 ProcessingIndicator 숨김.
        state = state.copyWith(
          status: EditStatus.initial,
          angleWarning: warning,
        );
        return;
      }
    }

    try {
      state = state.copyWith(status: EditStatus.processing);
      final response = await _api.retouchPortrait(
        PortraitRetouchRequest(
          imageFile: source,
          backgroundColor: null, // 투명 배경으로 받아서 클라이언트에서 합성.
          preset: effectivePreset.key,
          // 서버 `retouch_level` 수신 — light|medium|korean.
          retouchLevel: state.retouchLevel.name,
        ),
      );
      // L2(AI 보정) 결과 → 클라이언트 결정적 프레이밍 (ML Kit 재검출 + crop/scale).
      // Gemini는 aspect ratio를 보장하지 않으므로 여기서 규격 픽셀에 맞춘다.
      _rawCutoutPng = response.pngBytes;
      final framed = await _framingService.frameForPreset(
        response.pngBytes,
        effectivePreset,
      );
      final composed = await _composeWithBackground(
        cutout: framed,
        bg: state.bgColor,
      );
      state = state.copyWith(
        status: EditStatus.ready,
        cutoutPng: framed,
        composedPng: composed,
      );
    } on ApiError catch (e) {
      state = state.copyWith(status: EditStatus.error, error: e);
    } catch (e) {
      state = state.copyWith(
        status: EditStatus.error,
        error: ApiError(code: ApiErrorCode.unknown, message: e.toString()),
      );
    }
  }

  /// 사용자가 측면 각도 경고를 보고도 "그래도 진행"을 선택한 경우.
  ///
  /// - `proceedDespiteWarning` 플래그를 true로 세팅하고 경고를 지운 뒤
  ///   `preparePortraitForPrint`를 재호출하여 정상 파이프라인 진입.
  /// - source가 없으면(버그 방지) no-op.
  Future<void> proceedAnyway() async {
    final src = state.sourceFile;
    if (src == null) return;
    if (state.angleWarning == null) return;
    state = state.copyWith(
      proceedDespiteWarning: true,
      clearAngleWarning: true,
    );
    await preparePortraitForPrint(src, preset: state.preset);
  }

  /// 경고 상태에서 "다시 선택"을 누르면 화면 측에서 라우팅하지만,
  /// 컨트롤러 상태도 깨끗이 초기화해야 재진입 시 이전 경고가 남지 않음.
  void clearAngleWarning() {
    state = state.copyWith(
      clearAngleWarning: true,
      proceedDespiteWarning: false,
    );
  }

  @Deprecated('Use preparePortraitForPrint instead.')
  Future<void> loadSourceAndProcess(File source, {PhotoPreset? preset}) {
    return preparePortraitForPrint(source, preset: preset);
  }

  /// 사용자가 배경색을 바꿨을 때. cutout이 있으면 즉시 재합성.
  Future<void> changeBackground(BackgroundColor color) async {
    state = state.copyWith(bgColor: color);
    final cutout = state.cutoutPng;
    if (cutout == null) return;
    final composed = await _composeWithBackground(cutout: cutout, bg: color);
    state = state.copyWith(composedPng: composed);
  }

  /// 사용자가 AI 보정 강도를 바꿨을 때. 프롬프트 자체가 달라지므로
  /// 서버 재호출이 필요하다 (클라이언트 합성만으로 해결 불가).
  /// 원본 파일이 아직 없거나(업로드 전) 동일 값이면 no-op.
  Future<void> changeRetouchLevel(RetouchLevel level) async {
    if (level == state.retouchLevel) return;
    state = state.copyWith(retouchLevel: level);
    final src = state.sourceFile;
    if (src == null) return;
    // preset 은 유지하고 보정 강도만 바꿔 재요청. `preparePortraitForPrint`
    // 내부에서 state.retouchLevel을 읽어 API에 실어보낸다.
    await preparePortraitForPrint(src, preset: state.preset);
  }

  /// 규격 변경. 원본 cutout이 있으면 새 preset으로 다시 프레이밍 → 합성.
  /// 원본이 없으면(테스트/재시도 경로) 현재 cutout으로 재합성만.
  Future<void> changePreset(PhotoPreset preset) async {
    state = state.copyWith(preset: preset);
    final raw = _rawCutoutPng;
    if (raw != null) {
      final framed = await _framingService.frameForPreset(raw, preset);
      if (!mounted) return;
      final composed = await _composeWithBackground(
        cutout: framed,
        bg: state.bgColor,
      );
      if (!mounted) return;
      state = state.copyWith(cutoutPng: framed, composedPng: composed);
      return;
    }
    final cutout = state.cutoutPng;
    if (cutout == null) return;
    final composed = await _composeWithBackground(
      cutout: cutout,
      bg: state.bgColor,
    );
    state = state.copyWith(composedPng: composed);
  }

  /// 위치/크기 조정 (미세 조정 슬라이더에서 호출).
  /// 슬라이더는 초당 수십 회 값이 흘러 들어오므로 상태만 즉시 반영하고,
  /// 재합성은 200ms debounce로 묶어 cutoutPng/bgColor/preset 기반으로 다시 실행한다.
  /// (cutout이 아직 없으면 `_recompose`가 내부에서 no-op 처리)
  void updateAdjustment({double? offsetX, double? offsetY, double? scale}) {
    state = state.copyWith(
      offsetX: offsetX ?? state.offsetX,
      offsetY: offsetY ?? state.offsetY,
      scale: scale ?? state.scale,
    );
    _adjustDebounce?.cancel();
    _adjustDebounce = Timer(const Duration(milliseconds: 200), _recompose);
  }

  /// 현재 state의 cutout/배경/조정값으로 composedPng를 다시 만든다.
  /// cutout이 없으면 조기 return — 업로드 전에 호출되어도 안전.
  Future<void> _recompose() async {
    final cutout = state.cutoutPng;
    if (cutout == null) return;
    final composed = await _composeWithBackground(
      cutout: cutout,
      bg: state.bgColor,
    );
    // compute 도중에 다른 작업으로 cutout이 사라졌을 수 있으므로 한 번 더 확인.
    if (!mounted) return;
    if (state.cutoutPng == null) return;
    state = state.copyWith(composedPng: composed);
  }

  /// Documents 폴더에 PNG로 저장. 실제 갤러리 저장은 Wave 3에서.
  /// 저장 직전 debounce가 아직 대기 중이면 flush — 슬라이더를 만지고 바로
  /// "저장"을 눌렀을 때 이전 프레임의 composedPng가 기록되는 걸 막는다.
  Future<void> save() async {
    if (_adjustDebounce?.isActive ?? false) {
      _adjustDebounce!.cancel();
      _adjustDebounce = null;
      await _recompose();
    }
    final composed = state.composedPng;
    if (composed == null) return;

    state = state.copyWith(status: EditStatus.saving);
    try {
      final dir = await getApplicationDocumentsDirectory();
      final filename =
          'photoid_${state.preset.key}_${DateTime.now().millisecondsSinceEpoch}.png';
      final path = '${dir.path}/$filename';
      await File(path).writeAsBytes(composed, flush: true);
      // TODO(wave3): gallery_saver 또는 photo_manager.saveImage로 OS 갤러리에 저장.
      state = state.copyWith(status: EditStatus.saved, savedPath: path);
    } catch (e) {
      state = state.copyWith(
        status: EditStatus.error,
        error: ApiError(code: ApiErrorCode.unknown, message: '저장 실패: $e'),
      );
    }
  }

  /// 오류 해제 후 다시 시도.
  Future<void> retry() async {
    final src = state.sourceFile;
    if (src == null) return;
    await preparePortraitForPrint(src);
  }

  // ─── 내부 이미지 합성 ────────────────────────────────────────────

  Future<Uint8List> _composeWithBackground({
    required Uint8List cutout,
    required BackgroundColor bg,
  }) {
    // 큰 PNG는 UI isolate에서 디코딩 금지 (PRD §5.3). compute로 분리.
    return compute(
      _composeIsolate,
      _ComposeArgs(
        cutout: cutout,
        hex: bg.hex,
        offsetX: state.offsetX,
        offsetY: state.offsetY,
        scale: state.scale,
      ),
    );
  }
}

class _ComposeArgs {
  final Uint8List cutout;
  final String hex;
  final double offsetX;
  final double offsetY;
  final double scale;

  const _ComposeArgs({
    required this.cutout,
    required this.hex,
    required this.offsetX,
    required this.offsetY,
    required this.scale,
  });
}

/// 별도 isolate에서 실행되는 배경 합성.
/// 투명 PNG를 선택된 솔리드 배경 위에 얹은 뒤 PNG로 다시 인코딩.
Uint8List _composeIsolate(_ComposeArgs args) {
  final decoded = img.decodePng(args.cutout);
  if (decoded == null) {
    // 디코드 실패 시 원본 그대로 반환 (UI가 그대로 표시).
    return args.cutout;
  }

  final hex = args.hex.replaceFirst('#', '');
  final r = int.parse(hex.substring(0, 2), radix: 16);
  final g = int.parse(hex.substring(2, 4), radix: 16);
  final b = int.parse(hex.substring(4, 6), radix: 16);

  final bg = img.Image(
    width: decoded.width,
    height: decoded.height,
    numChannels: 4,
  );
  img.fill(bg, color: img.ColorRgba8(r, g, b, 255));

  final effectiveScale = args.scale.clamp(0.5, 2.0);
  final scaled =
      effectiveScale == 1.0
          ? decoded
          : img.copyResize(
            decoded,
            width: (decoded.width * effectiveScale).round(),
            height: (decoded.height * effectiveScale).round(),
            interpolation: img.Interpolation.cubic,
          );

  final maxShiftX = (decoded.width * 0.15).round();
  final maxShiftY = (decoded.height * 0.15).round();
  final dstX =
      ((decoded.width - scaled.width) / 2).round() +
      (args.offsetX * maxShiftX).round();
  final dstY =
      ((decoded.height - scaled.height) / 2).round() +
      (args.offsetY * maxShiftY).round();

  final composed = img.compositeImage(bg, scaled, dstX: dstX, dstY: dstY);
  return Uint8List.fromList(img.encodePng(composed));
}

final editorControllerProvider =
    StateNotifierProvider<EditorController, EditState>((ref) {
      final api = ref.watch(photoIdApiClientProvider);
      return EditorController(api);
    });
