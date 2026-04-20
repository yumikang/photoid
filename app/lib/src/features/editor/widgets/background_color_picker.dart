import 'package:flutter/material.dart';

import '../models/edit_state.dart';

/// 5개 배경색 프리셋 팔레트. 44×44 최소 터치 영역 준수.
class BackgroundColorPicker extends StatelessWidget {
  final BackgroundColor current;
  final ValueChanged<BackgroundColor> onChanged;

  const BackgroundColorPicker({
    super.key,
    required this.current,
    required this.onChanged,
  });

  Color _parse(String hex) {
    final h = hex.replaceFirst('#', '');
    return Color(int.parse('FF$h', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: BackgroundColor.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final bg = BackgroundColor.values[i];
          final selected = bg == current;
          return Semantics(
            label: '배경색 ${bg.label}',
            button: true,
            selected: selected,
            child: InkWell(
              borderRadius: BorderRadius.circular(32),
              onTap: () => onChanged(bg),
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: _parse(bg.hex),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? Theme.of(context).colorScheme.primary
                        : Colors.black12,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, color: Colors.black54)
                    : null,
              ),
            ),
          );
        },
      ),
    );
  }
}
