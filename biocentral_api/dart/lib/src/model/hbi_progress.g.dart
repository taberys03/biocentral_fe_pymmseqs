// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hbi_progress.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$HBIProgress extends HBIProgress {
  @override
  final String phase;
  @override
  final String message;
  @override
  final int current;
  @override
  final int total;

  factory _$HBIProgress([void Function(HBIProgressBuilder)? updates]) =>
      (HBIProgressBuilder()..update(updates))._build();

  _$HBIProgress._(
      {required this.phase,
      required this.message,
      required this.current,
      required this.total})
      : super._();
  @override
  HBIProgress rebuild(void Function(HBIProgressBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  HBIProgressBuilder toBuilder() => HBIProgressBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is HBIProgress &&
        phase == other.phase &&
        message == other.message &&
        current == other.current &&
        total == other.total;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, phase.hashCode);
    _$hash = $jc(_$hash, message.hashCode);
    _$hash = $jc(_$hash, current.hashCode);
    _$hash = $jc(_$hash, total.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'HBIProgress')
          ..add('phase', phase)
          ..add('message', message)
          ..add('current', current)
          ..add('total', total))
        .toString();
  }
}

class HBIProgressBuilder implements Builder<HBIProgress, HBIProgressBuilder> {
  _$HBIProgress? _$v;

  String? _phase;
  String? get phase => _$this._phase;
  set phase(String? phase) => _$this._phase = phase;

  String? _message;
  String? get message => _$this._message;
  set message(String? message) => _$this._message = message;

  int? _current;
  int? get current => _$this._current;
  set current(int? current) => _$this._current = current;

  int? _total;
  int? get total => _$this._total;
  set total(int? total) => _$this._total = total;

  HBIProgressBuilder() {
    HBIProgress._defaults(this);
  }

  HBIProgressBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _phase = $v.phase;
      _message = $v.message;
      _current = $v.current;
      _total = $v.total;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(HBIProgress other) {
    _$v = other as _$HBIProgress;
  }

  @override
  void update(void Function(HBIProgressBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  HBIProgress build() => _build();

  _$HBIProgress _build() {
    final _$result = _$v ??
        _$HBIProgress._(
          phase: BuiltValueNullFieldError.checkNotNull(
              phase, r'HBIProgress', 'phase'),
          message: BuiltValueNullFieldError.checkNotNull(
              message, r'HBIProgress', 'message'),
          current: BuiltValueNullFieldError.checkNotNull(
              current, r'HBIProgress', 'current'),
          total: BuiltValueNullFieldError.checkNotNull(
              total, r'HBIProgress', 'total'),
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
