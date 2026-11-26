/// One choice inside an [AcpConfigOption], such as a single model.
class AcpConfigValue {
  final String value;
  final String name;
  final String? description;

  /// Set when the agent groups its choices (e.g. by provider).
  final String? group;

  const AcpConfigValue({
    required this.value,
    required this.name,
    this.description,
    this.group,
  });
}

/// A session setting the agent lets the user change: the model, how hard it
/// thinks, its mode, and so on.
///
/// Covers ACP session config options (`configOptions`, changed with
/// `session/set_config_option`) and the older `models` field (changed with
/// `session/set_model`).
class AcpConfigOption {
  final String id;
  final String name;

  /// `model`, `thought_level`, `mode`, or anything else the agent uses.
  final String? category;
  final String? description;
  final String currentValue;
  final List<AcpConfigValue> values;

  /// Came from the older `models` field; set with `session/set_model`.
  final bool legacyModel;

  const AcpConfigOption({
    required this.id,
    required this.name,
    required this.currentValue,
    required this.values,
    this.category,
    this.description,
    this.legacyModel = false,
  });

  AcpConfigValue? get current =>
      values.where((v) => v.value == currentValue).firstOrNull;

  AcpConfigOption withValue(String value) => AcpConfigOption(
    id: id,
    name: name,
    currentValue: value,
    values: values,
    category: category,
    description: description,
    legacyModel: legacyModel,
  );

  /// Reads `configOptions` from a `session/new` result or a
  /// `config_option_update`. Only `select` options are kept.
  static List<AcpConfigOption> parseList(Object? raw) {
    if (raw is! List) return const [];
    final out = <AcpConfigOption>[];
    for (final o in raw) {
      if (o is! Map) continue;
      final type = o['type']?.toString() ?? 'select';
      if (type != 'select') continue;
      final values = <AcpConfigValue>[];
      for (final v in (o['options'] as List?) ?? const []) {
        if (v is! Map) continue;
        if (v['options'] is List) {
          final group = v['name']?.toString() ?? v['group']?.toString();
          for (final inner in v['options'] as List) {
            if (inner is Map) values.add(_value(inner, group));
          }
        } else {
          values.add(_value(v, null));
        }
      }
      if (values.isEmpty) continue;
      out.add(
        AcpConfigOption(
          id: o['id'].toString(),
          name: o['name']?.toString() ?? o['id'].toString(),
          category: o['category']?.toString(),
          description: o['description']?.toString(),
          currentValue: o['currentValue']?.toString() ?? values.first.value,
          values: values,
        ),
      );
    }
    return out;
  }

  static AcpConfigValue _value(Map v, String? group) => AcpConfigValue(
    value: v['value'].toString(),
    name: v['name']?.toString() ?? v['value'].toString(),
    description: v['description']?.toString(),
    group: group,
  );

  /// Reads the older `models: {availableModels, currentModelId}` shape.
  static AcpConfigOption? parseLegacyModels(Object? raw) {
    if (raw is! Map) return null;
    final values = [
      for (final m in (raw['availableModels'] as List?) ?? const [])
        if (m is Map)
          AcpConfigValue(
            value: m['modelId'].toString(),
            name: m['name']?.toString() ?? m['modelId'].toString(),
            description: m['description']?.toString(),
          ),
    ];
    if (values.isEmpty) return null;
    return AcpConfigOption(
      id: 'model',
      name: 'Model',
      category: 'model',
      currentValue: raw['currentModelId']?.toString() ?? values.first.value,
      values: values,
      legacyModel: true,
    );
  }
}

/// An agent whose session settings can be read and changed.
abstract interface class AcpConfigurable {
  List<AcpConfigOption> get configOptions;

  Future<void> setConfigOption(String id, String value);
}
