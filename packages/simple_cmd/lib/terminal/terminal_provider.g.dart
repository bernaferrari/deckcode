// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'terminal_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(Terminal)
const terminalProvider = TerminalProvider._();

final class TerminalProvider
    extends $NotifierProvider<Terminal, TerminalState> {
  const TerminalProvider._()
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

String _$terminalHash() => r'def4330ad5593aaa30ad287dba224feae89bd17c';

abstract class _$Terminal extends $Notifier<TerminalState> {
  TerminalState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final created = build();
    final ref = this.ref as $Ref<TerminalState, TerminalState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TerminalState, TerminalState>,
              TerminalState,
              Object?,
              Object?
            >;
    element.handleValue(ref, created);
  }
}
