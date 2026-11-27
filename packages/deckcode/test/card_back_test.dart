import 'package:deckcode/app/settings_provider.dart';
import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the chosen card back is saved and reprints every deck', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(settingsProvider, (_, _) {});
    addTearDown(() => CardBack.current.value = CardBack.lattice);

    var repaints = 0;
    void count() => repaints++;
    CardBack.current.addListener(count);
    addTearDown(() => CardBack.current.removeListener(count));

    // Let the saved settings load first, or they land after the change.
    while (container.read(settingsProvider).isLoading) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    repaints = 0;
    container.read(settingsProvider.notifier).setCardBack(CardBack.deco);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(settingsProvider).cardBack, CardBack.deco);
    expect(CardBack.current.value, CardBack.deco);
    expect(repaints, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('settings_card_back'), CardBack.deco.index);

    // Previews keep their own design; table cards follow the setting.
    expect(
      CardBackPainter(
        design: CardBack.harbour,
      ).shouldRepaint(CardBackPainter(design: CardBack.deco)),
      isTrue,
    );
  });
}
