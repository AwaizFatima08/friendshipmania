// Renders the real app UI in its key states and frames each render as a captioned
// 1080x1920 Play screenshot. Copy to tool/store_screens_test.dart and fill in the TODOs.
//
//   flutter test tool/store_screens_test.dart
//
// Writes store-assets/raw/<name>.png (the bare render, 1080 px wide) and
// store-assets/screenshots/<name>.png (captioned, 1080x1920).
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:friendshipmania/data/question_bank.dart';
import 'package:friendshipmania/screens/history_screen.dart';
import 'package:friendshipmania/screens/names_screen.dart';
import 'package:friendshipmania/screens/question_screen.dart';
import 'package:friendshipmania/screens/result_screen.dart';
import 'package:friendshipmania/screens/welcome_screen.dart';
import 'package:friendshipmania/services/ads_service.dart';
import 'package:friendshipmania/services/app_services.dart';
import 'package:friendshipmania/services/audio_service.dart';
import 'package:friendshipmania/services/auth_service.dart';
import 'package:friendshipmania/services/user_data_service.dart';
import 'package:friendshipmania/theme.dart';

import '../test/fakes.dart';

/// A typical phone: 411x890 logical pixels, rendered 1080 px wide.
const logical = Size(411, 890);
const ratio = 1080 / 411;

/// Brand colours for the caption page (the app's purple → pink gradient).
const brand = Color(0xFFFF5DA2);
const brandLight = Color(0xFF7C5CF0);

/// Demo people only — never real names in store screenshots.
const demoUser = AppUser(
  uid: 'demo',
  displayName: 'Zoya',
  email: 'zoya@example.com',
  usesPassword: true,
);

final boundary = GlobalKey();

/// Real fonts: without this, flutter test draws every letter as a box (the Ahem test font).
Future<void> loadFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '/mnt/storage/projects/flutter';
  final dir = '$sdk/bin/cache/artifacts/material_fonts';
  ByteData read(String f) => ByteData.sublistView(File('$dir/$f').readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black', 'Light']) {
    roboto.addFont(Future.value(read('Roboto-$w.ttf')));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(Future.value(read('MaterialIcons-Regular.otf')))).load();
  // The app is full of emoji; phones have an emoji font, flutter test doesn't.
  final home = Platform.environment['HOME'] ?? '/home/humayun';
  final emoji = [
    '$home/.local/share/fonts/NotoColorEmoji.ttf',
    '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf',
  ].firstWhere((f) => File(f).existsSync());
  await (FontLoader('NotoColorEmoji')
        ..addFont(Future.value(ByteData.sublistView(File(emoji).readAsBytesSync()))))
      .load();
}

/// Pumps [app] at phone size inside the boundary that [shoot] captures.
Future<void> pumpApp(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = logical * ratio;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RepaintBoundary(key: boundary, child: app));
  await tester.pumpAndSettle();
}

/// One screen of the real app, wired to in-memory fakes and demo data.
Widget screen(Widget home, {AppUser? user, FakeUserDataService? data}) {
  return AppServices(
    auth: FakeAuthService(user: user),
    data: data ?? FakeUserDataService(),
    audio: NoopAudioService(),
    ads: NoopAdsService(),
    session: AppSession()..guestChosen = true,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoColorEmoji']),
      home: home,
    ),
  );
}

/// Asset images decode asynchronously; load them all before capturing.
Future<void> precacheAll(WidgetTester tester) async {
  final images = tester.widgetList<Image>(find.byType(Image)).toList();
  final ctx = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final img in images) {
      await precacheImage(img.image, ctx);
    }
  });
  await tester.pumpAndSettle();
}

/// Saves the current screen as store-assets/raw/[name].png, then frames it with [caption].
Future<void> shoot(WidgetTester tester, String name, String caption) async {
  await tester.pumpAndSettle();
  await precacheAll(tester);
  final ro = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final shot = await ro.toImage(pixelRatio: ratio);
    await _savePng(shot, 'store-assets/raw/$name.png');
    await _savePng(await _frame(shot, caption), 'store-assets/screenshots/$name.png');
  });
}

Future<void> _savePng(ui.Image img, String path) async {
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
  print('wrote $path');
}

/// 1080x1920: caption at the top, the render in a rounded phone frame running off the bottom.
Future<ui.Image> _frame(ui.Image shot, String caption) async {
  const w = 1080.0, h = 1920.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(w, h), [brandLight, brand]),
  );
  final text = TextPainter(
    text: TextSpan(
      text: caption,
      style: const TextStyle(fontFamily: 'Roboto', fontFamilyFallback: ['NotoColorEmoji'], fontSize: 72, fontWeight: FontWeight.bold, color: Colors.white, height: 1.15),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 2,
  )..layout(maxWidth: w - 140);
  text.paint(c, Offset((w - text.width) / 2, 120));
  const top = 360.0;
  final fw = w * 0.78;
  final fh = fw * shot.height / shot.width;
  final frame = Rect.fromLTWH((w - fw) / 2, top, fw, fh);
  c.drawRRect(RRect.fromRectAndRadius(frame.inflate(18), const Radius.circular(64)), Paint()..color = const Color(0xFF111111));
  c.save();
  c.clipRRect(RRect.fromRectAndRadius(frame, const Radius.circular(48)));
  c.drawImageRect(shot, Rect.fromLTWH(0, 0, shot.width.toDouble(), shot.height.toDouble()), frame,
      Paint()..filterQuality = FilterQuality.high);
  c.restore();
  return rec.endRecording().toImage(w.toInt(), h.toInt());
}

void main() {
  setUpAll(loadFonts);

  // One test per screenshot, in upload order, demo data only.
  testWidgets('01-welcome', (tester) async {
    await pumpApp(tester, screen(const WelcomeScreen()));
    await shoot(tester, '01-welcome', 'Put your friendship on trial');
  });

  testWidgets('02-names', (tester) async {
    await pumpApp(tester, screen(const NamesScreen()));
    await tester.enterText(find.byType(TextFormField).at(0), 'Zoya');
    await tester.enterText(find.byType(TextFormField).at(1), 'Sam');
    FocusManager.instance.primaryFocus?.unfocus();
    await shoot(tester, '02-names', 'Two names. Zero chill.');
  });

  testWidgets('03-question', (tester) async {
    await pumpApp(tester, screen(const QuestionScreen(yourName: 'Zoya', friendName: 'Sam')));
    await shoot(tester, '03-question', '10 unhinged questions');
  });

  testWidgets('04-verdict', (tester) async {
    final questions = questionBank.take(10).toList();
    await pumpApp(
      tester,
      screen(
        ResultScreen(
          yourName: 'Zoya',
          friendName: 'Sam',
          questions: questions,
          chosenScores: const [3, 3, 3, 3, 3, 3, 3, 2, 2, 2],
        ),
        user: demoUser,
      ),
    );
    await shoot(tester, '04-verdict', 'One brutally honest verdict');
  });

  testWidgets('05-history', (tester) async {
    SavedReport r(String id, String friend, int pct, String title, String emoji, int day) => SavedReport(
          id: id,
          yourName: 'Zoya',
          friendName: friend,
          percent: pct,
          bandTitle: title,
          bandEmoji: emoji,
          createdAt: DateTime(2026, 11, day),
        );
    final data = FakeUserDataService()
      ..seed('demo', [
        r('a', 'Sam', 90, 'Ride-or-Die Main Characters', '👑', 24),
        r('b', 'Ali', 72, 'Actual Real Friends, No Cap', '🔥', 21),
        r('c', 'Mira', 48, 'Side-Quest Besties', '🍿', 18),
        r('d', 'Dani', 31, 'Friendship, Allegedly', '🤔', 12),
        r('e', 'Rayan', 12, 'Frenemies With Wi-Fi', '❄️', 5),
      ]);
    await pumpApp(tester, screen(const HistoryScreen(uid: 'demo'), user: demoUser, data: data));
    await shoot(tester, '05-history', 'Every verdict, saved');
  });
}
