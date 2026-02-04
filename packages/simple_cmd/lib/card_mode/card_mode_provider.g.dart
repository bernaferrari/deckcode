// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'card_mode_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CardMode)
const cardModeProvider = CardModeProvider._();

final class CardModeProvider extends $NotifierProvider<CardMode, bool> {
  const CardModeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cardModeProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cardModeHash();

  @$internal
  @override
  CardMode create() => CardMode();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$cardModeHash() => r'1483095f8d26fd51f6fc3bfa4d4679d8a492602b';

abstract class _$CardMode extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  void runBuild() {
    final created = build();
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    element.handleValue(ref, created);
  }
}
