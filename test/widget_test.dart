import 'package:flutter_test/flutter_test.dart';
import 'package:gigfire/app/gigfire_app.dart';

void main() {
  testWidgets('GigFire opens to the empty task shell', (tester) async {
    await tester.pumpWidget(const GigFireApp());

    expect(find.text('GigFire'), findsOneWidget);
    expect(find.text('My tasks'), findsOneWidget);
    expect(find.text('No tasks yet'), findsOneWidget);
  });
}
