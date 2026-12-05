import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verixa/core/widgets/guided_tour.dart';

void main() {
  testWidgets('guide closes when its page is closed with Back', (tester) async {
    final key = GlobalKey();
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: nav,
      home: const Scaffold(body: Text('Home')),
    ));

    nav.currentState!.push(MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        body: Center(child: TextButton(key: key, onPressed: () {}, child: const Text('New resume'))),
      ),
    ));
    await tester.pumpAndSettle();

    final page = key.currentContext!;
    showGuidedTour(page, [TourStep(target: key, title: 'Start a new resume', body: 'Tip')]);
    await tester.pumpAndSettle();
    expect(find.text('Start a new resume'), findsOneWidget);

    // The phone's Back button pops the page under the guide.
    nav.currentState!.pop();
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Start a new resume'), findsNothing);
  });
}
