import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

/// 갤러리 선택 결과. UI는 이 값을 받아 편집 화면으로 이동.
class GalleryPickResult {
  final File file;
  final String? mimeType;
  const GalleryPickResult({required this.file, this.mimeType});
}

/// 갤러리 선택 로직. wechat_assets_picker ^9.5 래퍼.
class GalleryController {
  /// 단일 이미지 선택. iOS 14+ Limited Access는 picker 내부에서 처리됨.
  /// 취소/실패 시 null 반환.
  Future<GalleryPickResult?> pickSingleImage(BuildContext context) async {
    // 권한 사전 확인. Limited/Authorized/NotDetermined 모두 picker가 UI를 띄워준다.
    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.hasAccess) {
      return null;
    }

    if (!context.mounted) return null;
    final assets = await AssetPicker.pickAssets(
      context,
      pickerConfig: const AssetPickerConfig(
        maxAssets: 1,
        requestType: RequestType.image,
        // 단일 선택 시 미리보기 없이 즉시 반환 (WeChat 추천 UX).
        specialPickerType: SpecialPickerType.noPreview,
      ),
    );

    if (assets == null || assets.isEmpty) return null;
    final asset = assets.first;

    // `AssetEntity.file`은 HEIC → JPEG 자동 변환 (iOS). Android는 원본 파일.
    final file = await asset.file;
    if (file == null) return null;

    return GalleryPickResult(
      file: file,
      mimeType: await asset.mimeTypeAsync,
    );
  }
}

final galleryControllerProvider = Provider<GalleryController>((ref) {
  return GalleryController();
});
