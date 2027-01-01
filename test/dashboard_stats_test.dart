import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gympix/core/theme/app_theme.dart';
import 'package:gympix/features/home/ui/widgets/dashboard_stats.dart';

void main() {
  for (final (width, columns) in [(320.0, 1), (600.0, 3), (960.0, 3)]) {
    testWidgets('Dashboard with $columns columns at $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      int? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: DashboardStatsGrid(
              financial: true,
              children: [
                for (var i = 0; i < 3; i++)
                  DashboardMetric(
                    label: 'Recebido no mês',
                    value: r'R$ 1.234.567,89',
                    color: Colors.green,
                    onTap: () => selected = i,
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cards = find.byType(InkWell);
      expect(cards, findsNWidgets(3));
      expect(
        List.generate(3, (i) => tester.getTopLeft(cards.at(i)).dx).toSet(),
        hasLength(columns),
      );
      await tester.tap(cards.at(2));
      expect(selected, 2);
      expect(tester.takeException(), isNull);
    });
  }
}
