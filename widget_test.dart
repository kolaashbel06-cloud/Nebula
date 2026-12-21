import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/widgets/pill_text_field.dart';

void main() {
  testWidgets('PillTextField affiche son indice', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: PillTextField(hint: 'Écris ici')),
      ),
    );
    expect(find.text('Écris ici'), findsOneWidget);
  });
}
