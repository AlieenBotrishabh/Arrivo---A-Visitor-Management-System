import 'package:arrivo/theme.dart';
import 'package:arrivo/widgets/status_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// This file also stops `flutter create .` from adding its default counter test.
void main() {
  testWidgets('status badge shows a readable status', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const Scaffold(body: StatusBadge('PENDING_APPROVAL')),
    ));

    expect(find.text('Pending approval'), findsOneWidget);
  });
}
