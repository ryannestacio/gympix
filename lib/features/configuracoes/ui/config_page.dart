import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/utils/currency_input_formatter.dart';
import '../../../core/utils/firestore_error_formatter.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../auth/ui/sign_out_confirmation_dialog.dart';
import '../providers/config_providers.dart';
import 'widgets/config_cards.dart';
import 'widgets/config_sheets.dart';

class ConfigPage extends ConsumerStatefulWidget {
  const ConfigPage({super.key});

  @override
  ConsumerState<ConfigPage> createState() => _ConfigPageState();
}

class _ConfigPageState extends ConsumerState<ConfigPage> {
  final _pixController = TextEditingController();
  final _mensalidadeController = TextEditingController();

  @override
  void dispose() {
    _pixController.dispose();
    _mensalidadeController.dispose();
    super.dispose();
  }

  Future<void> _confirmAndSignOut() async {
    final shouldSignOut = await showSignOutConfirmationDialog(context);
    if (!mounted || !shouldSignOut) return;
    await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDesktopShell = MediaQuery.sizeOf(context).width >= 900;

    final pixAsync = ref.watch(pixCodeStreamProvider);
    final mensalidadeAsync = ref.watch(defaultMensalidadeStreamProvider);
    final slugAsync = ref.watch(tenantSlugStreamProvider);
    final nameAsync = ref.watch(tenantNameStreamProvider);
    final whatsappAsync = ref.watch(tenantWhatsappStreamProvider);
    final themeMode = ref.watch(themeModeProvider);
    final authAction = ref.watch(authControllerProvider);

    if (pixAsync.value != null &&
        _pixController.text.trim() != pixAsync.value) {
      _pixController.text = pixAsync.value!;
    }
    if (mensalidadeAsync.value != null) {
      final asText = formatBrl(mensalidadeAsync.value!);
      if (_mensalidadeController.text.trim() != asText) {
        _mensalidadeController.text = asText;
      }
    }

    ref.listen(authControllerProvider, (_, next) {
      if (next.hasError) {
        final error = next.error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error == null
                  ? 'Não foi possível sair da conta. Tente novamente.'
                  : formatFirestoreError(error),
            ),
          ),
        );
      }
    });

    final pixConfigured = (pixAsync.value ?? '').trim().isNotEmpty;
    final mensalidadeText = mensalidadeAsync.value != null
        ? formatBrl(mensalidadeAsync.value!)
        : '';

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppTheme.spacingLg,
            AppTheme.spacingLg,
            AppTheme.spacingLg,
            isDesktopShell ? AppTheme.spacingXl : 112,
          ),
          children: [
            const SettingsHeroCard(title: 'Configurações'),
            const SizedBox(height: AppTheme.spacingLg),
            const ConfigSectionHeader(
              title: 'Aparência',
              subtitle: 'Personalização de tema',
              icon: Icons.palette_outlined,
            ),
            const SizedBox(height: AppTheme.spacingSm),
            ConfigSectionCard(
              accentColor: scheme.primary,
              child: ConfigThemeModeSwitch(
                selectedMode: themeMode,
                onChanged: (mode) {
                  ref.read(themeModeProvider.notifier).setThemeMode(mode);
                },
              ),
            ),
            const SizedBox(height: AppTheme.spacingLg),
            const ConfigSectionHeader(
              title: 'Pagamentos',
              subtitle: 'Pix e valores padrão',
              icon: Icons.payment_outlined,
            ),
            const SizedBox(height: AppTheme.spacingSm),
            ConfigOptionTileCard.text(
              icon: Icons.qr_code_2_outlined,
              title: 'Chave Pix',
              subtitle: !pixConfigured
                  ? 'Defina a chave usada nas cobranças.'
                  : 'Chave cadastrada e pronta para uso.',
              onTap: () {
                if (!pixAsync.isLoading) {
                  ConfigSheets.openPixSheet(
                    context,
                    ref,
                    pixController: _pixController,
                  );
                }
              },
            ),
            const SizedBox(height: AppTheme.spacingSm),
            ConfigOptionTileCard.text(
              icon: Icons.attach_money_rounded,
              title: 'Mensalidade padrão',
              subtitle: mensalidadeText.isEmpty
                  ? 'Defina o valor sugerido no cadastro de alunos.'
                  : 'Valor atual: $mensalidadeText',
              onTap: () {
                if (!mensalidadeAsync.isLoading) {
                  ConfigSheets.openMensalidadeSheet(
                    context,
                    ref,
                    mensalidadeController: _mensalidadeController,
                  );
                }
              },
            ),
            const SizedBox(height: AppTheme.spacingLg),
            const ConfigSectionHeader(
              title: 'Portal do Aluno',
              subtitle: 'Identidade, link público e canal de comprovantes',
              icon: Icons.launch_rounded,
            ),
            const SizedBox(height: AppTheme.spacingSm),
            ConfigOptionTileCard.asyncText(
              icon: Icons.link_rounded,
              title: 'Link do Portal do Aluno',
              asyncValue: slugAsync,
              emptyPlaceholder:
                  'Crie um código de acesso para gerar o link do portal.',
              formatter: (slug) =>
                  'Código ativo: @$slug\nLink: gympixapp.web.app/portal?tenant=$slug',
              onTap: () => ConfigSheets.openPortalSlugSheet(context, ref),
            ),
            const SizedBox(height: AppTheme.spacingSm),
            ConfigOptionTileCard.asyncText(
              icon: Icons.business_rounded,
              title: 'Nome da Academia',
              asyncValue: nameAsync,
              emptyPlaceholder: 'Toque para configurar o nome da academia.',
              formatter: (name) => name,
              onTap: () => ConfigSheets.openPortalGymNameSheet(context, ref),
            ),
            const SizedBox(height: AppTheme.spacingSm),
            ConfigOptionTileCard.asyncText(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'WhatsApp para Comprovantes',
              asyncValue: whatsappAsync,
              emptyPlaceholder:
                  'Configure para o aluno enviar comprovantes com 1 toque.',
              formatter: (phone) => 'Ativo no portal: $phone',
              onTap: () => ConfigSheets.openPortalWhatsappSheet(context, ref),
            ),
            const SizedBox(height: AppTheme.spacingLg),
            const ConfigSectionHeader(
              title: 'Sistema',
              subtitle: 'Sessão e informações do app',
              icon: Icons.info_outline_rounded,
            ),
            const SizedBox(height: AppTheme.spacingSm),
            ConfigSectionCard(
              accentColor: scheme.secondary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Versão do app',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTheme.spacingSm,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '1.3.0',
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTheme.spacingSm),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: authAction.isLoading
                          ? null
                          : _confirmAndSignOut,
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        foregroundColor: scheme.error,
                        side: BorderSide(
                          color: scheme.error.withValues(alpha: 0.3),
                        ),
                      ),
                      icon: authAction.isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.logout_rounded, size: 18),
                      label: Text(authAction.isLoading ? 'Saindo...' : 'Sair'),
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
}
