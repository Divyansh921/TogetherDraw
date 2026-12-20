import 'package:flutter_test/flutter_test.dart';

import 'package:togetherdraw/main.dart';

void main() {
  testWidgets('app renders the TogetherDraw placeholder', (tester) async {
    await tester.pumpWidget(const TogetherDrawApp());

    expect(find.text('TogetherDraw'), findsOneWidget);
  });
}
