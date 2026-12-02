import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';

Future<void> _pump(WidgetTester tester, Widget button) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: Center(child: button)),
  ),
);

void main() {
  testWidgets('a loading PrimaryButton announces loading and is disabled', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      PrimaryButton(label: 'Retry', onPressed: () {}, loading: true),
    );

    final node = tester.getSemantics(find.byType(PrimaryButton));
    expect(node.label, contains('Retry'));
    expect(node.label, contains('loading'));
    expect(node.getSemanticsData().flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('a loading TonalButton announces loading too', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      TonalButton(label: 'Retry', onPressed: () {}, loading: true),
    );
    expect(find.bySemanticsLabel(RegExp('loading')), findsWidgets);
    handle.dispose();
  });

  testWidgets('an idle PrimaryButton does not mention loading', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, PrimaryButton(label: 'Retry', onPressed: () {}));

    final node = tester.getSemantics(find.byType(PrimaryButton));
    expect(node.label, isNot(contains('loading')));
    expect(node.getSemanticsData().flagsCollection.isEnabled, Tristate.isTrue);
    handle.dispose();
  });
}
