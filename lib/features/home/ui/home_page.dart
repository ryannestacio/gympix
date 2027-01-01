import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_theme_extensions.dart';
import '../../alunos/models/aluno.dart';
import '../../alunos/providers/alunos_providers.dart';
import '../../alunos/ui/widgets/aluno_card.dart';
import '../../alunos/ui/widgets/fila_cobranca_sheet.dart';
import '../../configuracoes/providers/config_providers.dart';
import '../../relatorios/ui/widgets/report_export_sheet.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static final NumberFormat _currencyFormatter = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
    decimalDigits: 0,
  );
  static final DateFormat _headerMonthFormatter = DateFormat('MM/yyyy');

  void _navigateToAlunosWithFilter(
    BuildContext context,
    WidgetRef ref,
    AlunoFiltro filtro,
  ) {
    ref.read(alunosFiltroProvider.notifier).select(filtro);
    context.go('/alunos');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(vencimentoHojeNotificationRunnerProvider);
    ref.watch(pagamentosAcumuladosBackfillRunnerProvider);
    ref.watch(matriculasBackfillRunnerProvider);

    final competenciaSelecionada = ref.watch(competenciaSelecionadaProvider);
    final stats = ref.watch(dashboardStatsProvider);
    final alunosAtivos =
        ref.watch(alunosStreamProvider).value ?? const <Aluno>[];
    final vencidos = _obterAlunosVencidos(alunosAtivos);
    final proximos = _obterVencimentosProximos(alunosAtivos);

    final pixAsync = ref.watch(pixCodeStreamProvider);
    final mensalidadeAsync = ref.watch(defaultMensalidadeStreamProvider);
    final slugAsync = ref.watch(tenantSlugStreamProvider);

    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final ext = AppThemeExtensions.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final isDesktopShell = MediaQuery.sizeOf(context).width >= 900;
    final logoPath = isDark
        ? 'assets/images/logo-gympix-pb.png'
        : 'assets/images/logo-gympix-colorida.png';

    final onboardingReady =
        pixAsync.hasValue && mensalidadeAsync.hasValue && slugAsync.hasValue;
    final hasPix = (pixAsync.value ?? '').trim().isNotEmpty;
    final hasMensalidade = (mensalidadeAsync.value ?? 0) > 0;
    final hasSlug = (slugAsync.value ?? '').trim().isNotEmpty;
    final showOnboarding =
        onboardingReady && (!hasPix || !hasMensalidade || !hasSlug);

    final statCards = <Widget>[
      _StatCard(
        label: 'Alunos ativos',
        value: '${stats.totalAlunos}',
        icon: Icons.people_outline_rounded,
        color: scheme.primary,
        useGradient: true,
        index: 0,
        onTap: () =>
            _navigateToAlunosWithFilter(context, ref, AlunoFiltro.todos),
      ),
      _StatCard(
        label: 'Recebido no mês',
        value: _formatMoney(stats.recebidoMes),
        icon: Icons.trending_up_rounded,
        color: ext.success,
        useGradient: true,
        index: 1,
        onTap: () =>
            _navigateToAlunosWithFilter(context, ref, AlunoFiltro.pagos),
      ),
      _StatCard(
        label: 'Pendentes',
        value: '${stats.pendentes}',
        icon: Icons.schedule_rounded,
        color: ext.warning,
        index: 2,
        onTap: () =>
            _navigateToAlunosWithFilter(context, ref, AlunoFiltro.pendentes),
      ),
      _StatCard(
        label: 'Atrasados',
        value: '${stats.atrasados}',
        icon: Icons.warning_amber_rounded,
        color: scheme.error,
        index: 3,
        onTap: () =>
            _navigateToAlunosWithFilter(context, ref, AlunoFiltro.atrasados),
      ),
      _StatCard(
        label: 'Em aberto total',
        value: _formatMoney(stats.emAbertoAcumulado),
        icon: Icons.account_balance_wallet_outlined,
        color: ext.warning,
        index: 4,
        onTap: () =>
            _navigateToAlunosWithFilter(context, ref, AlunoFiltro.atrasados),
      ),
      _StatCard(
        label: 'Previsto (${stats.inadimplenciaPercent.toStringAsFixed(0)}% inad.)',
        value: _formatMoney(stats.previstoMes),
        icon: Icons.assessment_outlined,
        color: scheme.secondary,
        index: 5,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.spacingLg,
                  AppTheme.spacingLg,
                  AppTheme.spacingLg,
                  AppTheme.spacingSm,
                ),
                child: Row(
                  children: [
                    if (!isDesktopShell) ...[
                      Container(
                        width: 54,
                        height: 54,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: scheme.outline.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Image.asset(
                          logoPath,
                          fit: BoxFit.contain,
                          cacheWidth: 128,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                      const SizedBox(width: AppTheme.spacingMd),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppConstants.appName,
                            style: textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Dashboard financeiro da academia',
                            style: textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (vencidos.isNotEmpty)
                      FilledButton.tonalIcon(
                        onPressed: () => FilaCobrancaSheet.show(
                          context,
                          alunos: vencidos,
                        ),
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.bolt_rounded, size: 18),
                        label: Text('Cobrar (${vencidos.length})'),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spacingLg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showOnboarding) ...[
                      const SizedBox(height: AppTheme.spacingSm),
                      _OnboardingChecklistCard(
                        hasPix: hasPix,
                        hasMensalidade: hasMensalidade,
                        hasSlug: hasSlug,
                        onOpenConfig: () => context.go('/config'),
                      ),
                    ],
                    const SizedBox(height: AppTheme.spacingMd),
                    Wrap(
                      spacing: AppTheme.spacingSm,
                      runSpacing: AppTheme.spacingSm,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Resumo do mês (${_headerMonthFormatter.format(competenciaSelecionada)})',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        _CompetenciaSelector(
                          competencia: competenciaSelecionada,
                          onChanged: (value) => ref
                              .read(competenciaSelecionadaProvider.notifier)
                              .select(value),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.spacingMd),
                    _ResponsiveStatsGrid(
                      columns: isWide ? 3 : 2,
                      children: statCards,
                    ),
                    const SizedBox(height: AppTheme.spacingLg),
                    Text(
                      'Vencimentos e Pendências',
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacingSm),
                    _AlertSectionCard(
                      title: 'Vencidos / Atrasados',
                      subtitle: vencidos.isEmpty
                          ? 'Nenhum aluno em atraso'
                          : '${vencidos.length} aluno(s) com parcelas vencidas',
                      icon: Icons.warning_amber_rounded,
                      color: scheme.error,
                      onTap: () {
                        AlunosListPopupSheet.show(
                          context,
                          title: 'Alunos Vencidos',
                          alunos: vencidos,
                        );
                      },
                    ),
                    const SizedBox(height: AppTheme.spacingSm),
                    _AlertSectionCard(
                      title: 'Vencimentos próximos (7 dias)',
                      subtitle: proximos.isEmpty
                          ? 'Nenhum vencimento nos próximos 7 dias'
                          : '${proximos.length} aluno(s) vencendo em breve',
                      icon: Icons.schedule_rounded,
                      color: ext.warning,
                      onTap: () {
                        AlunosListPopupSheet.show(
                          context,
                          title: 'Vencimentos Próximos',
                          alunos: proximos,
                        );
                      },
                    ),
                    const SizedBox(height: AppTheme.spacingLg),
                    Text(
                      'Atalhos rápidos',
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacingSm),
                    _ActionTile(
                      icon: Icons.people_alt_outlined,
                      title: 'Gerenciar alunos',
                      subtitle: 'Cadastrar, editar e cobrar mensalidades',
                      onTap: () => context.go('/alunos'),
                    ),
                    const SizedBox(height: AppTheme.spacingXs + 2),
                    _ActionTile(
                      icon: Icons.ios_share_rounded,
                      title: 'Exportar relatórios (PDF e CSV)',
                      subtitle: 'Balanço mensal, competências e ficha cadastral',
                      onTap: () => ReportExportSheet.show(context),
                    ),
                    SizedBox(height: isDesktopShell ? 36 : 104),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatMoney(double value) {
    return _currencyFormatter.format(value);
  }
}

class _ResponsiveStatsGrid extends StatelessWidget {
  const _ResponsiveStatsGrid({
    required this.columns,
    required this.children,
  });

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.skip(i).take(columns).toList();
      rows.add(
        Padding(
          padding: EdgeInsets.only(
            bottom: i + columns < children.length ? AppTheme.spacingSm : 0,
          ),
          child: Row(
            children: [
              for (var j = 0; j < columns; j++) ...[
                if (j > 0) const SizedBox(width: AppTheme.spacingSm),
                Expanded(
                  child: j < slice.length ? slice[j] : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _OnboardingChecklistCard extends StatelessWidget {
  const _OnboardingChecklistCard({
    required this.hasPix,
    required this.hasMensalidade,
    required this.hasSlug,
    required this.onOpenConfig,
  });

  final bool hasPix;
  final bool hasMensalidade;
  final bool hasSlug;
  final VoidCallback onOpenConfig;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final ext = AppThemeExtensions.of(context);
    final completed =
        (hasPix ? 1 : 0) + (hasMensalidade ? 1 : 0) + (hasSlug ? 1 : 0);

    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingMd),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Configure sua academia ($completed/3)',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenConfig,
                style: TextButton.styleFrom(shape: const StadiumBorder()),
                child: const Text('Configurar'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _OnboardingPill(
                label: 'Chave Pix',
                done: hasPix,
                doneColor: ext.success,
              ),
              _OnboardingPill(
                label: 'Mensalidade padrão',
                done: hasMensalidade,
                doneColor: ext.success,
              ),
              _OnboardingPill(
                label: 'Link do Portal (@slug)',
                done: hasSlug,
                doneColor: ext.success,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OnboardingPill extends StatelessWidget {
  const _OnboardingPill({
    required this.label,
    required this.done,
    required this.doneColor,
  });

  final String label;
  final bool done;
  final Color doneColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: done ? doneColor.withValues(alpha: 0.45) : scheme.outline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 15,
            color: done ? doneColor : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: done ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompetenciaSelector extends StatelessWidget {
  const _CompetenciaSelector({
    required this.competencia,
    required this.onChanged,
  });

  static final DateFormat _monthYearFormatter = DateFormat('MMM/yyyy', 'pt_BR');

  final DateTime competencia;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final atual = DateTime.now();
    final mesAtual = DateTime(atual.year, atual.month);
    final isMesAtual =
        competencia.year == mesAtual.year &&
        competencia.month == mesAtual.month;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Mês anterior',
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                onChanged(DateTime(competencia.year, competencia.month - 1)),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 96),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _monthYearFormatter.format(competencia),
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                GestureDetector(
                  onTap: isMesAtual ? null : () => onChanged(mesAtual),
                  child: Text(
                    isMesAtual ? 'Mês atual' : 'Ir para hoje',
                    style: textTheme.labelSmall?.copyWith(
                      color: isMesAtual
                          ? scheme.onSurfaceVariant
                          : scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Próximo mês',
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                onChanged(DateTime(competencia.year, competencia.month + 1)),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

List<Aluno> _obterAlunosVencidos(List<Aluno> alunos) {
  final now = DateTime.now();
  final list = <Aluno>[];
  for (final aluno in alunos) {
    final atrasados = aluno
        .pagamentosAte(now, referenciaStatus: now)
        .where((p) => p.status == PagamentoStatus.atrasado)
        .toList();
    if (atrasados.isNotEmpty) {
      list.add(aluno);
    }
  }
  list.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  return list;
}

List<Aluno> _obterVencimentosProximos(List<Aluno> alunos) {
  final now = DateTime.now();
  final hoje = DateTime(now.year, now.month, now.day);
  final list = <Aluno>[];
  for (final aluno in alunos) {
    final atrasados = aluno
        .pagamentosAte(now, referenciaStatus: now)
        .where((p) => p.status == PagamentoStatus.atrasado)
        .toList();
    if (atrasados.isNotEmpty) continue;

    if (aluno.pago) continue;
    final dueDate = Aluno.dataVencimento(aluno.diaVencimento, now);
    final normalizedDue = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final daysUntil = normalizedDue.difference(hoje).inDays;
    if (daysUntil >= 0 && daysUntil <= 7) {
      list.add(aluno);
    }
  }
  list.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  return list;
}

class _AlertSectionCard extends StatelessWidget {
  const _AlertSectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withValues(alpha: 0.3)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingSm),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: AppTheme.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AlunosListPopupSheet extends ConsumerWidget {
  const AlunosListPopupSheet({
    super.key,
    required this.title,
    required this.alunos,
  });

  final String title;
  final List<Aluno> alunos;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required List<Aluno> alunos,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLg),
        ),
      ),
      builder: (context) => AlunosListPopupSheet(title: title, alunos: alunos),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final scheme = theme.colorScheme;
    final defaultMensalidade =
        ref.watch(defaultMensalidadeStreamProvider).value ?? 0.0;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Exibindo ${alunos.length} aluno(s).',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (alunos.isNotEmpty)
                    FilledButton.tonalIcon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        FilaCobrancaSheet.show(context, alunos: alunos);
                      },
                      style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('Cobrar em fila'),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: alunos.isEmpty
                    ? Center(
                        child: Text(
                          'Nenhum aluno encontrado.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: alunos.length,
                        itemBuilder: (context, index) {
                          final aluno = alunos[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: AlunoCard(
                              alunoId: aluno.id,
                              defaultMensalidade: defaultMensalidade,
                              onSynced: () {},
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.index,
    this.useGradient = false,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final int index;
  final bool useGradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + (index * 60)),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Transform.scale(
          scale: 0.96 + (0.04 * t),
          child: Opacity(opacity: t, child: child),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: useGradient ? null : scheme.surface,
          gradient: useGradient
              ? LinearGradient(
                  colors: [
                    color,
                    color.withValues(alpha: isDark ? 0.85 : 0.92),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.35)
                  : Colors.black.withValues(alpha: 0.06),
              blurRadius: isDark ? 16 : 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spacingMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppTheme.spacingXs),
                        decoration: BoxDecoration(
                          color: useGradient
                              ? Colors.white.withValues(alpha: 0.2)
                              : color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                        ),
                        child: Icon(
                          icon,
                          size: 22,
                          color: useGradient ? Colors.white : color,
                        ),
                      ),
                      if (onTap != null)
                        Icon(
                          Icons.arrow_outward_rounded,
                          size: 16,
                          color: useGradient
                              ? Colors.white.withValues(alpha: 0.75)
                              : scheme.onSurfaceVariant.withValues(alpha: 0.6),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTheme.spacingSm),
                  Text(
                    value,
                    style: textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: useGradient ? Colors.white : scheme.onSurface,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: useGradient
                          ? Colors.white.withValues(alpha: 0.9)
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.3)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: isDark ? 12 : 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spacingMd,
              vertical: AppTheme.spacingMd,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingSm),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: Icon(icon, color: scheme.primary, size: 22),
                ),
                const SizedBox(width: AppTheme.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
