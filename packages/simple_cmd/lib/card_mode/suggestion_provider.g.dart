// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'suggestion_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CardSuggestions)
const cardSuggestionsProvider = CardSuggestionsProvider._();

final class CardSuggestionsProvider
    extends $NotifierProvider<CardSuggestions, SuggestionState> {
  const CardSuggestionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cardSuggestionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cardSuggestionsHash();

  @$internal
  @override
  CardSuggestions create() => CardSuggestions();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SuggestionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SuggestionState>(value),
    );
  }
}

String _$cardSuggestionsHash() => r'54893f3c025559705c19de9de05d02bb34bfda4e';

abstract class _$CardSuggestions extends $Notifier<SuggestionState> {
  SuggestionState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final created = build();
    final ref = this.ref as $Ref<SuggestionState, SuggestionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SuggestionState, SuggestionState>,
              SuggestionState,
              Object?,
              Object?
            >;
    element.handleValue(ref, created);
  }
}
