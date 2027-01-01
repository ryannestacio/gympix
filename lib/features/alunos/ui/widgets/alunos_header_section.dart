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
    final theme = Theme.of(context);
    final inset = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 32.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, 24, inset, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 12,
            spacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Alunos', style: theme.textTheme.headlineMedium),
                  SyncStatusChip(isSyncing: isSyncing, lastSyncAt: lastSyncAt),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (pendingBillingCount > 0)
                    OutlinedButton(
                      onPressed: onFilaCobranca,
                      child: Text('Cobrar ($pendingBillingCount)'),
                    ),
                  IconButton.outlined(
                    tooltip: 'Exportar relatórios (PDF e CSV)',
                    onPressed: onExportPdf,
                    icon: const Icon(Icons.file_download_outlined, size: 18),
                  ),
                  FilledButton.icon(
                    onPressed: openingForm ? null : onNovoAluno,
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(openingForm ? 'Abrindo...' : 'Novo aluno'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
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
          const Divider(thickness: 1.5),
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
              hintText: MediaQuery.sizeOf(context).width < 600
                  ? 'Buscar aluno'
                  : 'Buscar por nome, matrícula, telefone ou observação',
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
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: scheme.outline),
            ),
            child: Row(
              children: [
                Icon(Icons.swap_vert_rounded, color: scheme.primary, size: 20),
                if (MediaQuery.sizeOf(context).width >= 600) ...[
                  const SizedBox(width: 8),
                  Text(
                    ordenacaoLabel(ordenacao),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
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
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? scheme.primary : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Text(
            count == null ? label : '$label  $count',
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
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

    return Padding(
      padding: const EdgeInsets.only(top: 4),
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
            style: OutlinedButton.styleFrom(
              shape: const RoundedRectangleBorder(),
            ),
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
          style: FilledButton.styleFrom(shape: const RoundedRectangleBorder()),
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
