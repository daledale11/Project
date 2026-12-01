import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:group_task_manager/main.dart';
import 'package:group_task_manager/screens/login_screen.dart';
import 'package:group_task_manager/screens/splash_screen.dart';

void main() {
  testWidgets('splash screen keeps its design and opens local login', (
    tester,
  ) async {
    await tester.pumpWidget(const GroupTaskManagerApp());

    expect(find.text('Group Task Manager'), findsOneWidget);
    expect(find.text('Organize Together, Achieve Together.'), findsOneWidget);
    expect(find.byIcon(Icons.groups_rounded), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.byType(LoginScreen), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('splash screen fits a compact phone viewport', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const GroupTaskManagerApp());

    expect(find.text('Group Task Manager'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
