// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'card_queue_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CardQueue)
final cardQueueProvider = CardQueueProvider._();

final class CardQueueProvider
    extends $NotifierProvider<CardQueue, CardQueueState> {
  CardQueueProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cardQueueProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cardQueueHash();

  @$internal
  @override
  CardQueue create() => CardQueue();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CardQueueState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CardQueueState>(value),
    );
  }
}

String _$cardQueueHash() => r'97585a0b1b2cd225eebfb244f09c9cbcda9f49c0';

abstract class _$CardQueue extends $Notifier<CardQueueState> {
  CardQueueState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CardQueueState, CardQueueState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CardQueueState, CardQueueState>,
              CardQueueState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
