import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/face_validation.dart';
import '../services/face_detector_service.dart';

/// Riverpod 상태. UI가 watch하는 단일 객체.
@immutable
class CameraState {
  const CameraState({
    required this.status,
    this.controller,
    this.validation = const FaceValidation.empty(),
    this.flashMode = FlashMode.off,
    this.isFrontCamera = true,
    this.errorMessage,
  });

  final CameraStatus status;
  final CameraController? controller;
  final FaceValidation validation;
  final FlashMode flashMode;
  final bool isFrontCamera;
  final String? errorMessage;

  bool get isReady =>
      status == CameraStatus.ready && controller?.value.isInitialized == true;

  CameraState copyWith({
    CameraStatus? status,
    CameraController? controller,
    FaceValidation? validation,
    FlashMode? flashMode,
    bool? isFrontCamera,
    Object? errorMessage = _sentinel,
  }) {
    return CameraState(
      status: status ?? this.status,
      controller: controller ?? this.controller,
      validation: validation ?? this.validation,
      flashMode: flashMode ?? this.flashMode,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      errorMessage:
          errorMessage == _sentinel ? this.errorMessage : errorMessage as String?,
    );
  }
}

const _sentinel = Object();

enum CameraStatus { idle, initializing, ready, permissionDenied, error }

final cameraNotifierProvider =
    NotifierProvider.autoDispose<CameraNotifier, CameraState>(CameraNotifier.new);

class CameraNotifier extends AutoDisposeNotifier<CameraState> {
  List<CameraDescription> _cameras = const [];
  final FaceDetectorService _faceService = FaceDetectorService();
  bool _streaming = false;

  @override
  CameraState build() {
    ref.onDispose(_cleanup);
    return const CameraState(status: CameraStatus.idle);
  }

  Future<void> initialize() async {
    if (state.status == CameraStatus.initializing ||
        state.status == CameraStatus.ready) {
      return;
    }
    state = state.copyWith(status: CameraStatus.initializing, errorMessage: null);

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        state = state.copyWith(
          status: CameraStatus.error,
          errorMessage: 'no_camera',
        );
        return;
      }
      await _bindCamera(preferFront: true);
    } on CameraException catch (e) {
      // iOS/Android 모두 권한 거부는 CameraException으로 전달됨.
      final denied = e.code.contains('Permission') || e.code == 'CameraAccessDenied';
      state = state.copyWith(
        status: denied ? CameraStatus.permissionDenied : CameraStatus.error,
        errorMessage: e.description ?? e.code,
      );
    }
  }

  Future<void> _bindCamera({required bool preferFront}) async {
    final desc = _pickCamera(preferFront: preferFront);
    final controller = CameraController(
      desc,
      ResolutionPreset.veryHigh,
      enableAudio: false,
      // ML Kit 호환: Android는 nv21, iOS는 bgra8888만 단일-plane 변환 가능.
      imageFormatGroup:
          Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
    );

    await controller.initialize();
    // iPad 크롭/회전 이슈 방지.
    await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);

    state = state.copyWith(
      controller: controller,
      status: CameraStatus.ready,
      isFrontCamera: desc.lensDirection == CameraLensDirection.front,
      flashMode: FlashMode.off,
    );

    await _startStream(controller, desc);
  }

  CameraDescription _pickCamera({required bool preferFront}) {
    final target = preferFront
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    return _cameras.firstWhere(
      (c) => c.lensDirection == target,
      orElse: () => _cameras.first,
    );
  }

  Future<void> _startStream(
    CameraController controller,
    CameraDescription desc,
  ) async {
    if (_streaming) return;
    _streaming = true;
    await controller.startImageStream((image) async {
      final res = await _faceService.analyze(
        image: image,
        description: desc,
        deviceOrientation: DeviceOrientation.portraitUp,
        previewSize: controller.value.previewSize ?? Size.zero,
      );
      if (res != null && state.controller == controller) {
        state = state.copyWith(validation: res);
      }
    });
  }

  Future<void> _stopStream() async {
    final c = state.controller;
    if (!_streaming || c == null) return;
    _streaming = false;
    if (c.value.isStreamingImages) {
      await c.stopImageStream();
    }
  }

  Future<void> toggleLens() async {
    if (!state.isReady || _cameras.length < 2) return;
    final old = state.controller;
    await _stopStream();
    await old?.dispose();
    state = state.copyWith(
      status: CameraStatus.initializing,
      controller: null,
    );
    await _bindCamera(preferFront: !state.isFrontCamera);
  }

  Future<void> cycleFlash() async {
    final c = state.controller;
    if (c == null) return;
    const order = [FlashMode.off, FlashMode.auto, FlashMode.always, FlashMode.torch];
    final next = order[(order.indexOf(state.flashMode) + 1) % order.length];
    await c.setFlashMode(next);
    state = state.copyWith(flashMode: next);
  }

  /// 사진 촬영. 스트림을 일시 중지하고 XFile을 반환.
  Future<XFile?> capture() async {
    final c = state.controller;
    if (c == null || !c.value.isInitialized) return null;
    await _stopStream();
    try {
      return await c.takePicture();
    } finally {
      // 실패해도 스트림 복구 (촬영 취소/재시도 고려).
      if (state.controller == c && c.value.isInitialized) {
        await _startStream(c, c.description);
      }
    }
  }

  // --- 라이프사이클 연결 (CameraScreen의 didChangeAppLifecycleState). ---

  Future<void> onPause() async {
    final c = state.controller;
    if (c == null) return;
    await _stopStream();
    await c.dispose();
    state = state.copyWith(controller: null, status: CameraStatus.idle);
  }

  Future<void> onResume() async {
    if (state.status == CameraStatus.ready) return;
    await initialize();
  }

  Future<void> _cleanup() async {
    await _stopStream();
    await state.controller?.dispose();
    await _faceService.dispose();
  }
}
