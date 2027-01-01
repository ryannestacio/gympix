import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../providers/alunos_providers.dart';

enum AlunosOrdenacao { vencimento, nome, pagosPrimeiro, atrasadosPrimeiro }

class AlunosHeaderSection extends StatelessWidget {
  const AlunosHeaderSection({
    super.key,
    required this.openingForm,
    required this.onNovoAluno,
    required this.onExportPdf,
    required this.onFilaCobranca,
    required this.pendingBillingCount,
    required this.buscaController,
    required this.busca,
    required this.onBuscaChanged,
    required this.onClearBusca,
    required this.ordenacao,
    required this.onOrdenacaoChanged,
    required this.filtro,
    required this.onFiltroChanged,
    required this.filtroCounts,
    required this.stats,
    required this.isSyncing,
    required this.lastSyncAt,
  });

  final bool openingForm;
  final VoidCallback onNovoAluno;
  final VoidCallback onExportPdf;
  final VoidCallback onFilaCobranca;
  final int pendingBillingCount;
  final TextEditingController buscaController;
  final String busca;
  final ValueChanged<String> onBuscaChanged;
  final VoidCallback onClearBusca;
  final AlunosOrdenacao ordenacao;
  final ValueChanged<AlunosOrdenacao> onOrdenacaoChanged;
  final AlunoFiltro filtro;
  final ValueChanged<AlunoFiltro> onFiltroChanged;
  final Map<AlunoFiltro, int> filtroCounts;
  final DashboardStats stats;
  final bool isSyncing;
  final DateTime? lastSyncAt;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= 900;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spacingLg,
        AppTheme.spacingLg,
        AppTheme.spacingLg,
        AppTheme.spacingMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Alunos',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (pendingBillingCount > 0) ...[
                FilledButton.tonalIcon(
                  onPressed: onFilaCobranca,
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.bolt_rounded, size: 18),
                  label: Text('Cobrar ($pendingBillingCount)'),
                ),
                const SizedBox(width: 8),
              ],
              Tooltip(
                message: 'Exportar relatórios (PDF e CSV)',
                child: Material(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  child: InkWell(
                    onTap: onExportPdf,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(color: scheme.outline),
                      ),
                      child: Icon(
                        Icons.ios_share_rounded,
                        size: 18,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
              if (isDesktop) ...[
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: openingForm ? null : onNovoAluno,
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Novo aluno'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Cadastro, cobrança e status mensal em um só lugar.',
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTheme.spacingSm),
          SyncStatusChip(isSyncing: isSyncing, lastSyncAt: lastSyncAt),
          const SizedBox(height: AppTheme.spacingMd),
          BuscaOrdenacaoBar(
            controller: buscaController,
            busca: busca,
            ordenacao: ordenacao,
            onBuscaChanged: onBuscaChanged,
            onClearBusca: onClearBusca,
            onOrdenacaoChanged: onOrdenacaoChanged,
          ),
          const SizedBox(height: AppTheme.spacingMd),
          FiltroChips(
            value: filtro,
            counts: filtroCounts,
            onChanged: onFiltroChanged,
          ),
        ],
      ),
    );
  }
}

class BuscaOrdenacaoBar extends StatelessWidget {
  const BuscaOrdenacaoBar({
    super.key,
    required this.controller,
    required this.busca,
    required this.ordenacao,
    required this.onBuscaChanged,
    required this.onClearBusca,
    required this.onOrdenacaoChanged,
  });

  final TextEditingController controller;
  final String busca;
  final AlunosOrdenacao ordenacao;
  final ValueChanged<String> onBuscaChanged;
  final VoidCallback onClearBusca;
  final ValueChanged<AlunosOrdenacao> onOrdenacaoChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onBuscaChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Buscar por nome, matrícula, telefone ou observação',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: busca.trim().isEmpty
                  ? null
                  : IconButton(
                      onPressed: onClearBusca,
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
        ),
        const SizedBox(width: AppTheme.spacingSm),
        PopupMenuButton<AlunosOrdenacao>(
          tooltip: 'Ordenar lista',
          onSelected: onOrdenacaoChanged,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          ),
          itemBuilder: (context) => AlunosOrdenacao.values
              .map(
                (item) => PopupMenuItem<AlunosOrdenacao>(
                  value: item,
                  child: Row(
                    children: [
                      Icon(
                        ordenacaoIcon(item),
                        size: 18,
                        color: item == ordenacao
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Text(ordenacaoLabel(item)),
                    ],
                  ),
                ),
              )
              .toList(),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: scheme.outline),
            ),
            child: Row(
              children: [
                Icon(Icons.swap_vert_rounded, color: scheme.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  ordenacaoLabel(ordenacao),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class FiltroChips extends StatelessWidget {
  const FiltroChips({
    super.key,
    required this.value,
    required this.onChanged,
    this.counts = const {},
  });

  final AlunoFiltro value;
  final ValueChanged<AlunoFiltro> onChanged;
  final Map<AlunoFiltro, int> counts;

  @override
  Widget build(BuildContext context) {
    const items = <_FiltroChipItem>[
      _FiltroChipItem(label: 'Ativos', value: AlunoFiltro.todos),
      _FiltroChipItem(label: 'Pagos', value: AlunoFiltro.pagos),
      _FiltroChipItem(label: 'Pendentes', value: AlunoFiltro.pendentes),
      _FiltroChipItem(label: 'Atrasados', value: AlunoFiltro.atrasados),
      _FiltroChipItem(label: 'Inativos', value: AlunoFiltro.inativos),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(items.length, (index) {
          final item = items[index];
          return Padding(
            padding: EdgeInsets.only(right: index == items.length - 1 ? 0 : 8),
            child: _Chip(
              label: item.label,
              count: counts[item.value],
              selected: value == item.value,
              onTap: () => onChanged(item.value),
            ),
          );
        }),
      ),
    );
  }
}

class _FiltroChipItem {
  const _FiltroChipItem({required this.label, required this.value});

  final String label;
  final AlunoFiltro value;
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pillRadius = BorderRadius.circular(999);

    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.72)
          : scheme.surface,
      borderRadius: pillRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: pillRadius,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: pillRadius,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outline,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? scheme.primary.withValues(alpha: 0.16)
                        : scheme.outline.withValues(alpha: 0.35),
                    borderRadius: pillRadius,
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({
    super.key,
    required this.isSyncing,
    required this.lastSyncAt,
  });

  final bool isSyncing;
  final DateTime? lastSyncAt;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = isSyncing
        ? 'Sincronizando...'
        : lastSyncAt == null
        ? 'Sincronizado em tempo real'
        : 'Atualizado às ${DateFormat('HH:mm').format(lastSyncAt!)}';
    final color = isSyncing ? scheme.primary : scheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: isSyncing
                ? CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.primary,
                  )
                : Icon(Icons.cloud_done_rounded, size: 14, color: color),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyAlunosState extends StatelessWidget {
  const EmptyAlunosState({
    super.key,
    required this.hasData,
    required this.hasBusca,
    required this.onResetBusca,
    required this.onAdd,
  });

  final bool hasData;
  final bool hasBusca;
  final VoidCallback onResetBusca;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (hasData) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 64,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppTheme.spacingMd),
          Text(
            hasBusca ? 'Nenhum aluno encontrado' : 'Nenhum aluno neste filtro',
            style: textTheme.titleMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTheme.spacingXs),
          Text(
            hasBusca
                ? 'Tente buscar por nome, matrícula, telefone ou observação.'
                : 'Ajuste os filtros para ver outros alunos.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTheme.spacingMd),
          OutlinedButton.icon(
            onPressed: onResetBusca,
            style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Limpar busca e filtros'),
          ),
        ],
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.people_outline_rounded,
          size: 64,
          color: scheme.onSurfaceVariant,
        ),
        const SizedBox(height: AppTheme.spacingMd),
        Text(
          'Nenhum aluno cadastrado',
          style: textTheme.titleMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppTheme.spacingXs),
        Text(
          'Toque em + Novo aluno para começar',
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppTheme.spacingMd),
        FilledButton.icon(
          onPressed: onAdd,
          style: FilledButton.styleFrom(shape: const StadiumBorder()),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Adicionar primeiro aluno'),
        ),
      ],
    );
  }
}

String ordenacaoLabel(AlunosOrdenacao value) {
  return switch (value) {
    AlunosOrdenacao.vencimento => 'Vencimento',
    AlunosOrdenacao.nome => 'Nome',
    AlunosOrdenacao.pagosPrimeiro => 'Pagos primeiro',
    AlunosOrdenacao.atrasadosPrimeiro => 'Atrasados primeiro',
  };
}

IconData ordenacaoIcon(AlunosOrdenacao value) {
  return switch (value) {
    AlunosOrdenacao.vencimento => Icons.event_outlined,
    AlunosOrdenacao.nome => Icons.sort_by_alpha_rounded,
    AlunosOrdenacao.pagosPrimeiro => Icons.check_circle_outline_rounded,
    AlunosOrdenacao.atrasadosPrimeiro => Icons.warning_amber_rounded,
  };
}
