import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ConfigSectionHeader extends StatelessWidget {
  const ConfigSectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outline, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ConfigSectionCard extends StatelessWidget {
  const ConfigSectionCard({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: child);
}

class ConfigThemeModeSwitch extends StatelessWidget {
  const ConfigThemeModeSwitch({
    super.key,
    required this.selectedMode,
    required this.onChanged,
  });

  final ThemeMode selectedMode;
  final ValueChanged<ThemeMode> onChanged;

  static const _items = <_ThemeModeItem>[
    _ThemeModeItem(
      mode: ThemeMode.light,
      label: 'Claro',
      icon: Icons.light_mode_outlined,
    ),
    _ThemeModeItem(
      mode: ThemeMode.dark,
      label: 'Escuro',
      icon: Icons.dark_mode_outlined,
    ),
    _ThemeModeItem(
      mode: ThemeMode.system,
      label: 'Sistema',
      icon: Icons.brightness_auto_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final item in _items)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: selectedMode == item.mode
                  ? scheme.primary
                  : scheme.surface,
              foregroundColor: selectedMode == item.mode
                  ? scheme.onPrimary
                  : scheme.onSurface,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: () => onChanged(item.mode),
            icon: Icon(item.icon, size: 16),
            label: Text(item.label),
          ),
      ],
    );
  }
}

class _ThemeModeItem {
  const _ThemeModeItem({
    required this.mode,
    required this.label,
    required this.icon,
  });

  final ThemeMode mode;
  final String label;
  final IconData icon;
}

class ConfigOptionTileCard extends StatelessWidget {
  const ConfigOptionTileCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitleWidget,
    required this.onTap,
  });

  factory ConfigOptionTileCard.text({
    Key? key,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ConfigOptionTileCard(
      key: key,
      icon: icon,
      title: title,
      onTap: onTap,
      subtitleWidget: Builder(
        builder: (context) => Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  factory ConfigOptionTileCard.asyncText({
    Key? key,
    required IconData icon,
    required String title,
    required AsyncValue<String?> asyncValue,
    required String emptyPlaceholder,
    required String Function(String value) formatter,
    required VoidCallback onTap,
  }) {
    return ConfigOptionTileCard(
      key: key,
      icon: icon,
      title: title,
      onTap: onTap,
      subtitleWidget: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;
          return asyncValue.when(
            data: (val) {
              final clean = val?.trim() ?? '';
              return Text(
                clean.isEmpty ? emptyPlaceholder : formatter(clean),
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              );
            },
            loading: () => const SizedBox(
              height: 14,
              width: 14,
              child: CircularProgressIndicator(strokeWidth: 1.5),
            ),
            error: (_, _) => Text(
              'Erro ao carregar informação.',
              style: textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          );
        },
      ),
    );
  }

  final IconData icon;
  final String title;
  final Widget subtitleWidget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
            child: Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 3),
                      subtitleWidget,
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
        ),
        const Divider(),
      ],
    );
  }
}
