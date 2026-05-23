// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'rcs.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

/// @nodoc
mixin _$RcsPairingEvent {
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String field0) emoji,
    required TResult Function() success,
    required TResult Function(String field0) error,
    required TResult Function() timeout,
    required TResult Function() none,
  }) =>
      throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String field0)? emoji,
    TResult? Function()? success,
    TResult? Function(String field0)? error,
    TResult? Function()? timeout,
    TResult? Function()? none,
  }) =>
      throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String field0)? emoji,
    TResult Function()? success,
    TResult Function(String field0)? error,
    TResult Function()? timeout,
    TResult Function()? none,
    required TResult orElse(),
  }) =>
      throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(RcsPairingEvent_Emoji value) emoji,
    required TResult Function(RcsPairingEvent_Success value) success,
    required TResult Function(RcsPairingEvent_Error value) error,
    required TResult Function(RcsPairingEvent_Timeout value) timeout,
    required TResult Function(RcsPairingEvent_None value) none,
  }) =>
      throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(RcsPairingEvent_Emoji value)? emoji,
    TResult? Function(RcsPairingEvent_Success value)? success,
    TResult? Function(RcsPairingEvent_Error value)? error,
    TResult? Function(RcsPairingEvent_Timeout value)? timeout,
    TResult? Function(RcsPairingEvent_None value)? none,
  }) =>
      throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(RcsPairingEvent_Emoji value)? emoji,
    TResult Function(RcsPairingEvent_Success value)? success,
    TResult Function(RcsPairingEvent_Error value)? error,
    TResult Function(RcsPairingEvent_Timeout value)? timeout,
    TResult Function(RcsPairingEvent_None value)? none,
    required TResult orElse(),
  }) =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $RcsPairingEventCopyWith<$Res> {
  factory $RcsPairingEventCopyWith(
          RcsPairingEvent value, $Res Function(RcsPairingEvent) then) =
      _$RcsPairingEventCopyWithImpl<$Res, RcsPairingEvent>;
}

/// @nodoc
class _$RcsPairingEventCopyWithImpl<$Res, $Val extends RcsPairingEvent>
    implements $RcsPairingEventCopyWith<$Res> {
  _$RcsPairingEventCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
}

/// @nodoc
abstract class _$$RcsPairingEvent_EmojiImplCopyWith<$Res> {
  factory _$$RcsPairingEvent_EmojiImplCopyWith(
          _$RcsPairingEvent_EmojiImpl value,
          $Res Function(_$RcsPairingEvent_EmojiImpl) then) =
      __$$RcsPairingEvent_EmojiImplCopyWithImpl<$Res>;
  @useResult
  $Res call({String field0});
}

/// @nodoc
class __$$RcsPairingEvent_EmojiImplCopyWithImpl<$Res>
    extends _$RcsPairingEventCopyWithImpl<$Res, _$RcsPairingEvent_EmojiImpl>
    implements _$$RcsPairingEvent_EmojiImplCopyWith<$Res> {
  __$$RcsPairingEvent_EmojiImplCopyWithImpl(_$RcsPairingEvent_EmojiImpl _value,
      $Res Function(_$RcsPairingEvent_EmojiImpl) _then)
      : super(_value, _then);

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? field0 = null,
  }) {
    return _then(_$RcsPairingEvent_EmojiImpl(
      null == field0
          ? _value.field0
          : field0 // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// @nodoc

class _$RcsPairingEvent_EmojiImpl extends RcsPairingEvent_Emoji {
  const _$RcsPairingEvent_EmojiImpl(this.field0) : super._();

  @override
  final String field0;

  @override
  String toString() {
    return 'RcsPairingEvent.emoji(field0: $field0)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$RcsPairingEvent_EmojiImpl &&
            (identical(other.field0, field0) || other.field0 == field0));
  }

  @override
  int get hashCode => Object.hash(runtimeType, field0);

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$RcsPairingEvent_EmojiImplCopyWith<_$RcsPairingEvent_EmojiImpl>
      get copyWith => __$$RcsPairingEvent_EmojiImplCopyWithImpl<
          _$RcsPairingEvent_EmojiImpl>(this, _$identity);

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String field0) emoji,
    required TResult Function() success,
    required TResult Function(String field0) error,
    required TResult Function() timeout,
    required TResult Function() none,
  }) {
    return emoji(field0);
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String field0)? emoji,
    TResult? Function()? success,
    TResult? Function(String field0)? error,
    TResult? Function()? timeout,
    TResult? Function()? none,
  }) {
    return emoji?.call(field0);
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String field0)? emoji,
    TResult Function()? success,
    TResult Function(String field0)? error,
    TResult Function()? timeout,
    TResult Function()? none,
    required TResult orElse(),
  }) {
    if (emoji != null) {
      return emoji(field0);
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(RcsPairingEvent_Emoji value) emoji,
    required TResult Function(RcsPairingEvent_Success value) success,
    required TResult Function(RcsPairingEvent_Error value) error,
    required TResult Function(RcsPairingEvent_Timeout value) timeout,
    required TResult Function(RcsPairingEvent_None value) none,
  }) {
    return emoji(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(RcsPairingEvent_Emoji value)? emoji,
    TResult? Function(RcsPairingEvent_Success value)? success,
    TResult? Function(RcsPairingEvent_Error value)? error,
    TResult? Function(RcsPairingEvent_Timeout value)? timeout,
    TResult? Function(RcsPairingEvent_None value)? none,
  }) {
    return emoji?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(RcsPairingEvent_Emoji value)? emoji,
    TResult Function(RcsPairingEvent_Success value)? success,
    TResult Function(RcsPairingEvent_Error value)? error,
    TResult Function(RcsPairingEvent_Timeout value)? timeout,
    TResult Function(RcsPairingEvent_None value)? none,
    required TResult orElse(),
  }) {
    if (emoji != null) {
      return emoji(this);
    }
    return orElse();
  }
}

abstract class RcsPairingEvent_Emoji extends RcsPairingEvent {
  const factory RcsPairingEvent_Emoji(final String field0) =
      _$RcsPairingEvent_EmojiImpl;
  const RcsPairingEvent_Emoji._() : super._();

  String get field0;

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$RcsPairingEvent_EmojiImplCopyWith<_$RcsPairingEvent_EmojiImpl>
      get copyWith => throw _privateConstructorUsedError;
}

/// @nodoc
abstract class _$$RcsPairingEvent_SuccessImplCopyWith<$Res> {
  factory _$$RcsPairingEvent_SuccessImplCopyWith(
          _$RcsPairingEvent_SuccessImpl value,
          $Res Function(_$RcsPairingEvent_SuccessImpl) then) =
      __$$RcsPairingEvent_SuccessImplCopyWithImpl<$Res>;
}

/// @nodoc
class __$$RcsPairingEvent_SuccessImplCopyWithImpl<$Res>
    extends _$RcsPairingEventCopyWithImpl<$Res, _$RcsPairingEvent_SuccessImpl>
    implements _$$RcsPairingEvent_SuccessImplCopyWith<$Res> {
  __$$RcsPairingEvent_SuccessImplCopyWithImpl(
      _$RcsPairingEvent_SuccessImpl _value,
      $Res Function(_$RcsPairingEvent_SuccessImpl) _then)
      : super(_value, _then);

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
}

/// @nodoc

class _$RcsPairingEvent_SuccessImpl extends RcsPairingEvent_Success {
  const _$RcsPairingEvent_SuccessImpl() : super._();

  @override
  String toString() {
    return 'RcsPairingEvent.success()';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$RcsPairingEvent_SuccessImpl);
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String field0) emoji,
    required TResult Function() success,
    required TResult Function(String field0) error,
    required TResult Function() timeout,
    required TResult Function() none,
  }) {
    return success();
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String field0)? emoji,
    TResult? Function()? success,
    TResult? Function(String field0)? error,
    TResult? Function()? timeout,
    TResult? Function()? none,
  }) {
    return success?.call();
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String field0)? emoji,
    TResult Function()? success,
    TResult Function(String field0)? error,
    TResult Function()? timeout,
    TResult Function()? none,
    required TResult orElse(),
  }) {
    if (success != null) {
      return success();
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(RcsPairingEvent_Emoji value) emoji,
    required TResult Function(RcsPairingEvent_Success value) success,
    required TResult Function(RcsPairingEvent_Error value) error,
    required TResult Function(RcsPairingEvent_Timeout value) timeout,
    required TResult Function(RcsPairingEvent_None value) none,
  }) {
    return success(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(RcsPairingEvent_Emoji value)? emoji,
    TResult? Function(RcsPairingEvent_Success value)? success,
    TResult? Function(RcsPairingEvent_Error value)? error,
    TResult? Function(RcsPairingEvent_Timeout value)? timeout,
    TResult? Function(RcsPairingEvent_None value)? none,
  }) {
    return success?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(RcsPairingEvent_Emoji value)? emoji,
    TResult Function(RcsPairingEvent_Success value)? success,
    TResult Function(RcsPairingEvent_Error value)? error,
    TResult Function(RcsPairingEvent_Timeout value)? timeout,
    TResult Function(RcsPairingEvent_None value)? none,
    required TResult orElse(),
  }) {
    if (success != null) {
      return success(this);
    }
    return orElse();
  }
}

abstract class RcsPairingEvent_Success extends RcsPairingEvent {
  const factory RcsPairingEvent_Success() = _$RcsPairingEvent_SuccessImpl;
  const RcsPairingEvent_Success._() : super._();
}

/// @nodoc
abstract class _$$RcsPairingEvent_ErrorImplCopyWith<$Res> {
  factory _$$RcsPairingEvent_ErrorImplCopyWith(
          _$RcsPairingEvent_ErrorImpl value,
          $Res Function(_$RcsPairingEvent_ErrorImpl) then) =
      __$$RcsPairingEvent_ErrorImplCopyWithImpl<$Res>;
  @useResult
  $Res call({String field0});
}

/// @nodoc
class __$$RcsPairingEvent_ErrorImplCopyWithImpl<$Res>
    extends _$RcsPairingEventCopyWithImpl<$Res, _$RcsPairingEvent_ErrorImpl>
    implements _$$RcsPairingEvent_ErrorImplCopyWith<$Res> {
  __$$RcsPairingEvent_ErrorImplCopyWithImpl(_$RcsPairingEvent_ErrorImpl _value,
      $Res Function(_$RcsPairingEvent_ErrorImpl) _then)
      : super(_value, _then);

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? field0 = null,
  }) {
    return _then(_$RcsPairingEvent_ErrorImpl(
      null == field0
          ? _value.field0
          : field0 // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// @nodoc

class _$RcsPairingEvent_ErrorImpl extends RcsPairingEvent_Error {
  const _$RcsPairingEvent_ErrorImpl(this.field0) : super._();

  @override
  final String field0;

  @override
  String toString() {
    return 'RcsPairingEvent.error(field0: $field0)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$RcsPairingEvent_ErrorImpl &&
            (identical(other.field0, field0) || other.field0 == field0));
  }

  @override
  int get hashCode => Object.hash(runtimeType, field0);

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$RcsPairingEvent_ErrorImplCopyWith<_$RcsPairingEvent_ErrorImpl>
      get copyWith => __$$RcsPairingEvent_ErrorImplCopyWithImpl<
          _$RcsPairingEvent_ErrorImpl>(this, _$identity);

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String field0) emoji,
    required TResult Function() success,
    required TResult Function(String field0) error,
    required TResult Function() timeout,
    required TResult Function() none,
  }) {
    return error(field0);
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String field0)? emoji,
    TResult? Function()? success,
    TResult? Function(String field0)? error,
    TResult? Function()? timeout,
    TResult? Function()? none,
  }) {
    return error?.call(field0);
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String field0)? emoji,
    TResult Function()? success,
    TResult Function(String field0)? error,
    TResult Function()? timeout,
    TResult Function()? none,
    required TResult orElse(),
  }) {
    if (error != null) {
      return error(field0);
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(RcsPairingEvent_Emoji value) emoji,
    required TResult Function(RcsPairingEvent_Success value) success,
    required TResult Function(RcsPairingEvent_Error value) error,
    required TResult Function(RcsPairingEvent_Timeout value) timeout,
    required TResult Function(RcsPairingEvent_None value) none,
  }) {
    return error(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(RcsPairingEvent_Emoji value)? emoji,
    TResult? Function(RcsPairingEvent_Success value)? success,
    TResult? Function(RcsPairingEvent_Error value)? error,
    TResult? Function(RcsPairingEvent_Timeout value)? timeout,
    TResult? Function(RcsPairingEvent_None value)? none,
  }) {
    return error?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(RcsPairingEvent_Emoji value)? emoji,
    TResult Function(RcsPairingEvent_Success value)? success,
    TResult Function(RcsPairingEvent_Error value)? error,
    TResult Function(RcsPairingEvent_Timeout value)? timeout,
    TResult Function(RcsPairingEvent_None value)? none,
    required TResult orElse(),
  }) {
    if (error != null) {
      return error(this);
    }
    return orElse();
  }
}

abstract class RcsPairingEvent_Error extends RcsPairingEvent {
  const factory RcsPairingEvent_Error(final String field0) =
      _$RcsPairingEvent_ErrorImpl;
  const RcsPairingEvent_Error._() : super._();

  String get field0;

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$RcsPairingEvent_ErrorImplCopyWith<_$RcsPairingEvent_ErrorImpl>
      get copyWith => throw _privateConstructorUsedError;
}

/// @nodoc
abstract class _$$RcsPairingEvent_TimeoutImplCopyWith<$Res> {
  factory _$$RcsPairingEvent_TimeoutImplCopyWith(
          _$RcsPairingEvent_TimeoutImpl value,
          $Res Function(_$RcsPairingEvent_TimeoutImpl) then) =
      __$$RcsPairingEvent_TimeoutImplCopyWithImpl<$Res>;
}

/// @nodoc
class __$$RcsPairingEvent_TimeoutImplCopyWithImpl<$Res>
    extends _$RcsPairingEventCopyWithImpl<$Res, _$RcsPairingEvent_TimeoutImpl>
    implements _$$RcsPairingEvent_TimeoutImplCopyWith<$Res> {
  __$$RcsPairingEvent_TimeoutImplCopyWithImpl(
      _$RcsPairingEvent_TimeoutImpl _value,
      $Res Function(_$RcsPairingEvent_TimeoutImpl) _then)
      : super(_value, _then);

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
}

/// @nodoc

class _$RcsPairingEvent_TimeoutImpl extends RcsPairingEvent_Timeout {
  const _$RcsPairingEvent_TimeoutImpl() : super._();

  @override
  String toString() {
    return 'RcsPairingEvent.timeout()';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$RcsPairingEvent_TimeoutImpl);
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String field0) emoji,
    required TResult Function() success,
    required TResult Function(String field0) error,
    required TResult Function() timeout,
    required TResult Function() none,
  }) {
    return timeout();
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String field0)? emoji,
    TResult? Function()? success,
    TResult? Function(String field0)? error,
    TResult? Function()? timeout,
    TResult? Function()? none,
  }) {
    return timeout?.call();
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String field0)? emoji,
    TResult Function()? success,
    TResult Function(String field0)? error,
    TResult Function()? timeout,
    TResult Function()? none,
    required TResult orElse(),
  }) {
    if (timeout != null) {
      return timeout();
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(RcsPairingEvent_Emoji value) emoji,
    required TResult Function(RcsPairingEvent_Success value) success,
    required TResult Function(RcsPairingEvent_Error value) error,
    required TResult Function(RcsPairingEvent_Timeout value) timeout,
    required TResult Function(RcsPairingEvent_None value) none,
  }) {
    return timeout(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(RcsPairingEvent_Emoji value)? emoji,
    TResult? Function(RcsPairingEvent_Success value)? success,
    TResult? Function(RcsPairingEvent_Error value)? error,
    TResult? Function(RcsPairingEvent_Timeout value)? timeout,
    TResult? Function(RcsPairingEvent_None value)? none,
  }) {
    return timeout?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(RcsPairingEvent_Emoji value)? emoji,
    TResult Function(RcsPairingEvent_Success value)? success,
    TResult Function(RcsPairingEvent_Error value)? error,
    TResult Function(RcsPairingEvent_Timeout value)? timeout,
    TResult Function(RcsPairingEvent_None value)? none,
    required TResult orElse(),
  }) {
    if (timeout != null) {
      return timeout(this);
    }
    return orElse();
  }
}

abstract class RcsPairingEvent_Timeout extends RcsPairingEvent {
  const factory RcsPairingEvent_Timeout() = _$RcsPairingEvent_TimeoutImpl;
  const RcsPairingEvent_Timeout._() : super._();
}

/// @nodoc
abstract class _$$RcsPairingEvent_NoneImplCopyWith<$Res> {
  factory _$$RcsPairingEvent_NoneImplCopyWith(_$RcsPairingEvent_NoneImpl value,
          $Res Function(_$RcsPairingEvent_NoneImpl) then) =
      __$$RcsPairingEvent_NoneImplCopyWithImpl<$Res>;
}

/// @nodoc
class __$$RcsPairingEvent_NoneImplCopyWithImpl<$Res>
    extends _$RcsPairingEventCopyWithImpl<$Res, _$RcsPairingEvent_NoneImpl>
    implements _$$RcsPairingEvent_NoneImplCopyWith<$Res> {
  __$$RcsPairingEvent_NoneImplCopyWithImpl(_$RcsPairingEvent_NoneImpl _value,
      $Res Function(_$RcsPairingEvent_NoneImpl) _then)
      : super(_value, _then);

  /// Create a copy of RcsPairingEvent
  /// with the given fields replaced by the non-null parameter values.
}

/// @nodoc

class _$RcsPairingEvent_NoneImpl extends RcsPairingEvent_None {
  const _$RcsPairingEvent_NoneImpl() : super._();

  @override
  String toString() {
    return 'RcsPairingEvent.none()';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$RcsPairingEvent_NoneImpl);
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String field0) emoji,
    required TResult Function() success,
    required TResult Function(String field0) error,
    required TResult Function() timeout,
    required TResult Function() none,
  }) {
    return none();
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String field0)? emoji,
    TResult? Function()? success,
    TResult? Function(String field0)? error,
    TResult? Function()? timeout,
    TResult? Function()? none,
  }) {
    return none?.call();
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String field0)? emoji,
    TResult Function()? success,
    TResult Function(String field0)? error,
    TResult Function()? timeout,
    TResult Function()? none,
    required TResult orElse(),
  }) {
    if (none != null) {
      return none();
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(RcsPairingEvent_Emoji value) emoji,
    required TResult Function(RcsPairingEvent_Success value) success,
    required TResult Function(RcsPairingEvent_Error value) error,
    required TResult Function(RcsPairingEvent_Timeout value) timeout,
    required TResult Function(RcsPairingEvent_None value) none,
  }) {
    return none(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(RcsPairingEvent_Emoji value)? emoji,
    TResult? Function(RcsPairingEvent_Success value)? success,
    TResult? Function(RcsPairingEvent_Error value)? error,
    TResult? Function(RcsPairingEvent_Timeout value)? timeout,
    TResult? Function(RcsPairingEvent_None value)? none,
  }) {
    return none?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(RcsPairingEvent_Emoji value)? emoji,
    TResult Function(RcsPairingEvent_Success value)? success,
    TResult Function(RcsPairingEvent_Error value)? error,
    TResult Function(RcsPairingEvent_Timeout value)? timeout,
    TResult Function(RcsPairingEvent_None value)? none,
    required TResult orElse(),
  }) {
    if (none != null) {
      return none(this);
    }
    return orElse();
  }
}

abstract class RcsPairingEvent_None extends RcsPairingEvent {
  const factory RcsPairingEvent_None() = _$RcsPairingEvent_NoneImpl;
  const RcsPairingEvent_None._() : super._();
}
