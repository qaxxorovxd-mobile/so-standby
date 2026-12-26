<p align="center">
  <img src="assets/icon/icon.png" width="120" alt="So StandBy icon" />
</p>

<h1 align="center">So StandBy</h1>

<p align="center">
  An iOS‑style StandBy display for Android, built with Flutter.<br/>
  Dock your phone, turn it sideways (or not), and get a clock, weather, calendar and media screen.
</p>

<p align="center">
  <a href="https://github.com/qaxxorovxd-mobile/so-standby/releases/latest"><b>⬇ Download the latest APK</b></a>
</p>

<p align="center">
  <img src="docs/screenshots/analog-weather.jpg" width="49%" />
  <img src="docs/screenshots/date-weather.jpg" width="49%" />
  <img src="docs/screenshots/analog-calendar.jpg" width="49%" />
  <img src="docs/screenshots/solar.jpg" width="49%" />
</p>

## Features

- **24 StandBy views.** Swipe left or right through 14 pages. On the Clock page, swipe up or down to pick one of 10 clock styles.
- **Portrait and landscape.** Every view has its own layout for each orientation.
- **iOS look.** Black background, Apple system colors, and Inter typography (the closest open font to SF Pro) in bold weights with tabular digits.
- **Live weather.** Uses [Open‑Meteo](https://open-meteo.com) (no API key), your current location or a city you pick, and shows hourly forecasts.
- **Media controls.** Shows what's playing in Spotify, YouTube Music or any app with a media session, with album art, progress, and play/pause/skip.
- **Night Mode.** A red, sleep‑friendly tint that you can set to Off, Auto (22:00–06:00) or On, or toggle from the moon button.
- **Burn‑in protection.** Content shifts a few pixels every minute.
- **Keep screen on.** Optional, controlled by a setting.
- **Personalization.** 11 accent colors, 12/24‑hour time, °C/°F, and a smooth sweeping second hand.

### ⚡ Charging animation

When you plug in while the app is open, So StandBy jumps straight to the **Batteries** stand and plays a charging animation:

- **Cable (USB‑C):** an energy stream with particles flies in from the edge where the port is. The app reads the screen rotation to find that edge: bottom in portrait, left or right in landscape. The stream plugs into the battery ring and fills it to your charge level.
- **Wireless:** a shimmering MagSafe‑style ring blooms from the center, then settles into the battery ring.

After the animation, a **‹ Back** button slides in on the left edge for 3 seconds and takes you back to the page you were on.
You can preview both animations, or turn the feature off, in **Settings → Charging**.

<p align="center">
  <img src="docs/screenshots/charging-cable.jpg" width="49%" />
  <img src="docs/screenshots/charging-wireless.jpg" width="49%" />
</p>

### 📚 Study page

A still, dark desk page. It is the last page, so swiping right from the first page opens it.

- Exact time with seconds, today's date, battery level and how long you have studied today.
- **Focus** and **Break** countdowns (5-minute steps) and a **Stopwatch**, with start, stop and reset. The mode and length controls disappear while the timer runs. The timer keeps its place if you change page or close the app.
- **Flashlight button:** tap it for the rear flashlight, or hold it to turn the whole screen white at full brightness. Tap anywhere to turn the white screen off.
- When a countdown ends the phone vibrates and plays one short sound. The speaker button turns the sound off. The alert needs So StandBy to be running; if Android has closed it, the timer shows as finished the next time you open the app.
- Notifications appear only as a number, with no sender or text. StandBy Focus stays on here even if notification animations are off. Blocking system pop-ups needs the same Do Not Disturb access as the banners below.
- Plugging in a charger does not start the charging animation on this page.

### Notification banners

New, alerting notifications appear as an animated glass capsule while StandBy is open. The capsule expands into a message card, stays for six seconds, then folds away. Swipe up or sideways, or use the close button, to dismiss the banner. Tap an actionable notification to open its source app.

Enable **Settings → Notifications → Notification Access** and **StandBy Focus**. Focus requires Android 10+ and Android's **Do Not Disturb access** for So StandBy. A one-time setup prompt links to that permission. Notification animations and message previews can be switched off independently; **Preview Notification** works without a real message.

- Focus creates a temporary, app-owned automatic DND rule before notifications arrive. It blocks message heads-up banners and message sounds; calls, repeat callers, alarms, media and system sounds remain allowed. Notifications remain in Android's shade.
- In-app banners are shown only when Android's ranking confirms that the notification's peeking effect was suppressed. Without access, on older Android versions, while Focus is starting, or for channels that bypass DND, Android handles presentation without a second in-app banner.
- Existing DND prevents Focus from starting. If an overlapping mode makes the consolidated policy more restrictive, in-app banners stop. User rules are never removed or rewritten.
- Leaving StandBy, opening settings, charging animations, disabling notification animations, or disconnecting notification access releases the rule. A separate bound service releases it when the UI process disconnects; stale app-owned rules are cleaned on the next session.
- Message text is always hidden on a locked phone. Secret notifications are not shown.
- Silent, ongoing, grouped summary, media, call and alarm notifications do not trigger in-app banners.
- Bursts are limited to three waiting cards, and updates replace matching notifications. Old notifications are never replayed when returning to StandBy.
- Night Mode uses a dim red presentation. The system's reduced-motion preference removes entrance and exit movement.
- Notification content is held only in memory while displayed or queued, and is cleared when leaving StandBy.

### Pages (swipe sideways)

| # | Page | # | Page |
|---|------|---|------|
| 1 | Smart: time, date, weather and hourly forecast | 8 | World Clock: Cupertino, New York, London, Tokyo |
| 2 | **Clock: 10 styles (swipe up/down)** | 9 | Analog + Batteries |
| 3 | Analog + Weather | 10 | Day Progress: day, week, month and year rings |
| 4 | Date + Weather | 11 | Date + Calendar |
| 5 | Analog + Calendar | 12 | Stopwatch with laps |
| 6 | Digital + Calendar | 13 | Now Playing (media controls) |
| 7 | Weather forecast card | 14 | **Study: clock, timer and lights without distractions** |

### Clock styles (swipe up/down)

Digital · Analog · Solar · Float · Flip · Glow · Word Clock · Dot Matrix · Duotone · Ring

<p align="center">
  <img src="docs/screenshots/smart.jpg" width="49%" />
  <img src="docs/screenshots/world-clock.jpg" width="49%" />
  <img src="docs/screenshots/forecast.jpg" width="49%" />
  <img src="docs/screenshots/day-progress.jpg" width="49%" />
  <img src="docs/screenshots/word-clock.jpg" width="49%" />
  <img src="docs/screenshots/dot-matrix.jpg" width="49%" />
</p>

## Gestures

| Gesture | Action |
|---|---|
| Swipe left / right | Next / previous page |
| Swipe up / down (Clock page) | Change clock style |
| Tap | Show page dots, Night Mode and Settings buttons |
| Long‑press | Open Settings |

## Permissions

On first launch, So StandBy asks for:

- **Location**, to show weather for your city. You can type a city in Settings instead.
- **Notification access**, for the Now Playing media controls and in-app notification banners.
- **Do Not Disturb access**, for StandBy Focus to block system message pop-ups while StandBy is open (Android 10+).

Nothing is collected or uploaded. The only network calls are to Open‑Meteo, to fetch the forecast.

## Install

1. Download `SoStandBy-x.y.z.apk` from [Releases](https://github.com/qaxxorovxd-mobile/so-standby/releases).
2. Open it on your Android phone and allow installing from this source.
3. Launch **So StandBy**, grant permissions, then dock your phone.

Requires Android 7.0 (API 24) or newer.

## Build from source

```bash
flutter pub get
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk
```

Built with Flutter 3.50 / Dart 3.14.

### Project layout

```
lib/
  core/        settings, l10n strings, clock ticker, text styles
  services/    weather (Open‑Meteo), media (MethodChannel), battery, power (EventChannel)
  widgets/     analog clock painter, tiles, media card, charging animation overlay
  screens/     onboarding, StandBy pager, pages, clock styles, settings sheet
android/app/src/main/kotlin/…
  MainActivity.kt          media session bridge + power events (plug type, display rotation)
  MediaListenerService.kt  notification listener that unlocks media sessions
```

## Credits

- Weather data: [Open‑Meteo](https://open-meteo.com)
- Font: [Inter](https://rsms.me/inter/) (SIL Open Font License)
- Inspired by Apple's StandBy. This is an independent project and is not affiliated with Apple.
