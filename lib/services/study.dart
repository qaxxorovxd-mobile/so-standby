import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/settings.dart';

enum StudyMode { focus, rest, stopwatch }

/// Study timer based on wall-clock timestamps, so it stays exact while the page
/// is off screen and survives an app restart.
class StudyTimer extends ChangeNotifier {
  StudyTimer(this._settings, {this.onFinished, DateTime Function()? now}) : _now = now ?? DateTime.now {
    _restore();
  }

  static const _stateKey = 'studyState';
  static const step = 5;

  final AppSettings _settings;
  final DateTime Function() _now;

  /// Called when a countdown reaches zero while the app is alive.
  final void Function(StudyMode finished)? onFinished;

  StudyMode _mode = StudyMode.focus;
  int _focusMinutes = 25, _restMinutes = 5;
  DateTime? _startedAt;
  Duration _before = Duration.zero;
  StudyMode? _justFinished;
  Timer? _deadline;

  // Focused time credited to [_day]; the running segment is added on top.
  String _day = '';
  Duration _credited = Duration.zero;
  int _sessions = 0;

  StudyMode get mode => _mode;
  bool get running => _startedAt != null;
  bool get started => running || _before > Duration.zero;

  /// The countdown that ended last, until the user touches the timer again.
  StudyMode? get justFinished => _justFinished;

  int get minutes => _mode == StudyMode.rest ? _restMinutes : _focusMinutes;
  Duration get total => Duration(minutes: minutes);

  Duration get elapsed {
    final start = _startedAt;
    if (start == null) return _before;
    final segment = _now().difference(start);
    return _before + (segment.isNegative ? Duration.zero : segment);
  }

  Duration get remaining {
    final left = total - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  double get progress => _mode == StudyMode.stopwatch ? 0 : (elapsed.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);

  int get sessionsToday => _day == _dayKey(_now()) ? _sessions : 0;

  Duration get focusedToday {
    final now = _now();
    final base = _day == _dayKey(now) ? _credited : Duration.zero;
    final start = _startedAt;
    return start == null || _mode == StudyMode.rest ? base : base + _overlapWithDay(start, now, now);
  }

  void toggle() => running ? pause() : start();

  void start() {
    if (running) return;
    _justFinished = null;
    _startedAt = _now();
    _arm();
    _changed();
  }

  void pause() {
    if (!running) return;
    final now = _now();
    _before = elapsed;
    _credit(now);
    _stop();
    _changed();
  }

  void reset() {
    if (running) _credit(_now());
    _stop();
    _before = Duration.zero;
    _justFinished = null;
    _changed();
  }

  void setMode(StudyMode mode) {
    if (mode == _mode) return;
    if (running) _credit(_now());
    _stop();
    _before = Duration.zero;
    _justFinished = null;
    _mode = mode;
    _changed();
  }

  /// Changes the length of the current countdown; only before it starts.
  void adjust(int delta) {
    if (started || _mode == StudyMode.stopwatch) return;
    if (_mode == StudyMode.focus) {
      _focusMinutes = (_focusMinutes + delta).clamp(step, 180);
    } else {
      _restMinutes = (_restMinutes + delta).clamp(step, 60);
    }
    _justFinished = null;
    _changed();
  }

  void _arm() {
    _deadline?.cancel();
    if (_mode == StudyMode.stopwatch) return;
    _deadline = Timer(remaining, checkDeadline);
  }

  /// Also called on resume, because a suspended process can miss its timer.
  void checkDeadline() {
    if (!running || _mode == StudyMode.stopwatch) return;
    if (remaining > Duration.zero) {
      _arm();
      return;
    }
    final finished = _mode;
    _finish();
    onFinished?.call(finished);
  }

  void _finish() {
    final end = _startedAt!.add(total - _before);
    _credit(end);
    if (_mode == StudyMode.focus && _day == _dayKey(end)) _sessions++;
    _justFinished = _mode;
    _stop();
    _before = Duration.zero;
    // Line up the next phase, but let the user decide when it begins.
    _mode = _mode == StudyMode.focus ? StudyMode.rest : StudyMode.focus;
    _changed();
  }

  void _stop() {
    _deadline?.cancel();
    _startedAt = null;
  }

  void _credit(DateTime end) {
    final start = _startedAt;
    if (start == null || _mode == StudyMode.rest) return;
    final day = _dayKey(end);
    if (day != _day) {
      _day = day;
      _credited = Duration.zero;
      _sessions = 0;
    }
    _credited += _overlapWithDay(start, end, end);
  }

  static Duration _overlapWithDay(DateTime start, DateTime end, DateTime day) {
    final midnight = DateTime(day.year, day.month, day.day);
    final span = end.difference(start.isBefore(midnight) ? midnight : start);
    return span.isNegative ? Duration.zero : span;
  }

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  void _changed() {
    unawaited(
      _settings.setString(
        _stateKey,
        jsonEncode({
          'mode': _mode.index,
          'focus': _focusMinutes,
          'rest': _restMinutes,
          'startedAt': _startedAt?.millisecondsSinceEpoch,
          'before': _before.inMilliseconds,
          'day': _day,
          'credited': _credited.inMilliseconds,
          'sessions': _sessions,
        }),
      ),
    );
    notifyListeners();
  }

  void _restore() {
    final raw = _settings.getString(_stateKey);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      _mode = StudyMode.values[m['mode'] as int];
      _focusMinutes = (m['focus'] as int).clamp(step, 180);
      _restMinutes = (m['rest'] as int).clamp(step, 60);
      _before = Duration(milliseconds: m['before'] as int);
      _day = m['day'] as String;
      _credited = Duration(milliseconds: m['credited'] as int);
      _sessions = m['sessions'] as int;
      final startedAt = m['startedAt'] as int?;
      if (startedAt == null) return;
      _startedAt = DateTime.fromMillisecondsSinceEpoch(startedAt);
      if (_mode != StudyMode.stopwatch && remaining == Duration.zero) {
        _finish(); // Ended while the app was closed: no late alert.
      } else {
        _arm();
      }
    } catch (_) {
      // Unreadable state falls back to a fresh timer.
      _stop();
      _before = Duration.zero;
    }
  }

  @override
  void dispose() {
    _deadline?.cancel();
    super.dispose();
  }
}

/// Flashlight, screen brightness and the end-of-session alert.
class StudyDevice {
  StudyDevice() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'torchChanged') torch.value = call.arguments == true;
    });
    unawaited(_call('torchState').then((on) => torch.value = on));
  }

  static const _channel = MethodChannel('so_standby/study');

  /// Follows the system, so Quick Settings changes show up here as well.
  final torch = ValueNotifier<bool>(false);

  static Future<bool> _call(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } on PlatformException catch (_) {
      return false;
    } on MissingPluginException catch (_) {
      return false;
    }
  }

  /// Returns false when the phone has no flashlight or the camera is in use.
  Future<bool> toggleTorch() => _call('setTorch', !torch.value);

  Future<void> alert({required bool sound}) => _call('alert', sound);

  /// Full brightness and no screen timeout while the white screen is showing.
  Future<void> screenLight(bool on, {required bool keepAwake}) async {
    await _call('fullBrightness', on);
    try {
      await WakelockPlus.toggle(enable: on || keepAwake);
    } catch (_) {}
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    torch.dispose();
  }
}
