import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/units/geo_point.dart';
import 'package:orion/features/sessions/presentation/driver_score_screen.dart';
import 'package:orion/features/sessions/presentation/session_summary_screen.dart';
import 'package:orion/features/shell/presentation/home_shell.dart';
import 'package:orion/services/api/api_endpoints.dart';
import 'package:orion/widgets/rl_button.dart';

import 'perseus.dart';
import 'test_circuit.dart';

/// Two drivers on one server: the app is [me], and the other acts straight on
/// Perseus, as their own phone would.
///
/// They find each other, follow each other, and share. Then what was shared is
/// taken back while it is on screen, twice: once by making it private, and once
/// by deleting the account.
///
/// [openApp] signs the app in as the driver it is given.
Future<void> runSharingFlow(
  WidgetTester tester, {
  required Future<void> Function(PerseusDriver me) openApp,
  Future<void> Function(String name)? shot,
}) async {
  final String run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final String theirName = 'bea_$run';

  final PerseusDriver me = await PerseusDriver.create('sharing-me');
  await me.setProfile(
    username: 'dale_$run',
    firstName: 'Dale',
    lastName: 'Fisher',
  );
  final PerseusDriver them = await PerseusDriver.create('sharing-them');
  await them.setProfile(
    username: theirName,
    firstName: 'Bea',
    lastName: 'Lindqvist',
  );
  final TestCircuit circuit = TestCircuit(
    centre: const GeoPoint(latitude: 39.20, longitude: -116.40),
  );
  await them.addTrack('Sharing Raceway', circuit);
  final String theirs = await them.addSession(
    TestDrive(circuit, paces: const <double>[0.95, 0.97, 1, 0.98, 0.99, 0.96]),
  );
  final String myId = await me.id();
  final String theirId = await them.id();

  final _Hand hand = _Hand(tester);
  Future<void> picture(String name) async {
    await hand.settle();
    await shot?.call(name);
  }

  await openApp(me);
  await hand.waitFor(find.byType(HomeShell));

  // 1. A private driver is found by their whole username and no less.
  await hand.openMenu('Shared with you');
  await hand.waitFor(find.text('Nothing shared yet'));
  await hand.tap(find.text('Find drivers'));
  final Finder field = find.byType(EditableText).last;
  await hand.waitFor(field);
  await tester.enterText(field, theirName.substring(0, theirName.length - 1));
  await hand.waitFor(find.text('No driver found'));
  await tester.enterText(field, '@$theirName');
  await hand.waitFor(find.text('Bea L.'));
  // Nothing of theirs can be read yet, whatever the request.
  await _expectClosed(me, theirId, theirs);
  expect(await me.sessionsOf(theirId), isEmpty);

  // 2. Following is a request until they accept.
  await hand.tap(_button('Follow'));
  await hand.waitFor(_button('Requested'));
  await picture('50_requested');
  await _expectClosed(me, theirId, theirs);
  expect(await me.sessionsOf(theirId), isEmpty);
  await them.acceptFollower(myId);

  // 3. Their page opens, and so does the session on it.
  await hand.tap(find.text('Bea L.'));
  await hand.waitFor(find.text('Bea Lindqvist'));
  await hand.waitFor(find.text('Sharing Raceway'));
  await picture('51_their_profile');
  await hand.tap(find.text('Sharing Raceway'));
  await hand.waitFor(find.byType(SessionSummaryScreen));
  await hand.scrollTo(find.text('Driver score'));
  expect(find.bySemanticsLabel('More options'), findsNothing);
  await picture('52_their_session');
  await _expectReadOnly(me, theirs);

  // 4. They make it private while one of its pages is open.
  await hand.tap(find.text('Pace'));
  await hand.waitFor(find.byType(DriverScoreScreen));
  await them.setSessionVisibility(theirs, 'private');
  await hand.waitFor(find.text("This session isn't available"));
  expect(find.byType(DriverScoreScreen), findsNothing);
  await picture('53_taken_back');
  await hand.tap(_button('Back'));
  await hand.waitFor(find.text('No sessions to see'));
  await hand.backTo(find.byType(HomeShell));

  // 5. They ask to follow back. It is answered from the profile.
  // Being followed by me opens nothing of mine.
  expect(await them.statusOf('GET', ApiEndpoints.driverPhoto(myId)), 404);
  expect(await _canView(them, myId), isFalse);
  await them.follow(myId);
  await hand.openMenu('Profile');
  await hand.pull();
  await hand.tap(find.text('1 follow request'));
  await hand.waitFor(find.text('Bea Lindqvist'));
  await picture('54_request');
  await hand.tap(_button('Accept'));
  await hand.waitFor(find.text('No requests waiting'));
  expect(await _canView(them, myId), isTrue);
  await hand.backTo(find.byType(HomeShell));

  // 6. The private session is shared with me by name.
  await them.shareSession(theirs, myId);
  await hand.openMenu('Shared with you');
  await hand.tap(find.text('Sharing Raceway'));
  await hand.scrollTo(find.text('Driver score'));
  await picture('55_shared_by_name');

  // 7. They delete their account while it is open.
  await them.deleteAccount();
  await hand.waitFor(find.text("This session isn't available"));
  await hand.tap(_button('Back'));
  await hand.waitFor(find.text('Nothing shared yet'));
  await picture('56_account_gone');
  await _expectClosed(me, theirId, theirs);
  expect(await me.statusOf('GET', ApiEndpoints.driver(theirId)), 404);
}

Future<bool> _canView(PerseusDriver driver, String other) async =>
    (await driver.profileOf(other))['can_view'] == true;

Finder _button(String label) => find.widgetWithText(RlButton, label);

/// Every way in answers as if it weren't there.
Future<void> _expectClosed(
  PerseusDriver me,
  String driverId,
  String sessionId,
) async {
  for (final String path in <String>[
    ApiEndpoints.driverPhoto(driverId),
    ApiEndpoints.sharedSession(sessionId),
    '${ApiEndpoints.sharedSession(sessionId)}/laps',
    '${ApiEndpoints.sharedSession(sessionId)}/samples',
    ApiEndpoints.session(sessionId),
    ApiEndpoints.sessionLaps(sessionId),
  ]) {
    expect(await me.statusOf('GET', path), 404, reason: path);
  }
}

/// Being able to see a session gives no way to change it.
Future<void> _expectReadOnly(PerseusDriver me, String sessionId) async {
  for (final (String method, String path, Object? body)
      in <(String, String, Object?)>[
        ('DELETE', ApiEndpoints.session(sessionId), null),
        (
          'PUT',
          ApiEndpoints.sessionVisibility(sessionId),
          const <String, Object?>{'visibility': 'profile'},
        ),
        ('GET', ApiEndpoints.sessionShares(sessionId), null),
        ('GET', ApiEndpoints.session(sessionId), null),
      ]) {
    expect(await me.statusOf(method, path, body), 404, reason: '$method $path');
  }
}

/// Works the app like a driver would, waiting for a real server to answer.
class _Hand {
  const _Hand(this._tester);

  final WidgetTester _tester;

  Future<void> settle() async {
    for (int i = 0; i < 8; i++) {
      await _tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Longer than the 30 seconds between two checks of an open session.
  Future<void> waitFor(Finder finder) async {
    final Stopwatch clock = Stopwatch()..start();
    while (finder.evaluate().isEmpty) {
      if (clock.elapsed > const Duration(seconds: 45)) {
        final Iterable<String> shown = find
            .byType(Text)
            .hitTestable()
            .evaluate()
            .map((Element e) => '${(e.widget as Text).data}');
        fail('Waited 45 s for $finder. On screen: ${shown.join(' | ')}');
      }
      await _tester.pump(const Duration(milliseconds: 200));
    }
    await settle();
  }

  Future<void> tap(Finder finder) async {
    await waitFor(finder);
    await _tester.ensureVisible(finder);
    await _tester.pump();
    await _tester.tap(finder);
    await settle();
  }

  Future<void> openMenu(String row) async {
    await tap(find.bySemanticsLabel(RegExp('^Menu')).hitTestable());
    await tap(find.text(row));
  }

  /// Further down a page, which isn't built until it is near.
  Future<void> scrollTo(Finder finder) async {
    final Stopwatch clock = Stopwatch()..start();
    while (finder.evaluate().isEmpty &&
        clock.elapsed < const Duration(seconds: 20)) {
      await _tester.drag(
        find.byType(Scrollable).hitTestable().first,
        const Offset(0, -120),
      );
      await settle();
    }
    await waitFor(finder);
  }

  /// Pulls the page on screen down to refresh it.
  Future<void> pull() async {
    await _tester.drag(
      find.byType(Scrollable).hitTestable().first,
      const Offset(0, 400),
    );
    await settle();
  }

  Future<void> backTo(Finder page) async {
    for (int i = 0; i < 6 && page.hitTestable().evaluate().isEmpty; i++) {
      await tap(find.bySemanticsLabel('Back').hitTestable().first);
    }
    await waitFor(page.hitTestable());
  }
}
