import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_image_inspector/main.dart';

void main() {
  testWidgets('App starts and shows home screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that the home screen is displayed
    expect(find.text('Image Inspector'), findsOneWidget);
    expect(find.text('Select an image to analyze'), findsOneWidget);
    expect(find.text('Pick from Gallery'), findsOneWidget);
    expect(find.text('Capture from Camera'), findsOneWidget);
  });
}
