import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_theme_extensions.dart';
import '../../alunos/models/aluno.dart';
import '../../alunos/providers/alunos_providers.dart';
import '../../alunos/ui/widgets/aluno_card.dart';
import '../../alunos/ui/widgets/fila_cobranca_sheet.dart';
import '../../configuracoes/providers/config_providers.dart';
import '../../relatorios/ui/widgets/report_export_sheet.dart';

import 'widgets/dashboard_stats.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static final NumberFormat _currencyFormatter = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
    decimalDigits: 0,
  );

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
    final onboardingReady =
        pixAsync.hasValue && mensalidadeAsync.hasValue && slugAsync.hasValue;
    final hasPix = (pixAsync.value ?? '').trim().isNotEmpty;
    final hasMensalidade = (mensalidadeAsync.value ?? 0) > 0;
    final hasSlug = (slugAsync.value ?? '').trim().isNotEmpty;
    final showOnboarding =
        onboardingReady && (!hasPix || !hasMensalidade || !hasSlug);

    final inset = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 32.0;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(inset, 24, inset, 36),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 12,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Financeiro', style: textTheme.bodySmall),
                    Text('Resumo do mês', style: textTheme.headlineMedium),
                  ],
                ),
                _CompetenciaSelector(
                  competencia: competenciaSelecionada,
                  onChanged: (value) => ref
                      .read(competenciaSelecionadaProvider.notifier)
                      .select(value),
                ),
              ],
            ),
            if (showOnboarding) ...[
              const SizedBox(height: 16),
              _OnboardingChecklistCard(
                hasPix: hasPix,
                hasMensalidade: hasMensalidade,
                hasSlug: hasSlug,
                onOpenConfig: () => context.go('/config'),
              ),
            ],
            const SizedBox(height: 20),
            DashboardStatsGrid(
              children: [
                DashboardMetric(
                  label: 'Alunos ativos',
                  value: '${stats.totalAlunos}',
                  color: scheme.primary,
                  onTap: () => _navigateToAlunosWithFilter(
                    context,
                    ref,
                    AlunoFiltro.todos,
                  ),
                ),
                DashboardMetric(
                  label: 'Pendentes',
                  value: '${stats.pendentes}',
                  color: ext.warning,
                  onTap: () => _navigateToAlunosWithFilter(
                    context,
                    ref,
                    AlunoFiltro.pendentes,
                  ),
                ),
                DashboardMetric(
                  label: 'Atrasados',
                  value: '${stats.atrasados}',
                  color: stats.atrasados == 0 ? scheme.onSurface : scheme.error,
                  onTap: () => _navigateToAlunosWithFilter(
                    context,
                    ref,
                    AlunoFiltro.atrasados,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DashboardStatsGrid(
              financial: true,
              children: [
                DashboardMetric(
                  label: 'Previsto',
                  caption:
                      '${stats.inadimplenciaPercent.toStringAsFixed(0)}% de inadimplência',
                  value: _formatMoney(stats.previstoMes),
                  color: scheme.secondary,
                ),
                DashboardMetric(
                  label: 'Recebido no mês',
                  value: _formatMoney(stats.recebidoMes),
                  color: ext.success,
                  onTap: () => _navigateToAlunosWithFilter(
                    context,
                    ref,
                    AlunoFiltro.pagos,
                  ),
                ),
                DashboardMetric(
                  label: 'Em aberto total',
                  value: _formatMoney(stats.emAbertoAcumulado),
                  color: scheme.onSurface,
                  onTap: () => _navigateToAlunosWithFilter(
                    context,
                    ref,
                    AlunoFiltro.atrasados,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text('Vencimentos', style: textTheme.titleMedium),
                if (vencidos.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () =>
                        FilaCobrancaSheet.show(context, alunos: vencidos),
                    icon: const Icon(Icons.qr_code_2, size: 16),
                    label: Text('Cobrar (${vencidos.length})'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(thickness: 1.5),
            _DashboardRow(
              title: 'Mensalidades vencidas',
              subtitle: vencidos.isEmpty
                  ? 'Nenhum aluno em atraso'
                  : '${vencidos.length} aluno(s) com parcelas vencidas',
              icon: Icons.warning_amber_rounded,
              color: vencidos.isEmpty ? scheme.onSurfaceVariant : scheme.error,
              onTap: () {
                AlunosListPopupSheet.show(
                  context,
                  title: 'Alunos Vencidos',
                  alunos: vencidos,
                );
              },
            ),
            const Divider(),
            _DashboardRow(
              title: 'Próximos 7 dias',
              subtitle: proximos.isEmpty
                  ? 'Nenhum vencimento nos próximos 7 dias'
                  : '${proximos.length} aluno(s) vencendo em breve',
              icon: Icons.schedule_rounded,
              color: proximos.isEmpty ? scheme.onSurfaceVariant : ext.warning,
              onTap: () {
                AlunosListPopupSheet.show(
                  context,
                  title: 'Vencimentos Próximos',
                  alunos: proximos,
                );
              },
            ),

            const Divider(thickness: 1.5),
            const SizedBox(height: 24),
            Text('Ações', style: textTheme.titleMedium),
            const SizedBox(height: 10),
            const Divider(thickness: 1.5),
            _DashboardRow(
              icon: Icons.people_outline,
              title: 'Gerenciar alunos',
              onTap: () => context.go('/alunos'),
            ),
            const Divider(),
            _DashboardRow(
              icon: Icons.file_download_outlined,
              title: 'Exportar relatórios (PDF e CSV)',
              onTap: () => ReportExportSheet.show(context),
            ),
            const Divider(thickness: 1.5),
          ],
        ),
      ),
    );
  }

  String _formatMoney(double value) {
    return _currencyFormatter.format(value);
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
              Icon(Icons.checklist, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Configure sua academia ($completed/3)',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenConfig,
                style: TextButton.styleFrom(
                  shape: const RoundedRectangleBorder(),
                ),
                child: const Text('Configurar'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _OnboardingItem(
                label: 'Chave Pix',
                done: hasPix,
                doneColor: ext.success,
              ),
              _OnboardingItem(
                label: 'Mensalidade padrão',
                done: hasMensalidade,
                doneColor: ext.success,
              ),
              _OnboardingItem(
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

class _OnboardingItem extends StatelessWidget {
  const _OnboardingItem({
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
        borderRadius: BorderRadius.zero,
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

  static final DateFormat _monthYearFormatter = DateFormat('MMM yyyy', 'pt_BR');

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
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.zero,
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

class _DashboardRow extends StatelessWidget {
  const _DashboardRow({
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.color,
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Row(
          children: [
            Icon(
              icon,
              color: color ?? theme.colorScheme.onSurfaceVariant,
              size: 18,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(
              Icons.chevron_right,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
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
                            fontWeight: FontWeight.w600,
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
                        shape: const RoundedRectangleBorder(),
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
