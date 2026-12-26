// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'cosmox.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ScanTaskScope {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanTaskScope);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'ScanTaskScope()';
}


}

/// @nodoc
class $ScanTaskScopeCopyWith<$Res>  {
$ScanTaskScopeCopyWith(ScanTaskScope _, $Res Function(ScanTaskScope) __);
}


/// Adds pattern-matching-related methods to [ScanTaskScope].
extension ScanTaskScopePatterns on ScanTaskScope {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ScanTaskScope_All value)?  all,TResult Function( ScanTaskScope_Library value)?  library_,TResult Function( ScanTaskScope_Libraries value)?  libraries,TResult Function( ScanTaskScope_Items value)?  items,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ScanTaskScope_All() when all != null:
return all(_that);case ScanTaskScope_Library() when library_ != null:
return library_(_that);case ScanTaskScope_Libraries() when libraries != null:
return libraries(_that);case ScanTaskScope_Items() when items != null:
return items(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ScanTaskScope_All value)  all,required TResult Function( ScanTaskScope_Library value)  library_,required TResult Function( ScanTaskScope_Libraries value)  libraries,required TResult Function( ScanTaskScope_Items value)  items,}){
final _that = this;
switch (_that) {
case ScanTaskScope_All():
return all(_that);case ScanTaskScope_Library():
return library_(_that);case ScanTaskScope_Libraries():
return libraries(_that);case ScanTaskScope_Items():
return items(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ScanTaskScope_All value)?  all,TResult? Function( ScanTaskScope_Library value)?  library_,TResult? Function( ScanTaskScope_Libraries value)?  libraries,TResult? Function( ScanTaskScope_Items value)?  items,}){
final _that = this;
switch (_that) {
case ScanTaskScope_All() when all != null:
return all(_that);case ScanTaskScope_Library() when library_ != null:
return library_(_that);case ScanTaskScope_Libraries() when libraries != null:
return libraries(_that);case ScanTaskScope_Items() when items != null:
return items(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  all,TResult Function( BigInt lid)?  library_,TResult Function( Uint64List lids)?  libraries,TResult Function( BigInt lid,  Uint64List rids)?  items,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ScanTaskScope_All() when all != null:
return all();case ScanTaskScope_Library() when library_ != null:
return library_(_that.lid);case ScanTaskScope_Libraries() when libraries != null:
return libraries(_that.lids);case ScanTaskScope_Items() when items != null:
return items(_that.lid,_that.rids);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  all,required TResult Function( BigInt lid)  library_,required TResult Function( Uint64List lids)  libraries,required TResult Function( BigInt lid,  Uint64List rids)  items,}) {final _that = this;
switch (_that) {
case ScanTaskScope_All():
return all();case ScanTaskScope_Library():
return library_(_that.lid);case ScanTaskScope_Libraries():
return libraries(_that.lids);case ScanTaskScope_Items():
return items(_that.lid,_that.rids);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  all,TResult? Function( BigInt lid)?  library_,TResult? Function( Uint64List lids)?  libraries,TResult? Function( BigInt lid,  Uint64List rids)?  items,}) {final _that = this;
switch (_that) {
case ScanTaskScope_All() when all != null:
return all();case ScanTaskScope_Library() when library_ != null:
return library_(_that.lid);case ScanTaskScope_Libraries() when libraries != null:
return libraries(_that.lids);case ScanTaskScope_Items() when items != null:
return items(_that.lid,_that.rids);case _:
  return null;

}
}

}

/// @nodoc


class ScanTaskScope_All extends ScanTaskScope {
  const ScanTaskScope_All(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanTaskScope_All);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'ScanTaskScope.all()';
}


}




/// @nodoc


class ScanTaskScope_Library extends ScanTaskScope {
  const ScanTaskScope_Library({required this.lid}): super._();
  

 final  BigInt lid;

/// Create a copy of ScanTaskScope
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanTaskScope_LibraryCopyWith<ScanTaskScope_Library> get copyWith => _$ScanTaskScope_LibraryCopyWithImpl<ScanTaskScope_Library>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanTaskScope_Library&&(identical(other.lid, lid) || other.lid == lid));
}


@override
int get hashCode => Object.hash(runtimeType,lid);

@override
String toString() {
  return 'ScanTaskScope.library_(lid: $lid)';
}


}

/// @nodoc
abstract mixin class $ScanTaskScope_LibraryCopyWith<$Res> implements $ScanTaskScopeCopyWith<$Res> {
  factory $ScanTaskScope_LibraryCopyWith(ScanTaskScope_Library value, $Res Function(ScanTaskScope_Library) _then) = _$ScanTaskScope_LibraryCopyWithImpl;
@useResult
$Res call({
 BigInt lid
});




}
/// @nodoc
class _$ScanTaskScope_LibraryCopyWithImpl<$Res>
    implements $ScanTaskScope_LibraryCopyWith<$Res> {
  _$ScanTaskScope_LibraryCopyWithImpl(this._self, this._then);

  final ScanTaskScope_Library _self;
  final $Res Function(ScanTaskScope_Library) _then;

/// Create a copy of ScanTaskScope
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? lid = null,}) {
  return _then(ScanTaskScope_Library(
lid: null == lid ? _self.lid : lid // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class ScanTaskScope_Libraries extends ScanTaskScope {
  const ScanTaskScope_Libraries({required this.lids}): super._();
  

 final  Uint64List lids;

/// Create a copy of ScanTaskScope
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanTaskScope_LibrariesCopyWith<ScanTaskScope_Libraries> get copyWith => _$ScanTaskScope_LibrariesCopyWithImpl<ScanTaskScope_Libraries>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanTaskScope_Libraries&&const DeepCollectionEquality().equals(other.lids, lids));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(lids));

@override
String toString() {
  return 'ScanTaskScope.libraries(lids: $lids)';
}


}

/// @nodoc
abstract mixin class $ScanTaskScope_LibrariesCopyWith<$Res> implements $ScanTaskScopeCopyWith<$Res> {
  factory $ScanTaskScope_LibrariesCopyWith(ScanTaskScope_Libraries value, $Res Function(ScanTaskScope_Libraries) _then) = _$ScanTaskScope_LibrariesCopyWithImpl;
@useResult
$Res call({
 Uint64List lids
});




}
/// @nodoc
class _$ScanTaskScope_LibrariesCopyWithImpl<$Res>
    implements $ScanTaskScope_LibrariesCopyWith<$Res> {
  _$ScanTaskScope_LibrariesCopyWithImpl(this._self, this._then);

  final ScanTaskScope_Libraries _self;
  final $Res Function(ScanTaskScope_Libraries) _then;

/// Create a copy of ScanTaskScope
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? lids = null,}) {
  return _then(ScanTaskScope_Libraries(
lids: null == lids ? _self.lids : lids // ignore: cast_nullable_to_non_nullable
as Uint64List,
  ));
}


}

/// @nodoc


class ScanTaskScope_Items extends ScanTaskScope {
  const ScanTaskScope_Items({required this.lid, required this.rids}): super._();
  

 final  BigInt lid;
 final  Uint64List rids;

/// Create a copy of ScanTaskScope
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanTaskScope_ItemsCopyWith<ScanTaskScope_Items> get copyWith => _$ScanTaskScope_ItemsCopyWithImpl<ScanTaskScope_Items>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanTaskScope_Items&&(identical(other.lid, lid) || other.lid == lid)&&const DeepCollectionEquality().equals(other.rids, rids));
}


@override
int get hashCode => Object.hash(runtimeType,lid,const DeepCollectionEquality().hash(rids));

@override
String toString() {
  return 'ScanTaskScope.items(lid: $lid, rids: $rids)';
}


}

/// @nodoc
abstract mixin class $ScanTaskScope_ItemsCopyWith<$Res> implements $ScanTaskScopeCopyWith<$Res> {
  factory $ScanTaskScope_ItemsCopyWith(ScanTaskScope_Items value, $Res Function(ScanTaskScope_Items) _then) = _$ScanTaskScope_ItemsCopyWithImpl;
@useResult
$Res call({
 BigInt lid, Uint64List rids
});




}
/// @nodoc
class _$ScanTaskScope_ItemsCopyWithImpl<$Res>
    implements $ScanTaskScope_ItemsCopyWith<$Res> {
  _$ScanTaskScope_ItemsCopyWithImpl(this._self, this._then);

  final ScanTaskScope_Items _self;
  final $Res Function(ScanTaskScope_Items) _then;

/// Create a copy of ScanTaskScope
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? lid = null,Object? rids = null,}) {
  return _then(ScanTaskScope_Items(
lid: null == lid ? _self.lid : lid // ignore: cast_nullable_to_non_nullable
as BigInt,rids: null == rids ? _self.rids : rids // ignore: cast_nullable_to_non_nullable
as Uint64List,
  ));
}


}

/// @nodoc
mixin _$SdkError {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SdkError);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'SdkError()';
}


}

/// @nodoc
class $SdkErrorCopyWith<$Res>  {
$SdkErrorCopyWith(SdkError _, $Res Function(SdkError) __);
}


/// Adds pattern-matching-related methods to [SdkError].
extension SdkErrorPatterns on SdkError {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( SdkError_Unauthenticated value)?  unauthenticated,TResult Function( SdkError_ConnectionFailed value)?  connectionFailed,TResult Function( SdkError_HttpError value)?  httpError,TResult Function( SdkError_SerdeError value)?  serdeError,TResult Function( SdkError_Internal value)?  internal,required TResult orElse(),}){
final _that = this;
switch (_that) {
case SdkError_Unauthenticated() when unauthenticated != null:
return unauthenticated(_that);case SdkError_ConnectionFailed() when connectionFailed != null:
return connectionFailed(_that);case SdkError_HttpError() when httpError != null:
return httpError(_that);case SdkError_SerdeError() when serdeError != null:
return serdeError(_that);case SdkError_Internal() when internal != null:
return internal(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( SdkError_Unauthenticated value)  unauthenticated,required TResult Function( SdkError_ConnectionFailed value)  connectionFailed,required TResult Function( SdkError_HttpError value)  httpError,required TResult Function( SdkError_SerdeError value)  serdeError,required TResult Function( SdkError_Internal value)  internal,}){
final _that = this;
switch (_that) {
case SdkError_Unauthenticated():
return unauthenticated(_that);case SdkError_ConnectionFailed():
return connectionFailed(_that);case SdkError_HttpError():
return httpError(_that);case SdkError_SerdeError():
return serdeError(_that);case SdkError_Internal():
return internal(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( SdkError_Unauthenticated value)?  unauthenticated,TResult? Function( SdkError_ConnectionFailed value)?  connectionFailed,TResult? Function( SdkError_HttpError value)?  httpError,TResult? Function( SdkError_SerdeError value)?  serdeError,TResult? Function( SdkError_Internal value)?  internal,}){
final _that = this;
switch (_that) {
case SdkError_Unauthenticated() when unauthenticated != null:
return unauthenticated(_that);case SdkError_ConnectionFailed() when connectionFailed != null:
return connectionFailed(_that);case SdkError_HttpError() when httpError != null:
return httpError(_that);case SdkError_SerdeError() when serdeError != null:
return serdeError(_that);case SdkError_Internal() when internal != null:
return internal(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  unauthenticated,TResult Function( String field0)?  connectionFailed,TResult Function( int status,  String message)?  httpError,TResult Function( String field0)?  serdeError,TResult Function( String field0)?  internal,required TResult orElse(),}) {final _that = this;
switch (_that) {
case SdkError_Unauthenticated() when unauthenticated != null:
return unauthenticated();case SdkError_ConnectionFailed() when connectionFailed != null:
return connectionFailed(_that.field0);case SdkError_HttpError() when httpError != null:
return httpError(_that.status,_that.message);case SdkError_SerdeError() when serdeError != null:
return serdeError(_that.field0);case SdkError_Internal() when internal != null:
return internal(_that.field0);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  unauthenticated,required TResult Function( String field0)  connectionFailed,required TResult Function( int status,  String message)  httpError,required TResult Function( String field0)  serdeError,required TResult Function( String field0)  internal,}) {final _that = this;
switch (_that) {
case SdkError_Unauthenticated():
return unauthenticated();case SdkError_ConnectionFailed():
return connectionFailed(_that.field0);case SdkError_HttpError():
return httpError(_that.status,_that.message);case SdkError_SerdeError():
return serdeError(_that.field0);case SdkError_Internal():
return internal(_that.field0);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  unauthenticated,TResult? Function( String field0)?  connectionFailed,TResult? Function( int status,  String message)?  httpError,TResult? Function( String field0)?  serdeError,TResult? Function( String field0)?  internal,}) {final _that = this;
switch (_that) {
case SdkError_Unauthenticated() when unauthenticated != null:
return unauthenticated();case SdkError_ConnectionFailed() when connectionFailed != null:
return connectionFailed(_that.field0);case SdkError_HttpError() when httpError != null:
return httpError(_that.status,_that.message);case SdkError_SerdeError() when serdeError != null:
return serdeError(_that.field0);case SdkError_Internal() when internal != null:
return internal(_that.field0);case _:
  return null;

}
}

}

/// @nodoc


class SdkError_Unauthenticated extends SdkError {
  const SdkError_Unauthenticated(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SdkError_Unauthenticated);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'SdkError.unauthenticated()';
}


}




/// @nodoc


class SdkError_ConnectionFailed extends SdkError {
  const SdkError_ConnectionFailed(this.field0): super._();
  

 final  String field0;

/// Create a copy of SdkError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SdkError_ConnectionFailedCopyWith<SdkError_ConnectionFailed> get copyWith => _$SdkError_ConnectionFailedCopyWithImpl<SdkError_ConnectionFailed>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SdkError_ConnectionFailed&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode => Object.hash(runtimeType,field0);

@override
String toString() {
  return 'SdkError.connectionFailed(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $SdkError_ConnectionFailedCopyWith<$Res> implements $SdkErrorCopyWith<$Res> {
  factory $SdkError_ConnectionFailedCopyWith(SdkError_ConnectionFailed value, $Res Function(SdkError_ConnectionFailed) _then) = _$SdkError_ConnectionFailedCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$SdkError_ConnectionFailedCopyWithImpl<$Res>
    implements $SdkError_ConnectionFailedCopyWith<$Res> {
  _$SdkError_ConnectionFailedCopyWithImpl(this._self, this._then);

  final SdkError_ConnectionFailed _self;
  final $Res Function(SdkError_ConnectionFailed) _then;

/// Create a copy of SdkError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(SdkError_ConnectionFailed(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class SdkError_HttpError extends SdkError {
  const SdkError_HttpError({required this.status, required this.message}): super._();
  

 final  int status;
 final  String message;

/// Create a copy of SdkError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SdkError_HttpErrorCopyWith<SdkError_HttpError> get copyWith => _$SdkError_HttpErrorCopyWithImpl<SdkError_HttpError>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SdkError_HttpError&&(identical(other.status, status) || other.status == status)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,status,message);

@override
String toString() {
  return 'SdkError.httpError(status: $status, message: $message)';
}


}

/// @nodoc
abstract mixin class $SdkError_HttpErrorCopyWith<$Res> implements $SdkErrorCopyWith<$Res> {
  factory $SdkError_HttpErrorCopyWith(SdkError_HttpError value, $Res Function(SdkError_HttpError) _then) = _$SdkError_HttpErrorCopyWithImpl;
@useResult
$Res call({
 int status, String message
});




}
/// @nodoc
class _$SdkError_HttpErrorCopyWithImpl<$Res>
    implements $SdkError_HttpErrorCopyWith<$Res> {
  _$SdkError_HttpErrorCopyWithImpl(this._self, this._then);

  final SdkError_HttpError _self;
  final $Res Function(SdkError_HttpError) _then;

/// Create a copy of SdkError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? status = null,Object? message = null,}) {
  return _then(SdkError_HttpError(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as int,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class SdkError_SerdeError extends SdkError {
  const SdkError_SerdeError(this.field0): super._();
  

 final  String field0;

/// Create a copy of SdkError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SdkError_SerdeErrorCopyWith<SdkError_SerdeError> get copyWith => _$SdkError_SerdeErrorCopyWithImpl<SdkError_SerdeError>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SdkError_SerdeError&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode => Object.hash(runtimeType,field0);

@override
String toString() {
  return 'SdkError.serdeError(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $SdkError_SerdeErrorCopyWith<$Res> implements $SdkErrorCopyWith<$Res> {
  factory $SdkError_SerdeErrorCopyWith(SdkError_SerdeError value, $Res Function(SdkError_SerdeError) _then) = _$SdkError_SerdeErrorCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$SdkError_SerdeErrorCopyWithImpl<$Res>
    implements $SdkError_SerdeErrorCopyWith<$Res> {
  _$SdkError_SerdeErrorCopyWithImpl(this._self, this._then);

  final SdkError_SerdeError _self;
  final $Res Function(SdkError_SerdeError) _then;

/// Create a copy of SdkError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(SdkError_SerdeError(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class SdkError_Internal extends SdkError {
  const SdkError_Internal(this.field0): super._();
  

 final  String field0;

/// Create a copy of SdkError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SdkError_InternalCopyWith<SdkError_Internal> get copyWith => _$SdkError_InternalCopyWithImpl<SdkError_Internal>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SdkError_Internal&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode => Object.hash(runtimeType,field0);

@override
String toString() {
  return 'SdkError.internal(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $SdkError_InternalCopyWith<$Res> implements $SdkErrorCopyWith<$Res> {
  factory $SdkError_InternalCopyWith(SdkError_Internal value, $Res Function(SdkError_Internal) _then) = _$SdkError_InternalCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$SdkError_InternalCopyWithImpl<$Res>
    implements $SdkError_InternalCopyWith<$Res> {
  _$SdkError_InternalCopyWithImpl(this._self, this._then);

  final SdkError_Internal _self;
  final $Res Function(SdkError_Internal) _then;

/// Create a copy of SdkError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(SdkError_Internal(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
