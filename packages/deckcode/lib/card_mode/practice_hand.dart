import 'package:acp_client/acp_client.dart' show DemoAgentAdapter;
import 'hand_preview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/app_type.dart';
import '../theme/deck_icons.dart';
import 'card_visuals.dart';
import 'playing_card.dart';
import 'table_provider.dart';

/// One sample hand. Inspecting the sample never changes the real selection.
class PracticeHand extends ConsumerStatefulWidget {
  const PracticeHand({super.key});
  @override
  ConsumerState<PracticeHand> createState() => _PracticeHandState();
}

class _PracticeHandState extends ConsumerState<PracticeHand> {
  int? _pinned;
  int? _hover;
  static const _steps = [
    'Read the sample diff to find the changed delivery rule.',
    'Include carts worth exactly \$50 in free delivery.',
    'Test just below, at and just above the threshold.',
  ];
  @override
  Widget build(BuildContext context) {
    final index = _hover ?? _pinned;
    final table = ref.read(cardTableControllerProvider);
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 680,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'PRACTICE HAND',
                style: AppType.mono(
                  size: 12,
                  letterSpacing: 2,
                  color: CardVisuals.gold,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Someone broke checkout.',
                style: AppType.serif(
                  size: 39,
                  letterSpacing: -1,
                  color: CardVisuals.chalk,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                r'Free delivery starts at $50. Why does a $50 cart still pay $5?',
                style: AppType.sans(size: 17, color: CardVisuals.chalk),
              ),
              const SizedBox(height: 38),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, card)
                      in CardTableNotifier.checkoutCards.indexed)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        9,
                        i == 1 ? 0 : 12,
                        9,
                        i == 1 ? 12 : 0,
                      ),
                      child: Transform.rotate(
                        angle: (i - 1) * .085,
                        child: PlayingCard(
                          card: card,
                          isHovered: index == i,
                          onHover: () => setState(() => _hover = i),
                          onHoverExit: () {
                            if (_hover == i) setState(() => _hover = null);
                          },
                          onTap: () =>
                              setState(() => _pinned = _pinned == i ? null : i),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Semantics(
                liveRegion: true,
                child: Text(
                  index == null
                      ? 'Read the diff, fix the bug and check the result.'
                      : _steps[index],
                  style: AppType.sans(size: 15, color: CardVisuals.chalk),
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: CardVisuals.stock,
                  foregroundColor: CardVisuals.inkBlack,
                  minimumSize: const Size(202, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const DeckIcon(DeckGlyph.play, size: 16),
                onPressed: table.playCheckout,
                label: Text(
                  'Play checkout demo',
                  style: AppType.sans(size: 15, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    'Local simulation. No files change.',
                    style: AppType.sans(
                      size: 13,
                      color: CardVisuals.chalkMuted,
                    ),
                  ),
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => HandPreview(
                        table: CardTableState(
                          hand: CardTableNotifier.checkoutCards,
                          selectedCardIds: [
                            for (final card in CardTableNotifier.checkoutCards)
                              card.id,
                          ],
                        ),
                        note: DemoAgentAdapter.checkoutNote,
                        practice: true,
                      ),
                    ),
                    child: Text(
                      'Preview requests',
                      style: AppType.sans(size: 14, color: CardVisuals.chalk),
                    ),
                  ),
                  TextButton(
                    onPressed: table.dismissPractice,
                    child: Text(
                      'Skip demo',
                      style: AppType.sans(size: 14, color: CardVisuals.chalk),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
