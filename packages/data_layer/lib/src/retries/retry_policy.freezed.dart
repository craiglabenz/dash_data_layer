// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'retry_policy.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$RetryEvent<T> {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RetryEvent<T>);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'RetryEvent<$T>()';
}


}

/// @nodoc
class $RetryEventCopyWith<T,$Res>  {
$RetryEventCopyWith(RetryEvent<T> _, $Res Function(RetryEvent<T>) __);
}


/// Adds pattern-matching-related methods to [RetryEvent].
extension RetryEventPatterns<T> on RetryEvent<T> {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( RetryQueuedEvent<T> value)?  queued,TResult Function( RetryReconnectingEvent<T> value)?  reconnecting,TResult Function( RetryTriggeredEvent<T> value)?  triggered,TResult Function( RetryCompletedEvent<T> value)?  completed,TResult Function( RetryClearedEvent<T> value)?  cleared,required TResult orElse(),}){
final _that = this;
switch (_that) {
case RetryQueuedEvent() when queued != null:
return queued(_that);case RetryReconnectingEvent() when reconnecting != null:
return reconnecting(_that);case RetryTriggeredEvent() when triggered != null:
return triggered(_that);case RetryCompletedEvent() when completed != null:
return completed(_that);case RetryClearedEvent() when cleared != null:
return cleared(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( RetryQueuedEvent<T> value)  queued,required TResult Function( RetryReconnectingEvent<T> value)  reconnecting,required TResult Function( RetryTriggeredEvent<T> value)  triggered,required TResult Function( RetryCompletedEvent<T> value)  completed,required TResult Function( RetryClearedEvent<T> value)  cleared,}){
final _that = this;
switch (_that) {
case RetryQueuedEvent():
return queued(_that);case RetryReconnectingEvent():
return reconnecting(_that);case RetryTriggeredEvent():
return triggered(_that);case RetryCompletedEvent():
return completed(_that);case RetryClearedEvent():
return cleared(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( RetryQueuedEvent<T> value)?  queued,TResult? Function( RetryReconnectingEvent<T> value)?  reconnecting,TResult? Function( RetryTriggeredEvent<T> value)?  triggered,TResult? Function( RetryCompletedEvent<T> value)?  completed,TResult? Function( RetryClearedEvent<T> value)?  cleared,}){
final _that = this;
switch (_that) {
case RetryQueuedEvent() when queued != null:
return queued(_that);case RetryReconnectingEvent() when reconnecting != null:
return reconnecting(_that);case RetryTriggeredEvent() when triggered != null:
return triggered(_that);case RetryCompletedEvent() when completed != null:
return completed(_that);case RetryClearedEvent() when cleared != null:
return cleared(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( Operation<T> operation,  FailureReason reason)?  queued,TResult Function( List<Operation<T>> operations)?  reconnecting,TResult Function( Operation<T> operation)?  triggered,TResult Function( Operation<T> operation)?  completed,TResult Function()?  cleared,required TResult orElse(),}) {final _that = this;
switch (_that) {
case RetryQueuedEvent() when queued != null:
return queued(_that.operation,_that.reason);case RetryReconnectingEvent() when reconnecting != null:
return reconnecting(_that.operations);case RetryTriggeredEvent() when triggered != null:
return triggered(_that.operation);case RetryCompletedEvent() when completed != null:
return completed(_that.operation);case RetryClearedEvent() when cleared != null:
return cleared();case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( Operation<T> operation,  FailureReason reason)  queued,required TResult Function( List<Operation<T>> operations)  reconnecting,required TResult Function( Operation<T> operation)  triggered,required TResult Function( Operation<T> operation)  completed,required TResult Function()  cleared,}) {final _that = this;
switch (_that) {
case RetryQueuedEvent():
return queued(_that.operation,_that.reason);case RetryReconnectingEvent():
return reconnecting(_that.operations);case RetryTriggeredEvent():
return triggered(_that.operation);case RetryCompletedEvent():
return completed(_that.operation);case RetryClearedEvent():
return cleared();}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( Operation<T> operation,  FailureReason reason)?  queued,TResult? Function( List<Operation<T>> operations)?  reconnecting,TResult? Function( Operation<T> operation)?  triggered,TResult? Function( Operation<T> operation)?  completed,TResult? Function()?  cleared,}) {final _that = this;
switch (_that) {
case RetryQueuedEvent() when queued != null:
return queued(_that.operation,_that.reason);case RetryReconnectingEvent() when reconnecting != null:
return reconnecting(_that.operations);case RetryTriggeredEvent() when triggered != null:
return triggered(_that.operation);case RetryCompletedEvent() when completed != null:
return completed(_that.operation);case RetryClearedEvent() when cleared != null:
return cleared();case _:
  return null;

}
}

}

/// @nodoc


class RetryQueuedEvent<T> implements RetryEvent<T> {
  const RetryQueuedEvent(this.operation, this.reason);
  

 final  Operation<T> operation;
 final  FailureReason reason;

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RetryQueuedEventCopyWith<T, RetryQueuedEvent<T>> get copyWith => _$RetryQueuedEventCopyWithImpl<T, RetryQueuedEvent<T>>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RetryQueuedEvent<T>&&(identical(other.operation, operation) || other.operation == operation)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode => Object.hash(runtimeType,operation,reason);

@override
String toString() {
  return 'RetryEvent<$T>.queued(operation: $operation, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $RetryQueuedEventCopyWith<T,$Res> implements $RetryEventCopyWith<T, $Res> {
  factory $RetryQueuedEventCopyWith(RetryQueuedEvent<T> value, $Res Function(RetryQueuedEvent<T>) _then) = _$RetryQueuedEventCopyWithImpl;
@useResult
$Res call({
 Operation<T> operation, FailureReason reason
});


$OperationCopyWith<T, $Res> get operation;

}
/// @nodoc
class _$RetryQueuedEventCopyWithImpl<T,$Res>
    implements $RetryQueuedEventCopyWith<T, $Res> {
  _$RetryQueuedEventCopyWithImpl(this._self, this._then);

  final RetryQueuedEvent<T> _self;
  final $Res Function(RetryQueuedEvent<T>) _then;

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? operation = null,Object? reason = null,}) {
  return _then(RetryQueuedEvent<T>(
null == operation ? _self.operation : operation // ignore: cast_nullable_to_non_nullable
as Operation<T>,null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as FailureReason,
  ));
}

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OperationCopyWith<T, $Res> get operation {
  
  return $OperationCopyWith<T, $Res>(_self.operation, (value) {
    return _then(_self.copyWith(operation: value));
  });
}
}

/// @nodoc


class RetryReconnectingEvent<T> implements RetryEvent<T> {
  const RetryReconnectingEvent(final  List<Operation<T>> operations): _operations = operations;
  

 final  List<Operation<T>> _operations;
 List<Operation<T>> get operations {
  if (_operations is EqualUnmodifiableListView) return _operations;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_operations);
}


/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RetryReconnectingEventCopyWith<T, RetryReconnectingEvent<T>> get copyWith => _$RetryReconnectingEventCopyWithImpl<T, RetryReconnectingEvent<T>>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RetryReconnectingEvent<T>&&const DeepCollectionEquality().equals(other._operations, _operations));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_operations));

@override
String toString() {
  return 'RetryEvent<$T>.reconnecting(operations: $operations)';
}


}

/// @nodoc
abstract mixin class $RetryReconnectingEventCopyWith<T,$Res> implements $RetryEventCopyWith<T, $Res> {
  factory $RetryReconnectingEventCopyWith(RetryReconnectingEvent<T> value, $Res Function(RetryReconnectingEvent<T>) _then) = _$RetryReconnectingEventCopyWithImpl;
@useResult
$Res call({
 List<Operation<T>> operations
});




}
/// @nodoc
class _$RetryReconnectingEventCopyWithImpl<T,$Res>
    implements $RetryReconnectingEventCopyWith<T, $Res> {
  _$RetryReconnectingEventCopyWithImpl(this._self, this._then);

  final RetryReconnectingEvent<T> _self;
  final $Res Function(RetryReconnectingEvent<T>) _then;

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? operations = null,}) {
  return _then(RetryReconnectingEvent<T>(
null == operations ? _self._operations : operations // ignore: cast_nullable_to_non_nullable
as List<Operation<T>>,
  ));
}


}

/// @nodoc


class RetryTriggeredEvent<T> implements RetryEvent<T> {
  const RetryTriggeredEvent(this.operation);
  

 final  Operation<T> operation;

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RetryTriggeredEventCopyWith<T, RetryTriggeredEvent<T>> get copyWith => _$RetryTriggeredEventCopyWithImpl<T, RetryTriggeredEvent<T>>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RetryTriggeredEvent<T>&&(identical(other.operation, operation) || other.operation == operation));
}


@override
int get hashCode => Object.hash(runtimeType,operation);

@override
String toString() {
  return 'RetryEvent<$T>.triggered(operation: $operation)';
}


}

/// @nodoc
abstract mixin class $RetryTriggeredEventCopyWith<T,$Res> implements $RetryEventCopyWith<T, $Res> {
  factory $RetryTriggeredEventCopyWith(RetryTriggeredEvent<T> value, $Res Function(RetryTriggeredEvent<T>) _then) = _$RetryTriggeredEventCopyWithImpl;
@useResult
$Res call({
 Operation<T> operation
});


$OperationCopyWith<T, $Res> get operation;

}
/// @nodoc
class _$RetryTriggeredEventCopyWithImpl<T,$Res>
    implements $RetryTriggeredEventCopyWith<T, $Res> {
  _$RetryTriggeredEventCopyWithImpl(this._self, this._then);

  final RetryTriggeredEvent<T> _self;
  final $Res Function(RetryTriggeredEvent<T>) _then;

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? operation = null,}) {
  return _then(RetryTriggeredEvent<T>(
null == operation ? _self.operation : operation // ignore: cast_nullable_to_non_nullable
as Operation<T>,
  ));
}

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OperationCopyWith<T, $Res> get operation {
  
  return $OperationCopyWith<T, $Res>(_self.operation, (value) {
    return _then(_self.copyWith(operation: value));
  });
}
}

/// @nodoc


class RetryCompletedEvent<T> implements RetryEvent<T> {
  const RetryCompletedEvent(this.operation);
  

 final  Operation<T> operation;

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RetryCompletedEventCopyWith<T, RetryCompletedEvent<T>> get copyWith => _$RetryCompletedEventCopyWithImpl<T, RetryCompletedEvent<T>>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RetryCompletedEvent<T>&&(identical(other.operation, operation) || other.operation == operation));
}


@override
int get hashCode => Object.hash(runtimeType,operation);

@override
String toString() {
  return 'RetryEvent<$T>.completed(operation: $operation)';
}


}

/// @nodoc
abstract mixin class $RetryCompletedEventCopyWith<T,$Res> implements $RetryEventCopyWith<T, $Res> {
  factory $RetryCompletedEventCopyWith(RetryCompletedEvent<T> value, $Res Function(RetryCompletedEvent<T>) _then) = _$RetryCompletedEventCopyWithImpl;
@useResult
$Res call({
 Operation<T> operation
});


$OperationCopyWith<T, $Res> get operation;

}
/// @nodoc
class _$RetryCompletedEventCopyWithImpl<T,$Res>
    implements $RetryCompletedEventCopyWith<T, $Res> {
  _$RetryCompletedEventCopyWithImpl(this._self, this._then);

  final RetryCompletedEvent<T> _self;
  final $Res Function(RetryCompletedEvent<T>) _then;

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? operation = null,}) {
  return _then(RetryCompletedEvent<T>(
null == operation ? _self.operation : operation // ignore: cast_nullable_to_non_nullable
as Operation<T>,
  ));
}

/// Create a copy of RetryEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OperationCopyWith<T, $Res> get operation {
  
  return $OperationCopyWith<T, $Res>(_self.operation, (value) {
    return _then(_self.copyWith(operation: value));
  });
}
}

/// @nodoc


class RetryClearedEvent<T> implements RetryEvent<T> {
  const RetryClearedEvent();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RetryClearedEvent<T>);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'RetryEvent<$T>.cleared()';
}


}




// dart format on
