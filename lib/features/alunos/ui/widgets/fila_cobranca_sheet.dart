import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/whatsapp_icon.dart';
import '../../controllers/alunos_actions_controller.dart';
import '../../models/aluno.dart';
import '../../services/telefone_whatsapp_service.dart';

/// Fila assistida de cobrança em lote para alunos vencidos ou vencendo hoje.
class FilaCobrancaSheet extends ConsumerStatefulWidget {
  const FilaCobrancaSheet({super.key, required this.alunos});

  final List<Aluno> alunos;

  static Future<void> show(
    BuildContext context, {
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
        borderRadius: BorderRadius.zero,
      ),
      builder: (_) => FilaCobrancaSheet(alunos: alunos),
    );
  }

  @override
  ConsumerState<FilaCobrancaSheet> createState() => _FilaCobrancaSheetState();
}

class _FilaCobrancaSheetState extends ConsumerState<FilaCobrancaSheet> {
  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
  );

  int _currentIndex = 0;
  int _enviadosCount = 0;
  bool _processing = false;

  void _avancar({bool enviado = false}) {
    if (!mounted) return;
    setState(() {
      if (enviado) _enviadosCount++;
      _currentIndex++;
    });
  }

  Future<void> _enviarWhatsAppAtual(Aluno aluno) async {
    if (_processing) return;
    setState(() => _processing = true);
    try {
      final controller = ref.read(alunosActionsControllerProvider);
      final pixPayload = await controller.gerarPixPayload(aluno);
      if (pixPayload == null || pixPayload.trim().isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Configure sua chave Pix em Ajustes antes de cobrar.',
            ),
          ),
        );
        return;
      }
      final mensagem = await controller.montarMensagemCobranca(
        aluno: aluno,
        pixPayload: pixPayload,
      );
      final normalized = normalizarTelefoneWhatsApp(aluno.telefone);
      if (normalized == null) {
        await Clipboard.setData(ClipboardData(text: mensagem));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Telefone inválido para WhatsApp. Mensagem copiada!'),
          ),
        );
        _avancar(enviado: true);
        return;
      }

      final uri = Uri.parse(
        'https://wa.me/$normalized?text=${Uri.encodeComponent(mensagem)}',
      );
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      _avancar(enviado: true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível preparar a cobrança.')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _copiarCobrancaAtual(Aluno aluno) async {
    if (_processing) return;
    setState(() => _processing = true);
    try {
      final controller = ref.read(alunosActionsControllerProvider);
      final pixPayload = await controller.gerarPixPayload(aluno);
      if (pixPayload == null || pixPayload.trim().isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Configure sua chave Pix em Ajustes antes de cobrar.',
            ),
          ),
        );
        return;
      }
      final mensagem = await controller.montarMensagemCobranca(
        aluno: aluno,
        pixPayload: pixPayload,
      );
      await Clipboard.setData(ClipboardData(text: mensagem));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cobrança de ${aluno.nome} copiada!')),
      );
      _avancar(enviado: true);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final total = widget.alunos.length;
    final concluido = _currentIndex >= total;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.spacingLg,
          AppTheme.spacingXs,
          AppTheme.spacingLg,
          AppTheme.spacingLg,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: concluido
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 36,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Fila de cobrança concluída!',
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Você processou $_enviadosCount de $total aluno(s) pendentes.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          shape: const RoundedRectangleBorder(),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Concluir'),
                      ),
                    ),
                  ],
                )
              : _buildCurrentStep(
                  context,
                  aluno: widget.alunos[_currentIndex],
                  total: total,
                ),
        ),
      ),
    );
  }

  Widget _buildCurrentStep(
    BuildContext context, {
    required Aluno aluno,
    required int total,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final referencia = DateTime.now();
    final referenciaStatus = Aluno.referenciaStatusDaCompetencia(referencia);
    final totalEmAberto = aluno.valorEmAbertoAte(
      referencia,
      referenciaStatus: referenciaStatus,
    );
    final competenciasAbertas = aluno.totalCompetenciasEmAbertoAte(
      referencia,
      referenciaStatus: referenciaStatus,
    );
    final valorExibido = totalEmAberto > 0 ? totalEmAberto : aluno.mensalidade;
    final hasPhone = temTelefoneWhatsAppValido(aluno.telefone);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Fila rápida de cobrança',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.zero,
              ),
              child: Text(
                '${_currentIndex + 1} de $total',
                style: textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.zero,
          child: LinearProgressIndicator(
            value: (_currentIndex + 1) / total,
            minHeight: 6,
            backgroundColor: scheme.outline.withValues(alpha: 0.25),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(AppTheme.spacingMd),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.38),
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            border: Border.all(color: scheme.outline.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                aluno.nome,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Matrícula: ${aluno.matricula ?? "-"} • Vencimento dia ${aluno.diaVencimento}',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    competenciasAbertas > 1
                        ? '$competenciasAbertas mensalidades em aberto'
                        : 'Valor em aberto',
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    _currency.format(valorExibido),
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _processing || !hasPhone
              ? null
              : () => _enviarWhatsAppAtual(aluno),
          style: FilledButton.styleFrom(
            shape: const RoundedRectangleBorder(),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: _processing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const WhatsAppIcon(size: 18, color: Colors.white),
          label: const Text('Abrir WhatsApp e ir para o próximo'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _processing
                    ? null
                    : () => _copiarCobrancaAtual(aluno),
                style: OutlinedButton.styleFrom(
                  shape: const RoundedRectangleBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copiar Pix'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextButton.icon(
                onPressed: _processing ? null : () => _avancar(enviado: false),
                style: TextButton.styleFrom(
                  shape: const RoundedRectangleBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.skip_next_rounded, size: 18),
                label: const Text('Pular aluno'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
