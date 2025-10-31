// Test basique de l'application Chat Bluetooth SPP

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chatbluetooth/app.dart';

void main() {
  testWidgets('App launches with home page', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const ProviderScope(
        child: ChatBluetoothApp(),
      ),
    );

    // Verify that home page is displayed with mode selection buttons
    expect(find.text('Chat Bluetooth SPP'), findsOneWidget);
    expect(find.text('Mode Client'), findsOneWidget);
    expect(find.text('Mode Serveur'), findsOneWidget);
    expect(find.byIcon(Icons.bluetooth), findsOneWidget);
  });
}
