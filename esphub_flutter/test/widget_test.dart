import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:esphub/app.dart';
import 'package:esphub/data/settings.dart';

void main() {
  testWidgets('底部三项 + PageView 三页', (WidgetTester tester) async {
    final s = AppSettings();
    await tester.pumpWidget(ESPhubApp(settings: s));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
    expect(find.byIcon(Icons.developer_board_rounded), findsWidgets);
  });
}
