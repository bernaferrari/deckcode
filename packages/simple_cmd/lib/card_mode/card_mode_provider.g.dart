// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'card_mode_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CardMode)
final cardModeProvider = CardModeProvider._();

final class CardModeProvider extends $NotifierProvider<CardMode, bool> {
  CardModeProvider._()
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

String _$cardModeHash() => r'd65b2b78179e5fd4baf575ed09fa0ff99648a955';

abstract class _$CardMode extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
