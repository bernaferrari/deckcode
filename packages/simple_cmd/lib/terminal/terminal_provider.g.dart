// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'terminal_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(Terminal)
final terminalProvider = TerminalProvider._();

final class TerminalProvider
    extends $NotifierProvider<Terminal, TerminalState> {
  TerminalProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'terminalProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$terminalHash();

  @$internal
  @override
  Terminal create() => Terminal();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TerminalState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TerminalState>(value),
    );
  }
}

String _$terminalHash() => r'4ca8bf87dd82175e2e943173880e19d392e3d7b3';

abstract class _$Terminal extends $Notifier<TerminalState> {
  TerminalState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TerminalState, TerminalState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TerminalState, TerminalState>,
              TerminalState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
