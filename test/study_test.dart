import 'package:battery_plus/battery_plus.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Material;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:so_standby/core/clock.dart';
import 'package:so_standby/core/services_scope.dart';
import 'package:so_standby/core/settings.dart';
import 'package:so_standby/screens/standby_screen.dart';
import 'package:so_standby/screens/study_page.dart';
import 'package:so_standby/services/battery.dart';
import 'package:so_standby/services/media.dart';
import 'package:so_standby/services/power.dart';
import 'package:so_standby/services/study.dart';
import 'package:so_standby/services/weather.dart';

import 'ui_layout_test.dart' show capture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    Clock.instance; // Outlives the fake-async test zone.
    final inter = FontLoader('Inter');
    for (final weight in [400, 500, 600, 700, 800, 900]) {
      inter.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
    }
    await inter.load();
    await (FontLoader(
      'packages/cupertino_icons/CupertinoIcons',
    )..addFont(rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'))).load();
  });

  group('StudyTimer', () {
    late AppSettings settings;
    late DateTime now;
    late List<StudyMode> finished;
    StudyTimer make() {
      final t = StudyTimer(settings, now: () => now, onFinished: finished.add);
      addTearDown(t.dispose);
      return t;
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await AppSettings.load();
      now = DateTime(2026, 5, 4, 10);
      finished = [];
    });

    test('counts down, pauses and resumes exactly', () {
      final t = make()..start();
      now = now.add(const Duration(minutes: 10));
      expect(t.remaining, const Duration(minutes: 15));
      t.pause();
      now = now.add(const Duration(hours: 1));
      expect(t.remaining, const Duration(minutes: 15));
      expect(t.focusedToday, const Duration(minutes: 10));
      t.start();
      now = now.add(const Duration(minutes: 5));
      expect(t.remaining, const Duration(minutes: 10));
      expect(t.focusedToday, const Duration(minutes: 15));
    });

    test('finishing focus credits its length once and prepares a break', () {
      final t = make()..start();
      now = now.add(const Duration(minutes: 40));
      t.checkDeadline();
      t.checkDeadline();
      expect(finished, [StudyMode.focus]);
      expect(t.mode, StudyMode.rest);
      expect(t.running, isFalse);
      expect(t.sessionsToday, 1);
      expect(t.focusedToday, const Duration(minutes: 25));
      t.start();
      now = now.add(const Duration(minutes: 5));
      t.checkDeadline();
      expect(t.mode, StudyMode.focus);
      expect(t.focusedToday, const Duration(minutes: 25));
    });

    test('a running timer survives a restart; one that ended does not alert late', () {
      make().start();
      now = now.add(const Duration(minutes: 5));
      final again = make();
      expect(again.running, isTrue);
      expect(again.remaining, const Duration(minutes: 20));
      now = now.add(const Duration(hours: 3));
      final late = make();
      expect(late.running, isFalse);
      expect(late.justFinished, StudyMode.focus);
      expect(late.focusedToday, const Duration(minutes: 25));
      expect(finished, isEmpty);
    });

    test('today only counts time after midnight', () {
      now = DateTime(2026, 5, 4, 23, 50);
      final t = make()
        ..setMode(StudyMode.stopwatch)
        ..start();
      now = DateTime(2026, 5, 5, 0, 20);
      expect(t.focusedToday, const Duration(minutes: 20));
      t.pause();
      expect(t.elapsed, const Duration(minutes: 30));
      expect(t.focusedToday, const Duration(minutes: 20));
      now = DateTime(2026, 5, 6, 9);
      expect(t.focusedToday, Duration.zero);
    });

    test('length stays in range and is locked once started', () {
      final t = make();
      for (var i = 0; i < 10; i++) {
        t.adjust(-StudyTimer.step);
      }
      expect(t.minutes, 5);
      t.start();
      t.adjust(StudyTimer.step);
      expect(t.minutes, 5);
    });
  });

  testWidgets('study page in StandBy: lights, timer and quiet notifications', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('so_standby/study'), (call) async {
      calls.add('${call.method}:${call.arguments}');
      return call.method != 'torchState';
    });
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
      (_) async => const StandardMessageCodec().encodeMessage(<Object?>[null]),
    );
    messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/battery'), (_) async => 82);
    for (final name in ['so_standby/power', 'dev.fluttercommunity.plus/charging']) {
      messenger.setMockStreamHandler(EventChannel(name), MockStreamHandler.inline(onListen: (_, _) {}));
    }
    MockStreamHandlerEventSink? notifications;
    messenger.setMockStreamHandler(
      const EventChannel('so_standby/notifications'),
      MockStreamHandler.inline(onListen: (_, sink) { notifications = sink; }),
    );
    SharedPreferences.setMockInitialValues({'page': 13, 'night': 0, 'hintShown': '1', 'onboarded': true, 'focusExplained': '1', 'city': 'Test', 'cityLat': 1.0, 'cityLon': 1.0});
    final settings = await AppSettings.load();
    final battery = BatteryService()
      ..level = 82
      ..state = BatteryState.discharging;
    final media = MediaService();
    final power = PowerService();
    final weather = WeatherService(settings);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(844, 390);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SettingsScope(
        settings: settings,
        child: Services(
          weather: weather,
          media: media,
          battery: battery,
          power: power,
          child: RepaintBoundary(
            key: const ValueKey('capture'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              builder: (_, child) => Material(color: const Color(0xFF000000), child: child),
              home: const StandbyScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(StudyPage), findsOneWidget);
    await capture(tester, 'study-landscape');

    // A notification leaves a number, never its text.
    notifications!.success({'type': 'posted', 'key': 'a', 'app': 'Chat', 'title': 'Secret title', 'body': 'Secret body'});
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Secret title'), findsNothing);
    expect(find.bySemanticsLabel('New notifications: 1'), findsOneWidget);

    // Tap: flashlight. Hold: white screen, closed by a tap anywhere.
    calls.clear();
    await tester.tap(find.bySemanticsLabel('Turn flashlight on'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(calls, ['setTorch:true']);
    calls.clear();
    await tester.longPress(find.bySemanticsLabel('Turn flashlight on'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.bySemanticsLabel('Turn white screen off'), findsOneWidget);
    expect(calls, ['fullBrightness:true']);
    await tester.tapAt(const Offset(60, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.bySemanticsLabel('Turn white screen off'), findsNothing);
    expect(calls, ['fullBrightness:true', 'fullBrightness:false']);

    await tester.tap(find.bySemanticsLabel('Start'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.bySemanticsLabel('Stop'), findsOneWidget);
    await capture(tester, 'study-running');
    await tester.tap(find.bySemanticsLabel('Stop'));
    await tester.pump(const Duration(milliseconds: 500));

    for (final size in [const Size(390, 844), const Size(320, 568), const Size(568, 320)]) {
      tester.view.physicalSize = size;
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await capture(tester, 'study-${size.width.toInt()}');
    }
    await tester.pumpWidget(const SizedBox());
    battery.dispose();
    media.dispose();
    power.dispose();
    weather.dispose();
    settings.dispose();
    await tester.pump(const Duration(seconds: 10));
  });

  tearDownAll(() => Clock.instance.dispose());
}
