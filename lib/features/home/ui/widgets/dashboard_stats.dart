import 'package:flutter/material.dart';

/// Three related metrics share one rule and equal-width columns.
class DashboardStatsGrid extends StatelessWidget {
  const DashboardStatsGrid({
    super.key,
    required this.children,
    this.financial = false,
  });
  final List<DashboardMetric> children;
  final bool financial;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final line = BorderSide(color: scheme.outline, width: 1.5);
    return LayoutBuilder(
      builder: (context, box) {
        final stacked =
            box.maxWidth <
            (financial ? 570 : 300) *
                MediaQuery.textScalerOf(context).scale(12) /
                12;
        return Container(
          decoration: BoxDecoration(
            border: Border(top: line, bottom: line),
            color: financial ? scheme.surfaceContainerLow : scheme.surface,
          ),
          child: stacked
              ? Column(
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0) const Divider(),
                      children[i].cell(context, financial: true, inline: true),
                    ],
                  ],
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < children.length; i++) ...[
                        if (i > 0)
                          VerticalDivider(
                            width: 1.5,
                            thickness: 1.5,
                            color: scheme.outline,
                          ),
                        Expanded(
                          child: children[i].cell(
                            context,
                            financial: financial,
                            inline: false,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class DashboardMetric {
  const DashboardMetric({
    required this.label,
    required this.value,
    required this.color,
    this.caption,
    this.onTap,
  });
  final String label;
  final String value;
  final Color color;
  final String? caption;
  final VoidCallback? onTap;

  Widget cell(
    BuildContext context, {
    required bool financial,
    required bool inline,
  }) {
    final theme = Theme.of(context);
    final labelWidget = Text(
      label,
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    );
    final amount = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        value,
        style: theme.textTheme.headlineMedium?.copyWith(
          fontSize: financial ? 18 : 24,
          color: color,
          fontWeight: financial ? FontWeight.w600 : FontWeight.w500,
          letterSpacing: -0.5,
        ),
      ),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.sizeOf(context).width < 600 ? 10 : 18,
            vertical: inline ? 10 : 14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (inline)
                Row(
                  children: [
                    Expanded(child: labelWidget),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: amount,
                      ),
                    ),
                  ],
                )
              else ...[
                labelWidget,
                const SizedBox(height: 3),
                amount,
              ],
              if (caption != null)
                Text(
                  caption!,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
