import 'package:digital_footprint_cleaner/main.dart';
import 'package:flutter/material.dart' show Scrollable;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows dashboard and navigation destinations',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DigitalFootprintCleanerApp());

    expect(find.text('Panoramica'), findsNWidgets(2));
    expect(find.text('Account individuati'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Inizia in sicurezza'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Inizia in sicurezza'), findsOneWidget);

    await tester.tap(find.text('Scansione'));
    await tester.pumpAndSettle();

    expect(find.text('Scansione email'), findsOneWidget);
    expect(find.text('La connessione Gmail e la scansione saranno aggiunte '
        'dopo la verifica tecnica del flusso OAuth su ogni piattaforma.'),
        findsOneWidget);
  });
}
