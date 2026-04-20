import 'package:flutter/material.dart';

/// 위치/크기 미세 조정 슬라이더. 바텀시트에서 호출.
class CropAdjuster extends StatefulWidget {
  final double offsetX;
  final double offsetY;
  final double scale;
  final void Function({double? offsetX, double? offsetY, double? scale})
      onChanged;

  const CropAdjuster({
    super.key,
    required this.offsetX,
    required this.offsetY,
    required this.scale,
    required this.onChanged,
  });

  @override
  State<CropAdjuster> createState() => _CropAdjusterState();
}

class _CropAdjusterState extends State<CropAdjuster> {
  late double _x = widget.offsetX;
  late double _y = widget.offsetY;
  late double _s = widget.scale;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _row('가로 위치', _x, -1, 1, (v) {
              setState(() => _x = v);
              widget.onChanged(offsetX: v);
            }),
            _row('세로 위치', _y, -1, 1, (v) {
              setState(() => _y = v);
              widget.onChanged(offsetY: v);
            }),
            _row('크기', _s, 0.5, 2, (v) {
              setState(() => _s = v);
              widget.onChanged(scale: v);
            }),
          ],
        ),
      ),
    );
  }

  Widget _row(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 56,
          child: Text(
            value.toStringAsFixed(2),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
