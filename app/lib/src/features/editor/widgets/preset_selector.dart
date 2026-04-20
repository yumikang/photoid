import 'package:flutter/material.dart';

import '../models/photo_preset.dart';

/// 규격 선택 바텀시트 (반명함/주민·여권/명함 포함). 국가별로 섹션 분리.
class PresetSelector extends StatelessWidget {
  final PhotoPreset current;
  final ValueChanged<PhotoPreset> onSelected;

  const PresetSelector({
    super.key,
    required this.current,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final kr = kSupportedPresets.where((p) => p.country == 'KR').toList();
    final jp = kSupportedPresets.where((p) => p.country == 'JP').toList();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionTitle(context, '한국'),
            ...kr.map((p) => _tile(context, p)),
            const Divider(height: 24),
            _sectionTitle(context, '일본'),
            ...jp.map((p) => _tile(context, p)),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
        child: Text(
          title,
          style: Theme.of(context).textTheme.labelLarge,
        ),
      );

  Widget _tile(BuildContext context, PhotoPreset preset) {
    final selected = preset == current;
    return ListTile(
      title: Text(preset.label),
      subtitle: Text('${preset.mmW} × ${preset.mmH} mm · ${preset.dpi} DPI'),
      trailing: selected
          ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
          : null,
      onTap: () => onSelected(preset),
    );
  }
}
