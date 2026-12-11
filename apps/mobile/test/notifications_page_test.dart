import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synapse/core/notifications/app_notification.dart';
import 'package:synapse/features/notifications/notifications_page.dart';

// =============================================================================
// NOTIFICATIONS LIST
// =============================================================================
// One list, no Read/Unread tabs: the row background says which one it is, and
// opening a row reads it for good.

const Color unreadTint = Color(0xFFF0F6FF);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    notificationsNotifier.value = [
      AppNotification(
        id: 'n1',
        title: 'Payment received',
        message: 'Received ৳100.00 from a@city',
        createdAt: DateTime.now(),
      ),
    ];
    // Each case starts as a fresh launch would before the primed answer.
    readIdsNotifier.value = <String>{};
    readIdsPrimed = false;
    notificationsLoadingNotifier.value = false;
  });

  /// The tinted `Container` the message sits in.
  Color? rowColor(WidgetTester tester, Finder message) {
    final row = tester.widget<Container>(
      find.ancestor(of: message, matching: find.byType(Container)).first,
    );
    return row.color;
  }

  testWidgets('the tabs are gone and the row carries the unread tint', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    // No tab bar at all: neither label survives.
    expect(find.byType(TabBar), findsNothing);
    expect(find.text('Read'), findsNothing);
    expect(find.text('Unread'), findsNothing);

    final message = find.text('Received ৳100.00 from a@city');
    expect(message, findsOneWidget);
    expect(rowColor(tester, message), unreadTint);
  });

  testWidgets('opening a row clears the tint and it stays read', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    final message = find.text('Received ৳100.00 from a@city');
    await tester.tap(message);
    await tester.pumpAndSettle();

    // The tap opens the sheet; dismiss it and look at the row underneath.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(rowColor(tester, message), Colors.transparent);

    // One way: tapping again does not un-read it.
    await tester.tap(message);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(rowColor(tester, message), Colors.transparent);
  });

  testWidgets('Read all marks everything on screen read', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    final message = find.text('Received ৳100.00 from a@city');
    expect(rowColor(tester, message), unreadTint);

    await tester.tap(find.text('Read all'));
    await tester.pumpAndSettle();

    expect(rowColor(tester, message), Colors.transparent);
  });

  testWidgets('a credit and a debit use the payments list icons and colours', (
    tester,
  ) async {
    notificationsNotifier.value = [
      AppNotification(
        id: 'in',
        title: 'Payment received',
        message: 'Received ৳100.00 from a@city',
        createdAt: DateTime.now(),
      ),
      AppNotification(
        id: 'out',
        title: 'Payment sent',
        message: 'Sent ৳250.00 to b@city',
        createdAt: DateTime.now(),
      ),
    ];
    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    // The payments list's own two glyphs, for the same two directions.
    final inIcon = find.byIcon(Icons.file_download_outlined);
    final outIcon = find.byIcon(Icons.file_upload_outlined);
    expect(inIcon, findsOneWidget);
    expect(outIcon, findsOneWidget);

    // The crossed diagonals that read as "swap" stay gone.
    expect(find.byIcon(Icons.south_west_rounded), findsNothing);
    expect(find.byIcon(Icons.north_east_rounded), findsNothing);

    expect(tester.widget<Icon>(inIcon).color, const Color(0xFF059669));
    expect(tester.widget<Icon>(outIcon).color, const Color(0xFFE53935));
  });

  testWidgets('icon, message and dot sit on one midline', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    final row = tester.widget<Row>(
      find
          .ancestor(
            of: find.text('Received ৳100.00 from a@city'),
            matching: find.byType(Row),
          )
          .first,
    );
    expect(row.crossAxisAlignment, CrossAxisAlignment.center);

    final iconCenter = tester.getCenter(
      find.byIcon(Icons.file_download_outlined),
    );
    final textCenter = tester.getCenter(
      find.text('Received ৳100.00 from a@city'),
    );
    expect((iconCenter.dy - textCenter.dy).abs(), lessThan(1.0));
  });

  testWidgets('the first frame already knows what is read', (tester) async {
    // What the startup prime leaves in memory for this account.
    readIdsNotifier.value = <String>{'n1'};
    readIdsPrimed = true;

    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));

    // One frame in, the row is already read: no tint to strip a frame later,
    // and nothing blank first either.
    final message = find.text('Received ৳100.00 from a@city');
    expect(message, findsOneWidget);
    expect(rowColor(tester, message), Colors.transparent);
  });

  testWidgets('the row icon sits in a circle', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    final tile = tester.widget<Container>(
      find
          .ancestor(
            of: find.byIcon(Icons.file_download_outlined),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = tile.decoration! as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    expect(decoration.borderRadius, isNull);
  });

  testWidgets('an unanswered first read claims nothing', (tester) async {
    // A first launch: no cache, and the bank has not answered yet.
    notificationsNotifier.value = [];
    notificationsLoadingNotifier.value = true;

    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    // No empty claim while the answer is still out.
    expect(find.text('No notification yet!'), findsNothing);

    // Once it answers and there is still nothing, the empty state is true.
    notificationsLoadingNotifier.value = false;
    await tester.pumpAndSettle();
    expect(find.text('No notification yet!'), findsOneWidget);
  });

  testWidgets('tapping a row opens its detail sheet', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Received ৳100.00 from a@city'));
    await tester.pumpAndSettle();

    // The message once on the row, once in the sheet.
    expect(find.text('Received ৳100.00 from a@city'), findsNWidgets(2));
    expect(find.text('When'), findsOneWidget);
    expect(find.text('View transactions'), findsOneWidget);
  });
}
