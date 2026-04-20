import 'dart:io';

import 'package:flutter/material.dart';

import 'home_tab_bar.dart';

/// 최근 편집 카드 한 장. Pencil `iUgYO/1jXZp/P8w5H` 에 대응.
///
/// - 상단: 썸네일 이미지 영역 (파일이 존재하면 표시, 없으면 플레이스홀더).
/// - 하단: 라벨 (preset 한글명) + 날짜 (MM.dd).
class RecentEditCard extends StatelessWidget {
  const RecentEditCard({
    super.key,
    required this.label,
    required this.date,
    required this.backgroundTint,
    this.thumbnailPath,
    this.onTap,
  });

  final String label;
  final String date;
  final Color backgroundTint;
  final String? thumbnailPath;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: '$label, $date',
      child: Material(
        color: HomeDesignTokens.surfaceSecondary,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            height: 180,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A000000),
                  offset: Offset(0, 1),
                  blurRadius: 2,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    color: backgroundTint,
                    alignment: Alignment.topLeft,
                    padding: const EdgeInsets.only(left: 55, top: 40),
                    child: _thumbnail(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: HomeDesignTokens.foregroundPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        date,
                        style: const TextStyle(
                          fontFamily: 'Geist Mono',
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          color: HomeDesignTokens.foregroundMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _thumbnail() {
    final path = thumbnailPath;
    if (path != null && path.isNotEmpty) {
      final file = File(path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Image.file(
            file,
            width: 32,
            height: 32,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _placeholderIcon(),
          ),
        );
      }
    }
    return _placeholderIcon();
  }

  Widget _placeholderIcon() {
    return const Icon(
      Icons.person_outline,
      size: 32,
      color: HomeDesignTokens.foregroundMuted,
    );
  }
}
