import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_theme_extensions.dart';
import '../../../core/widgets/whatsapp_icon.dart';
import '../../alunos/models/aluno.dart';
import '../../alunos/services/telefone_whatsapp_service.dart';
import '../providers/portal_auth_provider.dart';

class PortalPainelPage extends ConsumerStatefulWidget {
  const PortalPainelPage({super.key});

  @override
  ConsumerState<PortalPainelPage> createState() => _PortalPainelPageState();
}

class _PortalPainelPageState extends ConsumerState<PortalPainelPage> {
  final _currencyFormatter = NumberFormat.simpleCurrency(locale: 'pt_BR');

  void _copiarPix(String? payload) {
    if (payload == null || payload.trim().isEmpty) return;
    Clipboard.setData(ClipboardData(text: payload));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Código Pix Copia e Cola copiado para a área de transferência!',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _enviarComprovanteWhatsApp({
    required String whatsappRaw,
    required Aluno aluno,
    required String competenciaDescricao,
    required double valor,
  }) async {
    final normalized = normalizarTelefoneWhatsApp(whatsappRaw);
    final texto =
        'Olá! Realizei o pagamento Pix de ${_currencyFormatter.format(valor)} '
        'referente a $competenciaDescricao (Aluno: ${aluno.nome}, Matrícula: ${aluno.matricula ?? "-"}). '
        'Vou anexar o comprovante a seguir!';

    if (normalized == null) {
      await Clipboard.setData(ClipboardData(text: texto));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mensagem de comprovante copiada!')),
      );
      return;
    }

    final uri = Uri.parse(
      'https://wa.me/$normalized?text=${Uri.encodeComponent(texto)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showPaymentDialog(
    PagamentoMensal pagamento,
    Aluno aluno, {
    required double valorTotalAberto,
    required int competenciasEmAberto,
  }) {
    final bool temPendencia = valorTotalAberto > 0;
    final bool estaPago = !temPendencia && pagamento.status == PagamentoStatus.pago;
    final nextMonth = DateTime(DateTime.now().year, DateTime.now().month + 1);
    final nextCompetencia = Aluno.competenciaAtual(nextMonth);
    final valor = temPendencia
        ? valorTotalAberto
        : (estaPago ? aluno.mensalidade : pagamento.valor);
    final descricaoCompetencia = competenciasEmAberto > 1
        ? '$competenciasEmAberto mensalidades em aberto'
        : (estaPago
              ? 'Adiantamento ($nextCompetencia)'
              : 'Competência ${pagamento.competencia}');

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        final theme = Theme.of(dialogContext);
        final scheme = theme.colorScheme;
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.spacingLg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            estaPago
                                ? 'Adiantar Mensalidade'
                                : 'Pagar Mensalidade',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(dialogContext).pop(),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 12),
                    Text(
                      descricaoCompetencia,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Valor: ${_currencyFormatter.format(valor)}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Consumer(
                      builder: (context, ref, _) {
                        final pixPayloadAsync = ref.watch(
                          portalPixPayloadProvider,
                        );
                        return pixPayloadAsync.when(
                          data: (payload) {
                            if (payload == null || payload.isEmpty) {
                              return const Center(
                                child: Text('Erro ao gerar código Pix.'),
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.radiusMd,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.08,
                                          ),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: QrImageView(
                                      data: payload,
                                      version: QrVersions.auto,
                                      size: 184.0,
                                      gapless: false,
                                      backgroundColor: Colors.white,
                                      errorStateBuilder: (cxt, err) {
                                        return const Center(
                                          child: Text('Erro ao gerar QR Code'),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                FilledButton.icon(
                                  onPressed: () => _copiarPix(payload),
                                  icon: const Icon(Icons.copy_rounded),
                                  label: const Text(
                                    'Copiar Código Copia e Cola',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                ),
                              ],
                            );
                          },
                          loading: () => const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 30),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          error: (err, _) => Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Text(
                              err
                                  .toString()
                                  .replaceFirst('Exception: ', '')
                                  .replaceFirst('StateError: ', ''),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.error,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Consumer(
                      builder: (context, ref, _) {
                        final meta = ref
                            .watch(portalTenantMetadataProvider)
                            .value;
                        final whatsapp = meta?.whatsapp;
                        if (whatsapp != null && whatsapp.isNotEmpty) {
                          return OutlinedButton.icon(
                            onPressed: () => _enviarComprovanteWhatsApp(
                              whatsappRaw: whatsapp,
                              aluno: aluno,
                              competenciaDescricao: descricaoCompetencia,
                              valor: valor,
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: const StadiumBorder(),
                            ),
                            icon: const WhatsAppIcon(size: 18),
                            label: const Text('Enviar comprovante no WhatsApp'),
                          );
                        }
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer.withValues(
                              alpha: 0.22,
                            ),
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusMd,
                            ),
                            border: Border.all(
                              color: scheme.primary.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                color: scheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Após concluir o Pix, envie o comprovante para a recepção da academia.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      style: TextButton.styleFrom(shape: const StadiumBorder()),
                      child: const Text('Fechar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionButton(
    ThemeData theme,
    ColorScheme scheme,
    AppThemeExtensions ext,
    PagamentoMensal pagamento,
    Aluno aluno, {
    required double valorTotalAberto,
    required int competenciasEmAberto,
  }) {
    final bool temPendencia = valorTotalAberto > 0;
    final bool estaPago = !temPendencia && pagamento.status == PagamentoStatus.pago;
    final label = competenciasEmAberto > 1
        ? 'Quitar $competenciasEmAberto pendências (${_currencyFormatter.format(valorTotalAberto)})'
        : (estaPago ? 'Adiantar próxima mensalidade' : 'Pagar mensalidade com Pix');

    void onPressed() => _showPaymentDialog(
      pagamento,
      aluno,
      valorTotalAberto: valorTotalAberto,
      competenciasEmAberto: competenciasEmAberto,
    );

    if (estaPago) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.arrow_forward_rounded),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: const StadiumBorder(),
        ),
      );
    }

    final hasAtraso =
        pagamento.status == PagamentoStatus.atrasado || competenciasEmAberto > 1;
    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.qr_code_2_rounded),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      style: FilledButton.styleFrom(
        backgroundColor: hasAtraso ? scheme.error : ext.success,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: const StadiumBorder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final darkTheme = AppTheme.dark();
    final scheme = darkTheme.colorScheme;
    final ext = darkTheme.extension<AppThemeExtensions>() ?? AppThemeExtensions.dark;
    final authState = ref.watch(portalAuthProvider);
    final aluno = authState.aluno;

    if (authState.isRestoring) {
      return Theme(
        data: darkTheme,
        child: Scaffold(
          backgroundColor: darkTheme.scaffoldBackgroundColor,
          body: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (aluno == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/portal');
      });
      return Theme(
        data: darkTheme,
        child: Scaffold(
          backgroundColor: darkTheme.scaffoldBackgroundColor,
          body: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final referencia = DateTime.now();
    final referenciaStatus = Aluno.referenciaStatusDaCompetencia(referencia);
    final pagamentoAtual = aluno.pagamentoDoMes(referencia);
    final competenciasEmAberto = aluno.totalCompetenciasEmAbertoAte(
      referencia,
      referenciaStatus: referenciaStatus,
    );
    final valorTotalAberto = aluno.valorEmAbertoAte(
      referencia,
      referenciaStatus: referenciaStatus,
    );
    final pendenciasAnteriores = aluno
        .pagamentosAte(referencia, referenciaStatus: referenciaStatus)
        .where(
          (p) => !p.pago && p.competencia != pagamentoAtual.competencia,
        )
        .toList();
    final tenantMeta = ref.watch(portalTenantMetadataProvider).value;

    return Theme(
      data: darkTheme,
      child: Scaffold(
        backgroundColor: darkTheme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/logo-gympix-pb.png',
                height: 24,
                cacheWidth: 64,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  tenantMeta?.nome ?? 'Portal do Aluno',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              onPressed: () {
                ref.read(portalAuthProvider.notifier).logout();
                context.go('/portal');
              },
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Sair do Portal',
            ),
          ],
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spacingLg,
              vertical: AppTheme.spacingMd,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildProfileCard(darkTheme, scheme, aluno),
                    const SizedBox(height: 16),
                    if (pendenciasAnteriores.isNotEmpty) ...[
                      _buildRetroactiveAlertCard(
                        darkTheme,
                        scheme,
                        pendenciasAnteriores,
                        valorTotalAberto,
                      ),
                      const SizedBox(height: 16),
                    ],
                    _buildStatusCard(darkTheme, scheme, ext, pagamentoAtual),
                    const SizedBox(height: 20),
                    _buildActionButton(
                      darkTheme,
                      scheme,
                      ext,
                      pagamentoAtual,
                      aluno,
                      valorTotalAberto: valorTotalAberto,
                      competenciasEmAberto: competenciasEmAberto,
                    ),
                    const SizedBox(height: 24),
                    _buildHistorySection(darkTheme, scheme, ext, aluno),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16, left: 16, right: 16),
            child: RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: darkTheme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                ),
                children: [
                  const TextSpan(text: 'Desenvolvido Por '),
                  TextSpan(
                    text: 'Ryan Estácio',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
                      decoration: TextDecoration.underline,
                    ),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () async {
                        final uri = Uri.parse('https://ryanestacio.com.br/');
                        try {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        } catch (_) {}
                      },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRetroactiveAlertCard(
    ThemeData theme,
    ColorScheme scheme,
    List<PagamentoMensal> pendenciasAnteriores,
    double valorTotalAberto,
  ) {
    final comps = pendenciasAnteriores.map((p) => p.competencia).join(', ');
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingMd),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: scheme.error.withValues(alpha: 0.32)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: scheme.error, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mensalidades anteriores em aberto',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.error,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Competências pendentes: $comps • Total acumulado: ${_currencyFormatter.format(valorTotalAberto)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(ThemeData theme, ColorScheme scheme, Aluno aluno) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingLg),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: scheme.primaryContainer,
              child: Icon(
                Icons.person_rounded,
                color: scheme.onPrimaryContainer,
                size: 30,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    aluno.nome,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Matrícula: ${aluno.matricula ?? "N/A"} • Vencimento dia ${aluno.diaVencimento}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(
    ThemeData theme,
    ColorScheme scheme,
    AppThemeExtensions ext,
    PagamentoMensal pagamento,
  ) {
    final bool estaPago = pagamento.status == PagamentoStatus.pago;
    final color = estaPago
        ? ext.success
        : (pagamento.status == PagamentoStatus.atrasado
              ? scheme.error
              : ext.warning);
    final icon = estaPago
        ? Icons.check_circle_rounded
        : (pagamento.status == PagamentoStatus.atrasado
              ? Icons.error_rounded
              : Icons.pending_actions_rounded);

    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        side: BorderSide(color: color.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingLg),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 28),
                const SizedBox(width: 10),
                Text(
                  'Mensalidade de ${pagamento.competencia}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              estaPago
                  ? 'EM DIA'
                  : (pagamento.status == PagamentoStatus.atrasado
                        ? 'ATRASADA'
                        : 'PENDENTE'),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Valor: ${_currencyFormatter.format(pagamento.valor)}',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistorySection(
    ThemeData theme,
    ColorScheme scheme,
    AppThemeExtensions ext,
    Aluno aluno,
  ) {
    final sortedKeys = aluno.pagamentos.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Histórico de Mensalidades',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: scheme.onSurface,
            ),
          ),
        ),
        if (sortedKeys.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Nenhum histórico encontrado.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sortedKeys.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final key = sortedKeys[index];
              final pagamento = aluno.pagamentos[key]!;
              final bool estaPago = pagamento.status == PagamentoStatus.pago;
              final statusColor = estaPago
                  ? ext.success
                  : (pagamento.status == PagamentoStatus.atrasado
                        ? scheme.error
                        : ext.warning);

              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                title: Text(
                  'Mensalidade $key',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: pagamento.pagoEm != null
                    ? Text(
                        'Pago em: ${DateFormat('dd/MM/yyyy').format(pagamento.pagoEm!)}',
                      )
                    : Text('Vence dia ${pagamento.diaVencimento}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _currencyFormatter.format(pagamento.valor),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        pagamento.statusLabel,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
