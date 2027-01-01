import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/firebase_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_extensions.dart';
import '../../../../core/utils/currency_input_formatter.dart';
import '../../../../core/utils/firestore_error_formatter.dart';
import '../../../../core/utils/firestore_sync_status.dart';
import '../../../../core/utils/phone_input_formatter.dart';
import '../../../../core/utils/pix_key_validator.dart';
import '../../providers/config_providers.dart';

class ConfigSheets {
  ConfigSheets._();

  static Future<void> openPixSheet(
    BuildContext context,
    WidgetRef ref, {
    required TextEditingController pixController,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var saving = false;
        var tipoChave = _detectarTipoChave(pixController.text);

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final theme = Theme.of(modalCtx);
            final scheme = theme.colorScheme;

            Future<void> submit() async {
              if (saving) return;
              final cleaned = pixController.text.trim();
              if (cleaned.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Informe uma chave Pix.')),
                );
                return;
              }
              if (!PixKeyValidator.isValid(cleaned)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Chave Pix inválida. Verifique o formato informado.',
                    ),
                  ),
                );
                return;
              }

              setModalState(() => saving = true);
              try {
                await ref.read(configRepositoryProvider).setPixCode(cleaned);
                final syncState = await waitForFirestoreSync(
                  ref.read(firestoreProvider),
                );
                if (modalCtx.mounted) Navigator.of(modalCtx).pop();
                if (context.mounted) {
                  final message = syncState == FirestoreSyncState.synced
                      ? 'Chave Pix salva e sincronizada.'
                      : 'Chave Pix salva localmente. Sincronizaremos quando a internet voltar.';
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(message)));
                }
              } catch (e) {
                if (modalCtx.mounted) setModalState(() => saving = false);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(formatFirestoreError(e))),
                  );
                }
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppTheme.spacingLg,
                AppTheme.spacingSm,
                AppTheme.spacingLg,
                AppTheme.spacingLg +
                    MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Chave Pix',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.content_paste_rounded, size: 16),
                        label: const Text('Colar'),
                        onPressed: () async {
                          final data = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          if (data?.text != null) {
                            pixController.text = data!.text!;
                            setModalState(() {
                              tipoChave = _detectarTipoChave(data.text!);
                            });
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Cadastre sua chave Pix estática ou o código Copia e Cola completo para gerar as cobranças dos alunos.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingMd),
                  TextField(
                    controller: pixController,
                    minLines: 3,
                    maxLines: 5,
                    textInputAction: TextInputAction.newline,
                    onChanged: (text) {
                      setModalState(() {
                        tipoChave = _detectarTipoChave(text);
                      });
                    },
                    decoration: const InputDecoration(
                      hintText: 'Cole a chave Pix ou código Copia e Cola...',
                    ),
                  ),
                  _buildFeedbackTipoChave(tipoChave, theme, modalCtx),
                  const SizedBox(height: AppTheme.spacingLg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: saving ? null : submit,
                      style: FilledButton.styleFrom(
                        shape: const RoundedRectangleBorder(),
                      ),
                      icon: saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined, size: 18),
                      label: Text(saving ? 'Salvando...' : 'Salvar chave Pix'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static Future<void> openMensalidadeSheet(
    BuildContext context,
    WidgetRef ref, {
    required TextEditingController mensalidadeController,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var saving = false;
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final scheme = Theme.of(modalCtx).colorScheme;

            Future<void> submit() async {
              if (saving) return;
              final value = parseBrlCurrency(mensalidadeController.text.trim());
              if (value == null || value <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Valor de mensalidade inválido.'),
                  ),
                );
                return;
              }

              setModalState(() => saving = true);
              try {
                await ref
                    .read(configRepositoryProvider)
                    .setDefaultMensalidade(value);
                final syncState = await waitForFirestoreSync(
                  ref.read(firestoreProvider),
                );
                if (modalCtx.mounted) Navigator.of(modalCtx).pop();
                if (context.mounted) {
                  final message = syncState == FirestoreSyncState.synced
                      ? 'Mensalidade padrão salva e sincronizada.'
                      : 'Mensalidade salva localmente. Sincronizaremos quando a internet voltar.';
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(message)));
                }
              } catch (e) {
                if (modalCtx.mounted) setModalState(() => saving = false);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(formatFirestoreError(e))),
                  );
                }
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppTheme.spacingLg,
                AppTheme.spacingSm,
                AppTheme.spacingLg,
                AppTheme.spacingLg +
                    MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mensalidade padrão',
                    style: Theme.of(modalCtx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Valor sugerido automaticamente ao cadastrar novos alunos para agilizar seu preenchimento.',
                    style: Theme.of(modalCtx).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingMd),
                  TextField(
                    controller: mensalidadeController,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [BrlCurrencyInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Valor da Mensalidade',
                      hintText: 'Ex: R\$ 80,00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingSm),
                  Text(
                    'Valores sugeridos',
                    style: Theme.of(modalCtx).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [60.0, 70.0, 80.0, 90.0, 100.0, 120.0, 150.0]
                          .map((val) {
                            final valText = formatBrl(val);
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ActionChip(
                                shape: const RoundedRectangleBorder(),
                                label: Text('R\$ ${val.toStringAsFixed(0)}'),
                                onPressed: () {
                                  mensalidadeController.text = valText;
                                },
                              ),
                            );
                          })
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingLg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: saving ? null : submit,
                      style: FilledButton.styleFrom(
                        shape: const RoundedRectangleBorder(),
                      ),
                      icon: saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined, size: 18),
                      label: Text(
                        saving ? 'Salvando...' : 'Salvar mensalidade padrão',
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static Future<void> openPortalSlugSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final currentSlug = ref.read(tenantSlugStreamProvider).value ?? '';
    final slugController = TextEditingController(text: currentSlug);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var saving = false;
        String? errorMessage;
        final formKey = GlobalKey<FormState>();

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final theme = Theme.of(modalCtx);
            final scheme = theme.colorScheme;

            Future<void> submit() async {
              if (!formKey.currentState!.validate() || saving) return;

              setModalState(() {
                saving = true;
                errorMessage = null;
              });

              try {
                await ref
                    .read(configRepositoryProvider)
                    .setTenantSlug(slugController.text.trim());
                if (modalCtx.mounted) Navigator.of(modalCtx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Código de acesso do portal atualizado!'),
                    ),
                  );
                }
              } catch (e) {
                if (modalCtx.mounted) {
                  setModalState(() {
                    errorMessage = e
                        .toString()
                        .replaceFirst('Exception: ', '')
                        .replaceFirst('StateError: ', '');
                    saving = false;
                  });
                }
              }
            }

            final slugText = slugController.text.trim();
            final generatedLink = slugText.isNotEmpty
                ? 'https://gympixapp.web.app/portal?tenant=$slugText'
                : '';

            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppTheme.spacingLg,
                AppTheme.spacingSm,
                AppTheme.spacingLg,
                AppTheme.spacingLg +
                    MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Link do Portal do Aluno',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Defina um código curto e amigável (como o @ de uma rede social) para identificar sua academia no link do aluno.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacingMd),
                    TextFormField(
                      controller: slugController,
                      autofocus: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => submit(),
                      onChanged: (_) => setModalState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Código da Academia',
                        prefixText: '@ ',
                        hintText: 'ex: academiabemestar',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Informe o código da academia.';
                        }
                        if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(v.trim())) {
                          return 'Use apenas letras, números, - e _.';
                        }
                        return null;
                      },
                    ),
                    if (generatedLink.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusMd,
                          ),
                          border: Border.all(
                            color: scheme.outline.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Link gerado:',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    generatedLink,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: scheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              tooltip: 'Copiar link',
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: generatedLink),
                                );
                                if (modalCtx.mounted) {
                                  ScaffoldMessenger.of(modalCtx).showSnackBar(
                                    const SnackBar(
                                      content: Text('Link copiado!'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorMessage!,
                        style: TextStyle(
                          color: scheme.error,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTheme.spacingLg),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: saving ? null : submit,
                        style: FilledButton.styleFrom(
                          shape: const RoundedRectangleBorder(),
                        ),
                        icon: saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: Text(saving ? 'Salvando...' : 'Salvar Código'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static Future<void> openPortalGymNameSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final currentName = ref.read(tenantNameStreamProvider).value ?? '';
    final nameController = TextEditingController(text: currentName);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var saving = false;
        String? errorMessage;
        final formKey = GlobalKey<FormState>();

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final theme = Theme.of(modalCtx);
            final scheme = theme.colorScheme;

            Future<void> submit() async {
              if (!formKey.currentState!.validate() || saving) return;

              setModalState(() {
                saving = true;
                errorMessage = null;
              });

              try {
                await ref
                    .read(configRepositoryProvider)
                    .setTenantName(nameController.text.trim());
                if (modalCtx.mounted) Navigator.of(modalCtx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Nome da academia atualizado!'),
                    ),
                  );
                }
              } catch (e) {
                if (modalCtx.mounted) {
                  setModalState(() {
                    errorMessage = e
                        .toString()
                        .replaceFirst('Exception: ', '')
                        .replaceFirst('StateError: ', '');
                    saving = false;
                  });
                }
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppTheme.spacingLg,
                AppTheme.spacingSm,
                AppTheme.spacingLg,
                AppTheme.spacingLg +
                    MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Nome da Academia',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Defina o nome oficial exibido no Portal do Aluno, nos recibos e na carteirinha digital.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacingMd),
                    TextFormField(
                      controller: nameController,
                      autofocus: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => submit(),
                      decoration: const InputDecoration(
                        labelText: 'Nome da Academia',
                        hintText: 'ex: Academia Bem Estar',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Informe o nome da academia.';
                        }
                        return null;
                      },
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: saving ? null : submit,
                      style: FilledButton.styleFrom(
                        shape: const RoundedRectangleBorder(),
                      ),
                      child: saving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Salvar Nome'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static Future<void> openPortalWhatsappSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final currentPhone = ref.read(tenantWhatsappStreamProvider).value ?? '';
    final phoneController = TextEditingController(text: currentPhone);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var saving = false;
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final theme = Theme.of(modalCtx);
            final scheme = theme.colorScheme;

            Future<void> submit() async {
              if (saving) return;
              final digits = phoneController.text.replaceAll(RegExp(r'\D'), '');
              if (digits.isNotEmpty &&
                  (digits.length < 10 || digits.length > 13)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Informe um WhatsApp válido com DDD.'),
                  ),
                );
                return;
              }
              setModalState(() => saving = true);
              try {
                await ref
                    .read(configRepositoryProvider)
                    .setTenantWhatsapp(phoneController.text.trim());
                if (modalCtx.mounted) Navigator.of(modalCtx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('WhatsApp da academia atualizado!'),
                    ),
                  );
                }
              } catch (e) {
                if (modalCtx.mounted) setModalState(() => saving = false);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(formatFirestoreError(e))),
                  );
                }
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppTheme.spacingLg,
                AppTheme.spacingSm,
                AppTheme.spacingLg,
                AppTheme.spacingLg +
                    MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'WhatsApp para Comprovantes',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Exibe um botão direto no Portal do Aluno para o aluno enviar o comprovante Pix em 1 toque.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppTheme.spacingMd),
                  TextField(
                    controller: phoneController,
                    autofocus: true,
                    keyboardType: TextInputType.phone,
                    inputFormatters: const [BrPhoneInputFormatter()],
                    onSubmitted: (_) => submit(),
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp da Academia (opcional)',
                      hintText: '(82) 99999-9999',
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: saving ? null : submit,
                    style: FilledButton.styleFrom(
                      shape: const RoundedRectangleBorder(),
                    ),
                    child: saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Salvar WhatsApp'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static String _detectarTipoChave(String key) {
    final cleaned = key.trim();
    if (cleaned.isEmpty) return '';
    if (cleaned.startsWith('000201')) return 'copia_cola';

    final emailRegex = RegExp(
      r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$",
    );
    if (emailRegex.hasMatch(cleaned)) return 'email';

    final digitsOnly = cleaned.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length == 11) return 'cpf_celular';
    if (digitsOnly.length == 13) return 'celular_ddi';
    if (digitsOnly.length == 14) return 'cnpj';

    final evpRegex = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    if (evpRegex.hasMatch(cleaned)) return 'aleatoria';

    return 'invalido';
  }

  static Widget _buildFeedbackTipoChave(
    String tipo,
    ThemeData theme,
    BuildContext context,
  ) {
    if (tipo.isEmpty) return const SizedBox.shrink();

    final scheme = theme.colorScheme;
    final ext = AppThemeExtensions.of(context);
    late final IconData icon;
    late final String label;
    late final Color color;

    switch (tipo) {
      case 'copia_cola':
        icon = Icons.qr_code_2_rounded;
        label = 'Código Pix Copia e Cola completo detectado.';
        color = ext.success;
      case 'email':
        icon = Icons.email_outlined;
        label = 'Tipo detectado: E-mail (Gerará QR Code estático).';
        color = scheme.primary;
      case 'cpf_celular':
        icon = Icons.badge_outlined;
        label = 'Tipo detectado: CPF ou Celular (Gerará QR Code estático).';
        color = scheme.primary;
      case 'celular_ddi':
        icon = Icons.phone_android_outlined;
        label = 'Tipo detectado: Celular com DDI (Gerará QR Code estático).';
        color = scheme.primary;
      case 'cnpj':
        icon = Icons.business_outlined;
        label = 'Tipo detectado: CNPJ (Gerará QR Code estático).';
        color = scheme.primary;
      case 'aleatoria':
        icon = Icons.vpn_key_outlined;
        label =
            'Tipo detectado: Chave Aleatória EVP (Gerará QR Code estático).';
        color = scheme.primary;
      default:
        icon = Icons.warning_amber_rounded;
        label = 'Formato desconhecido ou chave inválida.';
        color = scheme.error;
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
