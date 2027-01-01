import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/controllers/auth_controller.dart';
import '../../features/auth/providers/auth_providers.dart';
import '../../features/auth/ui/sign_out_confirmation_dialog.dart';
import '../../features/relatorios/ui/widgets/report_export_sheet.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;
  static const double desktopBreakpoint = 900;
  static const double maxContentWidth = 1216;
  static const _items = [
    (Icons.space_dashboard_outlined, 'Início', '/'),
    (Icons.people_outline, 'Alunos', '/alunos'),
    (Icons.settings_outlined, 'Ajustes', '/config'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final session = ref.watch(authSessionProvider);
    final signingOut = ref.watch(authControllerProvider).isLoading;
    Future<void> logout() async {
      final confirmed = await showSignOutConfirmationDialog(context);
      if (confirmed && context.mounted) {
        await ref.read(authControllerProvider.notifier).signOut();
      }
    }

    final desktop = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final edge = BorderSide(color: scheme.outline, width: 1.5);
    final wordmark = Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Gym'),
          TextSpan(
            text: 'Pix',
            style: TextStyle(
              color: desktop && theme.brightness == Brightness.light
                  ? AppColors.goldText
                  : AppColors.accentYellow,
            ),
          ),
        ],
      ),
      style: theme.textTheme.headlineMedium?.copyWith(
        letterSpacing: -0.7,
        color: desktop ? scheme.onSurface : Colors.white,
      ),
    );
    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          theme.brightness == Brightness.dark
              ? AppConstants.logoDark
              : AppConstants.logoColor,
          width: 36,
          height: 36,
          cacheWidth: 108,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(fit: BoxFit.scaleDown, child: wordmark),
        ),
      ],
    );
    final links = List.generate(_items.length, (i) {
      final (icon, label, path) = _items[i];
      final active = navigationShell.currentIndex == i;
      final color = active ? scheme.onSurface : scheme.onSurfaceVariant;
      final content = <Widget>[
        Icon(icon, size: desktop ? 18 : 20, color: color),
        SizedBox(width: desktop ? 10 : 0, height: desktop ? 0 : 3),
        Text(
          label,
          style: TextStyle(
            fontSize: desktop ? 14 : 11,
            fontWeight: active || !desktop ? FontWeight.w600 : FontWeight.w400,
            color: color,
          ),
        ),
      ];
      return Semantics(
        selected: active,
        button: true,
        child: Material(
          color: active ? scheme.primaryContainer : Colors.transparent,
          child: InkWell(
            onTap: () {
              if (!active) context.go(path);
            },
            child: Padding(
              padding: desktop
                  ? const EdgeInsets.symmetric(horizontal: 10, vertical: 10)
                  : const EdgeInsets.symmetric(vertical: 8),
              child: desktop
                  ? Row(children: content)
                  : Column(mainAxisSize: MainAxisSize.min, children: content),
            ),
          ),
        ),
      );
    });
    if (!desktop) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.graphite,
          foregroundColor: Colors.white,
          title: brand,
          actions: [
            IconButton(
              tooltip: 'Exportar relatórios',
              onPressed: () => ReportExportSheet.show(context),
              icon: const Icon(Icons.file_download_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Sair',
              onPressed: signingOut ? null : logout,
              icon: const Icon(Icons.logout, size: 20),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: navigationShell,
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: edge),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.all(4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final link in links)
                  Flexible(child: SizedBox(width: 144, child: link)),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: 224,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                border: Border(right: edge),
              ),
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverList.list(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 4, 24),
                          child: brand,
                        ),
                        FilledButton.icon(
                          onPressed: () => ReportExportSheet.show(context),
                          icon: const Icon(
                            Icons.file_download_outlined,
                            size: 18,
                          ),
                          label: const Text('Exportar relatório'),
                        ),
                        const SizedBox(height: 16),
                        for (final link in links)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: link,
                          ),
                      ],
                    ),
                  ),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Divider(thickness: 1.5),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (session != null) ...[
                                if (session.displayName.isNotEmpty)
                                  Text(
                                    session.displayName,
                                    style: theme.textTheme.titleSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                Text(
                                  session.email,
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 8),
                              ],
                              TextButton.icon(
                                onPressed: signingOut ? null : logout,
                                icon: const Icon(Icons.logout, size: 16),
                                label: const Text('Sair'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxContentWidth),
                  child: navigationShell,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
