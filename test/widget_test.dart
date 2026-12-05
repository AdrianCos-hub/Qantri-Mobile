import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qantri/features/customer_flow/presentation/widgets/queue_status_badge.dart';

void main() {
  testWidgets('QueueStatusBadge renders correct label for waiting status',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: QueueStatusBadge(status: 'waiting'),
        ),
      ),
    );
    expect(find.text('Menunggu'), findsOneWidget);
  });

  testWidgets('QueueStatusBadge renders correct label for calling status',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: QueueStatusBadge(status: 'calling'),
        ),
      ),
    );
    expect(find.text('Dipanggil'), findsOneWidget);
  });
}
