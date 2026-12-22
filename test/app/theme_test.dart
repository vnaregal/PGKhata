import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_khata/app/theme.dart';

void main() {
  testWidgets('WT-TH-01 filter chips: white text when selected, dark text when not', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Row(children: [
          ChoiceChip(label: const Text('All'), selected: true, onSelected: (_) {}),
          ChoiceChip(label: const Text('Paid'), selected: false, onSelected: (_) {}),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    Color colorOf(String label) => DefaultTextStyle.of(t.element(find.text(label))).style.color!;
    double contrast(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + 0.05) / (l[0] + 0.05);
    }

    expect(colorOf('All'), Colors.white);
    expect(contrast(colorOf('All'), AppColors.brand), greaterThan(4.5));
    expect(contrast(colorOf('Paid'), Colors.white), greaterThan(4.5));
  });
}
