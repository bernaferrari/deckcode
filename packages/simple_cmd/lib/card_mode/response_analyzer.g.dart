// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'response_analyzer.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Provider for the response analyzer

@ProviderFor(responseAnalyzer)
const responseAnalyzerProvider = ResponseAnalyzerProvider._();

/// Provider for the response analyzer

final class ResponseAnalyzerProvider
    extends
        $FunctionalProvider<
          ResponseAnalyzer,
          ResponseAnalyzer,
          ResponseAnalyzer
        >
    with $Provider<ResponseAnalyzer> {
  /// Provider for the response analyzer
  const ResponseAnalyzerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'responseAnalyzerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$responseAnalyzerHash();

  @$internal
  @override
  $ProviderElement<ResponseAnalyzer> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ResponseAnalyzer create(Ref ref) {
    return responseAnalyzer(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ResponseAnalyzer value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ResponseAnalyzer>(value),
    );
  }
}

String _$responseAnalyzerHash() => r'720b594eb844f7fde50eeb3e9e1947cece135c08';
