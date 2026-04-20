import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../editor/models/photo_preset.dart';
import '../home/widgets/home_tab_bar.dart';
import 'widgets/country_segmented.dart';
import 'widgets/spec_preset_card.dart';

/// 국가 탭(KR/JP) + 규격 그리드 → "촬영" / "갤러리에서 선택" 진입 버튼.
///
/// Pencil frame `CNUjX` ("2. Spec Selection") 대응. 선택된 preset 은
/// `/camera` 또는 `/gallery` 라우트 `extra` 로 전달한다. 이는 기존 라우팅
/// 계약 (router.dart) 과 동일.
class SpecSelectScreen extends ConsumerStatefulWidget {
  const SpecSelectScreen({super.key});

  @override
  ConsumerState<SpecSelectScreen> createState() => _SpecSelectScreenState();
}

class _SpecSelectScreenState extends ConsumerState<SpecSelectScreen> {
  String _country = 'KR';
  PhotoPreset? _selected;
  int _tabIndex = 0;

  List<PhotoPreset> _presetsFor(String country) {
    return kSupportedPresets.where((p) => p.country == country).toList();
  }

  @override
  Widget build(BuildContext context) {
    final presets = _presetsFor(_country);

    return Scaffold(
      backgroundColor: HomeDesignTokens.surfacePrimary,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: _HeaderRow(
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/');
                  }
                },
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: CountrySegmentedControl(
                value: _country,
                onChanged: (c) {
                  setState(() {
                    _country = c;
                    // 탭 전환 시 선택 해제 — 다른 국가의 preset 이 잘못
                    // 전달되지 않도록.
                    _selected = null;
                  });
                },
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: _PresetGrid(
                  presets: presets,
                  selected: _selected,
                  onSelected: (p) => setState(() => _selected = p),
                ),
              ),
            ),
            _ActionBar(
              selected: _selected,
              onGallery: _selected == null
                  ? null
                  : () => context.go('/gallery', extra: _selected),
              onCamera: _selected == null
                  ? null
                  : () => context.go('/camera', extra: _selected),
            ),
          ],
        ),
      ),
      bottomNavigationBar: HomeBottomTabBar(
        currentIndex: _tabIndex,
        onTap: (i) => setState(() => _tabIndex = i),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _BackButton(onPressed: onBack),
        const SizedBox(width: 12),
        const Text(
          '규격 선택',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: HomeDesignTokens.foregroundPrimary,
          ),
        ),
      ],
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '뒤로 가기',
      child: Material(
        color: HomeDesignTokens.surfaceSecondary,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: const SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              Icons.arrow_back,
              size: 20,
              color: HomeDesignTokens.foregroundPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetGrid extends StatelessWidget {
  const _PresetGrid({
    required this.presets,
    required this.selected,
    required this.onSelected,
  });

  final List<PhotoPreset> presets;
  final PhotoPreset? selected;
  final ValueChanged<PhotoPreset> onSelected;

  @override
  Widget build(BuildContext context) {
    // 디자인은 2-column 그리드, gap 12. GridView 가 아닌 GridView.builder 대신
    // Wrap 으로 가면 카드 높이가 컨텐츠에 맞춰 자연스럽게 맞춰지지 않아
    // (두 카드 높이가 텍스트 길이에 따라 달라질 수 있음),
    // 각 Row 를 IntrinsicHeight + Expanded 로 구성해 두 카드 높이를 일치시킨다.
    final rows = <Widget>[];
    for (var i = 0; i < presets.length; i += 2) {
      final left = presets[i];
      final right = (i + 1 < presets.length) ? presets[i + 1] : null;
      rows.add(
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SpecPresetCard(
                    name: _shortName(left),
                    dimensionText: '${left.mmW} × ${left.mmH}mm',
                    icon: _iconFor(left),
                    selected: left == selected,
                    onTap: () => onSelected(left),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: right == null
                      ? const SizedBox.shrink()
                      : SpecPresetCard(
                          name: _shortName(right),
                          dimensionText: '${right.mmW} × ${right.mmH}mm',
                          icon: _iconFor(right),
                          selected: right == selected,
                          onTap: () => onSelected(right),
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  /// 디자인에서는 "여권", "주민등록증", "반명함" 처럼 짧은 라벨을 쓰므로
  /// preset.type 기준으로 축약한다.
  String _shortName(PhotoPreset p) {
    switch (p.type) {
      case 'passport':
        return '여권';
      case 'id':
        return '주민등록증';
      case 'half':
        return '반명함';
      case 'businesscard':
        return '명함';
      case 'visa':
        return '비자';
      case 'mynumber':
        return '마이넘버';
      case 'resume':
        return '이력서';
      default:
        return p.label;
    }
  }

  IconData _iconFor(PhotoPreset p) {
    switch (p.type) {
      case 'passport':
      case 'id':
      case 'mynumber':
        return Icons.badge_outlined;
      case 'resume':
      case 'half':
        return Icons.description_outlined;
      case 'visa':
        return Icons.flight_takeoff_outlined;
      case 'businesscard':
        return Icons.contact_mail_outlined;
      default:
        return Icons.badge_outlined;
    }
  }
}

/// 선택된 preset 이 있을 때만 "촬영" / "갤러리" 진입 버튼을 활성화.
///
/// 디자인의 contentWrap 아래에는 별도 액션 바가 보이지 않지만, 선택 후
/// "다음" 진입을 위해 기존 라우팅 계약 (preset → /camera or /gallery) 을
/// 유지해야 하므로 하단 고정 영역으로 남겨둔다. 디자인 tabBar 는 그 아래
/// bottomNavigationBar 슬롯으로 분리.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.selected,
    required this.onGallery,
    required this.onCamera,
  });

  final PhotoPreset? selected;
  final VoidCallback? onGallery;
  final VoidCallback? onCamera;

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      offset: selected == null ? const Offset(0, 1) : Offset.zero,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: selected == null ? 0 : 1,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: HomeDesignTokens.surfacePrimary,
            border: Border(top: BorderSide(color: Color(0x14000000))),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: onGallery,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HomeDesignTokens.foregroundPrimary,
                      side: const BorderSide(color: Color(0xFFDDDDDD)),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: const Icon(Icons.photo_library_outlined, size: 20),
                    label: const Text('갤러리'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: onCamera,
                    style: FilledButton.styleFrom(
                      backgroundColor: HomeDesignTokens.accentPrimary,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: const Icon(Icons.camera_alt_outlined, size: 20),
                    label: const Text('촬영'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
