import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:class_snap/app.dart';

void main() {
  testWidgets('ClassSnapApp renders dashboard title', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: ClassSnapApp(),
      ),
    );
    await tester.pump();
    expect(find.text('Class Snap'), findsOneWidget);
  });
}
