import 'package:data_layer/data_layer.dart';
import 'package:equatable/equatable.dart';

/// {@template Filter}
/// Interface for filters on requests for data which will be applied inside
/// [Source] objects.
/// {@endtemplate}
abstract class Filter {
  /// {@macro Filter}
  const Filter();

  /// Deserializes this [Filter] for full-stack Dart endpoints.
  // ignore: avoid_unused_constructor_parameters
  factory Filter.fromJson(Json data) => throw UnimplementedError();

  /// Variant of [hashCode] with persistent Ids across application launches.
  CacheKey get cacheKey;

  /// Serializes this [Filter] full-stack Dart endpoints.
  Json toJson();

  /// Query parameters form of this filter to be included in an [ApiRequest] and
  /// applied by the server.
  Params toParams();
}

/// Opt-in [Filter] mixin/interface for filters that can also be evaluated
/// client-side against cached items when using [RequestType.allLocal].
///
/// Server-only filters should continue implementing only [Filter]; passing a
/// non-[LocalFilter] with [RequestType.allLocal] triggers a debug assertion so
/// filters are never silently ignored.
abstract interface class LocalFilter<T> implements Filter {
  /// Returns `true` if [item] satisfies this filter.
  bool matches(T item);
}

/// Flavors of combination logic for multiple filters.
enum BooleanLogic {
  /// All filters must apply.
  and,

  /// Either filter must apply.
  or,
}

/// {@template ComboFilter}
/// Specialized filter meant to combine multiple children filters.
/// {@endtemplate}
// ignore: deprecated_member_use
class ComboFilter extends Filter with EquatableMixin {
  /// {@macro ComboFilter}
  const ComboFilter(this.children, this.logic);

  /// Nested filters to be evaluated.
  final List<Filter> children;

  /// Governing logic for how many of [children] must pass.
  final BooleanLogic logic;

  @override
  CacheKey get cacheKey =>
      '${logic.name}--${children.map<String>((c) => c.cacheKey).join('-')}';

  @override
  List<Object?> get props => [logic, ...children];

  @override
  Json toJson() => throw UnimplementedError(
    'ComboFilter.toJson() must be implemented within subclasses if a '
    'ComboFilter is to be used in a remote Source.',
  );

  @override
  Params toParams() => toJson().map<String, String>(
    (key, value) => MapEntry(key, value.toString()),
  );
}
