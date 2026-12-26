import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../core/clock.dart';
import '../core/services_scope.dart';
import '../core/settings.dart';
import '../core/style.dart';
import '../services/study.dart';
import '../widgets/ios_surface.dart';
import 'pages.dart';

String formatStudyTime(Duration d) {
  final h = d.inHours;
  final rest = '${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  return h > 0 ? '$h:$rest' : rest;
}

String formatStudyTotal(Duration d) => d.inHours > 0 ? '${d.inHours}h ${d.inMinutes % 60}m' : '${d.inMinutes}m';

/// A quiet desk page: exact time, date, battery, study timer and two lights.
/// Nothing animates, and notifications are reduced to a number.
class StudyPage extends StatelessWidget {
  const StudyPage({super.key, required this.timer, required this.device, required this.quietCount});
  final StudyTimer timer;
  final StudyDevice device;
  final ValueListenable<int> quietCount;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final land = isLandscape(c);
      final info = FittedBox(
        fit: BoxFit.scaleDown,
        child: _DeskInfo(timer: timer, quietCount: quietCount),
      );
      final panel = FittedBox(
        fit: BoxFit.scaleDown,
        child: _TimerPanel(timer: timer, device: device),
      );
      return SafeArea(
        child: Padding(
          // The bottom gap keeps the timer buttons clear of the page controls.
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 72),
          child: land
              ? Row(
                  children: [
                    Expanded(child: Center(child: info)),
                    const SizedBox(width: 24),
                    Expanded(child: Center(child: panel)),
                  ],
                )
              : Column(
                  children: [
                    Expanded(flex: 4, child: Center(child: info)),
                    const SizedBox(height: 16),
                    Expanded(flex: 5, child: Center(child: panel)),
                  ],
                ),
        ),
      );
    },
  );
}

class _DeskInfo extends StatelessWidget {
  const _DeskInfo({required this.timer, required this.quietCount});
  final StudyTimer timer;
  final ValueListenable<int> quietCount;

  @override
  Widget build(BuildContext context) {
    final s = SettingsScope.of(context);
    final battery = Services.of(context).battery;
    return ClockBuilder(
      builder: (context, now) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(s.t.longDate(now), style: sf(22, color: Palette.secondary)),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(formatTime(now, s.use24h), style: sf(112, weight: FontWeight.w600, tabular: true, height: 1.05)),
              const SizedBox(width: 8),
              Text(two(now.second), style: sf(34, color: Palette.tertiary, tabular: true)),
              if (!s.use24h) ...[const SizedBox(width: 6), Text(amPm(now), style: sf(22, color: Palette.tertiary))],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListenableBuilder(
                listenable: battery,
                builder: (context, _) => _Status(
                  icon: battery.charging
                      ? CupertinoIcons.battery_charging
                      : battery.level >= 0 && battery.level <= 20
                      ? CupertinoIcons.battery_25
                      : CupertinoIcons.battery_100,
                  text: battery.level < 0 ? '–' : '${battery.level}%',
                  label: battery.charging ? 'Battery, charging' : 'Battery',
                  color: !battery.charging && battery.level >= 0 && battery.level <= 20 ? Palette.red : Palette.secondary,
                ),
              ),
              const SizedBox(width: 22),
              ListenableBuilder(
                listenable: timer,
                builder: (context, _) =>
                    _Status(icon: CupertinoIcons.book, text: formatStudyTotal(timer.focusedToday), label: 'Studied today'),
              ),
              // Only how many arrived: never who wrote or what they said.
              ValueListenableBuilder<int>(
                valueListenable: quietCount,
                builder: (context, count, _) => count == 0
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(left: 22),
                        child: _Status(
                          icon: CupertinoIcons.bell,
                          text: count > 99 ? '99+' : '$count',
                          label: 'New notifications',
                          color: Palette.tertiary,
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.icon, required this.text, required this.label, this.color = Palette.secondary});
  final IconData icon;
  final String text, label;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$label: $text',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 7),
        Text(text, style: sf(17, color: color, tabular: true)),
      ],
    ),
  );
}

class _TimerPanel extends StatefulWidget {
  const _TimerPanel({required this.timer, required this.device});
  final StudyTimer timer;
  final StudyDevice device;

  @override
  State<_TimerPanel> createState() => _TimerPanelState();
}

class _TimerPanelState extends State<_TimerPanel> {
  static const _names = {StudyMode.focus: 'Focus', StudyMode.rest: 'Break', StudyMode.stopwatch: 'Stopwatch'};
  bool _torchFailed = false;

  StudyTimer get _timer => widget.timer;

  Future<void> _torch() async {
    HapticFeedback.lightImpact();
    final ok = await widget.device.toggleTorch();
    if (mounted) setState(() => _torchFailed = !ok);
  }

  void _whiteScreen() {
    HapticFeedback.mediumImpact();
    showScreenLight(context, widget.device);
  }

  String get _caption {
    if (_torchFailed) return 'Flashlight is not available right now';
    if (_timer.justFinished == StudyMode.focus) return 'Session done. Time for a break.';
    if (_timer.justFinished == StudyMode.rest) return 'Break is over. Ready to focus?';
    if (_timer.running) {
      final n = _timer.sessionsToday;
      return n == 0 ? '' : '$n ${n == 1 ? 'session' : 'sessions'} done today';
    }
    return 'Hold the flashlight for a white screen';
  }

  @override
  Widget build(BuildContext context) {
    final s = SettingsScope.of(context);
    return ListenableBuilder(
      listenable: _timer,
      builder: (context, _) {
        final running = _timer.running;
        final stopwatch = _timer.mode == StudyMode.stopwatch;
        return SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Quiet(
                visible: !running,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final mode in StudyMode.values)
                      _ModeButton(
                        label: _names[mode]!,
                        selected: mode == _timer.mode,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _timer.setMode(mode);
                        },
                      ),
                  ],
                ),
              ),
              Row(
                children: [
                  _Quiet(
                    visible: !_timer.started && !stopwatch,
                    child: _IconBtn(
                      icon: CupertinoIcons.minus,
                      label: 'Shorter by ${StudyTimer.step} minutes',
                      onTap: () => _timer.adjust(-StudyTimer.step),
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 92,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ClockBuilder(
                          builder: (context, _) {
                            // Round up, so a countdown starts on its full length.
                            final time = stopwatch
                                ? _timer.elapsed
                                : Duration(seconds: (_timer.remaining.inMilliseconds / 1000).ceil());
                            return Text(
                              formatStudyTime(time),
                              style: sf(80, weight: FontWeight.w500, tabular: true, height: 1.1),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  _Quiet(
                    visible: !_timer.started && !stopwatch,
                    child: _IconBtn(
                      icon: CupertinoIcons.plus,
                      label: 'Longer by ${StudyTimer.step} minutes',
                      onTap: () => _timer.adjust(StudyTimer.step),
                    ),
                  ),
                ],
              ),
              ClockBuilder(
                builder: (context, _) => Container(
                  width: 240,
                  height: 3,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: stopwatch ? null : Palette.card2,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: FractionallySizedBox(
                    widthFactor: _timer.progress,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: s.accent, borderRadius: BorderRadius.circular(2)),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: widget.device.torch,
                    builder: (context, on, _) => _IconBtn(
                      icon: on ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
                      label: on ? 'Turn flashlight off' : 'Turn flashlight on',
                      holdLabel: 'White screen',
                      size: 60,
                      background: on ? Palette.label : Palette.card,
                      color: on ? Palette.bg : Palette.label,
                      onTap: _torch,
                      onHold: _whiteScreen,
                    ),
                  ),
                  _IconBtn(
                    icon: running ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                    label: running ? 'Stop' : 'Start',
                    size: 72,
                    background: running ? Palette.card2 : s.accent,
                    color: running
                        ? Palette.label
                        : s.accent.computeLuminance() > 0.35
                        ? Palette.bg
                        : Palette.label,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _timer.toggle();
                    },
                  ),
                  _IconBtn(
                    icon: CupertinoIcons.arrow_counterclockwise,
                    label: 'Reset',
                    size: 60,
                    background: Palette.card,
                    onTap: _timer.started
                        ? () {
                            HapticFeedback.lightImpact();
                            _timer.reset();
                          }
                        : null,
                  ),
                  _IconBtn(
                    icon: s.studySound ? CupertinoIcons.speaker_2 : CupertinoIcons.speaker_slash,
                    label: s.studySound ? 'End sound on' : 'End sound off, vibration only',
                    size: 60,
                    background: Palette.card,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      s.studySound = !s.studySound;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 20,
                child: Text(_caption, maxLines: 1, style: sf(14, weight: FontWeight.w500, color: Palette.secondary)),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Hides controls without moving the ones that stay.
class _Quiet extends StatelessWidget {
  const _Quiet({required this.visible, required this.child});
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !visible,
    child: ExcludeSemantics(
      excluding: !visible,
      child: AnimatedOpacity(opacity: visible ? 1 : 0, duration: Motion.duration(context, 250), child: child),
    ),
  );
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: selected,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Text(label, style: sf(17, color: selected ? Palette.label : Palette.tertiary)),
      ),
    ),
  );
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.onHold,
    this.holdLabel,
    this.size = 48,
    this.background,
    this.color = Palette.label,
  });
  final IconData icon;
  final String label;
  final String? holdLabel;
  final double size;
  final Color? background;
  final Color color;
  final VoidCallback? onTap, onHold;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    label: label,
    onLongPressHint: holdLabel,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      // A disabled button still absorbs the tap instead of opening page controls.
      onTap: onTap ?? () {},
      onLongPress: onHold,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: size * 0.42, color: onTap == null ? Palette.tertiary : color),
      ),
    ),
  );
}

/// Turns the display into a lamp. It is a route above StandBy, so Night Mode
/// cannot tint it, and one tap anywhere closes it.
Future<void> showScreenLight(BuildContext context, StudyDevice device) async {
  final settings = SettingsScope.read(context);
  unawaited(device.screenLight(true, keepAwake: settings.keepAwake));
  await Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (context, _, _) => Semantics(
        button: true,
        label: 'Turn white screen off',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            // A second quick tap must not pop StandBy itself.
            if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
          },
          child: const ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox.expand()),
        ),
      ),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ),
  );
  await device.screenLight(false, keepAwake: settings.keepAwake);
}
