import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/whatsapp_icon.dart';
import '../controllers/auth_controller.dart';
import '../models/auth_access_state.dart';
import '../providers/auth_providers.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  static const _logoLightPath = 'assets/images/logo-gympix-colorida.png';
  static const _contactPhoneDigits = '5582982199052';
  static const _contactMessage =
      'Olá, Ryan! Tenho interesse em obter o app GymPix.';
  static final _emailRegex = RegExp(
    r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$",
  );

  // Paleta visual espelhada do NextOS (src/app/login/page.tsx + globals.css).
  static const _ink = Color(0xFF1F242D);
  static const _wordmarkDark = Color(0xFF18181B);
  static const _textSecondary = Color(0xFF52525B);
  static const _textMuted = Color(0xFF71717A);
  static const _placeholder = Color(0xFFA1A1AA);
  static const _border = Color(0xFFD4D4D8);
  static const _borderDisabled = Color(0xFFE4E4E7);
  static const _errorColor = Color(0xFFDC2626);

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onSubmit() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    await ref
        .read(authControllerProvider.notifier)
        .signInWithEmailAndPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );
  }

  Future<void> _openWhatsAppContact() async {
    final encodedMessage = Uri.encodeComponent(_contactMessage);
    final uri = Uri.parse(
      'https://wa.me/$_contactPhoneDigits?text=$encodedMessage',
    );
    const mode = kIsWeb
        ? LaunchMode.platformDefault
        : LaunchMode.externalApplication;

    try {
      final opened = await launchUrl(uri, mode: mode);
      if (opened || !mounted) return;
    } catch (_) {
      // Fallback abaixo para evitar friccao no Web/browsers mais restritivos.
    }

    if (!mounted) return;
    final copied = await _copyTextSafely(uri.toString());
    if (!mounted) return;
    final message = copied
        ? 'Nao foi possivel abrir o WhatsApp. Link copiado para a area de transferencia.'
        : 'Nao foi possivel abrir o WhatsApp no momento.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _copyTextSafely(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (_) {
      return false;
    }
  }

  InputDecoration _inputDecoration({
    required String hintText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        fontSize: 15,
        color: _placeholder,
        fontWeight: FontWeight.w400,
      ),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      suffixIcon: suffixIcon,
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: _border),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: _border),
      ),
      disabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: _borderDisabled),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: _errorColor),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: _errorColor, width: 1.5),
      ),
    );
  }

  Future<void> _openForgotPasswordDialog() async {
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final dialogFormKey = GlobalKey<FormState>();

    final confirmedEmail = await showDialog<String>(
      context: context,
      builder: (dialogCtx) {
        return Theme(
          data: AppTheme.light(),
          child: AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
              side: BorderSide(color: _border),
            ),
            title: const Text(
              'Recuperar senha',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            content: Form(
              key: dialogFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Informe o email da sua academia para receber o link de redefinição de senha.',
                    style: TextStyle(color: _textSecondary, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: resetEmailController,
                    keyboardType: TextInputType.emailAddress,
                    autofocus: true,
                    style: const TextStyle(fontSize: 15, color: _ink),
                    decoration: _inputDecoration(
                      hintText: 'seuemail@exemplo.com',
                    ).copyWith(
                      labelText: 'Email',
                      labelStyle: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty) return 'Informe seu email.';
                      if (!_emailRegex.hasMatch(email)) {
                        return 'Email invalido.';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: _textSecondary,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.zero,
                  ),
                ),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () {
                  if (dialogFormKey.currentState?.validate() ?? false) {
                    Navigator.of(dialogCtx).pop(
                      resetEmailController.text.trim(),
                    );
                  }
                },
                style: TextButton.styleFrom(
                  foregroundColor: _ink,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.zero,
                  ),
                ),
                child: const Text('Enviar link'),
              ),
            ],
          ),
        );
      },
    );
    resetEmailController.dispose();

    if (confirmedEmail == null || !mounted) return;
    await ref
        .read(authControllerProvider.notifier)
        .sendPasswordResetEmail(confirmedEmail);
    if (!mounted) return;
    final currentState = ref.read(authControllerProvider);
    if (!currentState.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Link de redefinição enviado para $confirmedEmail.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authAction = ref.watch(authControllerProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 640;

    ref.listen(authControllerProvider, (previous, next) {
      if (next.hasError) {
        final message = next.error.toString();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Falha: $message')));
      }
    });
    ref.listen(authAccessStateProvider, (previous, next) {
      final access = next.asData?.value;
      if (access?.status == AuthAccessStatus.authorized) {
        String? from;
        try {
          from = GoRouterState.of(context).uri.queryParameters['from'];
        } catch (_) {
          from = null;
        }
        final target =
            (from != null &&
                from.startsWith('/') &&
                !from.startsWith('/login'))
            ? from
            : '/';
        context.go(target);
      }
    });

    return Theme(
      data: AppTheme.light(),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 40,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 448),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Cabeçalho limpo no padrão NextOS: wordmark + logo sobre divisória 1.5px.
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 20,
                              ),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                border: Border(
                                  bottom: BorderSide(
                                    color: _border,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text.rich(
                                    TextSpan(
                                      style: TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.75,
                                        height: 1.1,
                                        color: _wordmarkDark,
                                      ),
                                      children: [
                                        TextSpan(text: 'Gym'),
                                        TextSpan(
                                          text: 'Pix',
                                          style: TextStyle(
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Image.asset(
                                    _logoLightPath,
                                    height: 40,
                                    fit: BoxFit.contain,
                                    cacheWidth: 164,
                                    semanticLabel: 'Logo GymPix',
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.all(isWide ? 32 : 24),
                              child: AutofillGroup(
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const Text(
                                        'Entrar no sistema',
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w600,
                                          color: _ink,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Use seu email e senha para acessar o GymPix.',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w400,
                                          color: _textSecondary,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      const Text(
                                        'Email',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: _ink,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      TextFormField(
                                        controller: _emailController,
                                        autofillHints: const [
                                          AutofillHints.username,
                                        ],
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        enabled: !authAction.isLoading,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          color: _ink,
                                        ),
                                        decoration: _inputDecoration(
                                          hintText: 'seuemail@exemplo.com',
                                        ),
                                        validator: (value) {
                                          final email = value?.trim() ?? '';
                                          if (email.isEmpty) {
                                            return 'Informe seu email.';
                                          }
                                          if (!_emailRegex.hasMatch(email)) {
                                            return 'Email invalido.';
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 16),
                                      const Text(
                                        'Senha',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: _ink,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      TextFormField(
                                        controller: _passwordController,
                                        autofillHints: const [
                                          AutofillHints.password,
                                        ],
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.done,
                                        enabled: !authAction.isLoading,
                                        onFieldSubmitted: (_) => _onSubmit(),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          color: _ink,
                                        ),
                                        decoration: _inputDecoration(
                                          hintText:
                                              '\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022',
                                          suffixIcon: IconButton(
                                            tooltip: _obscurePassword
                                                ? 'Mostrar senha'
                                                : 'Ocultar senha',
                                            onPressed: () {
                                              setState(() {
                                                _obscurePassword =
                                                    !_obscurePassword;
                                              });
                                            },
                                            icon: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                        .visibility_off_outlined,
                                              color: _textMuted,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                        validator: (value) {
                                          final password = value ?? '';
                                          if (password.isEmpty) {
                                            return 'Informe sua senha.';
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 10),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: authAction.isLoading
                                              ? null
                                              : _openForgotPasswordDialog,
                                          style: TextButton.styleFrom(
                                            foregroundColor: _textSecondary,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 4,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            shape: const RoundedRectangleBorder(
                                              borderRadius: BorderRadius.zero,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          child: const Text(
                                            'Esqueci minha senha?',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      SizedBox(
                                        height: 44,
                                        child: FilledButton(
                                          onPressed: authAction.isLoading
                                              ? null
                                              : _onSubmit,
                                          style: FilledButton.styleFrom(
                                            backgroundColor: _ink,
                                            foregroundColor: Colors.white,
                                            disabledBackgroundColor: _ink
                                                .withValues(alpha: 0.6),
                                            shape: const RoundedRectangleBorder(
                                              borderRadius: BorderRadius.zero,
                                            ),
                                            elevation: 0,
                                            textStyle: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          child: authAction.isLoading
                                              ? const SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        valueColor:
                                                            AlwaysStoppedAnimation<
                                                              Color
                                                            >(Colors.white),
                                                      ),
                                                )
                                              : const Text('Entrar'),
                                        ),
                                      ),
                                      const SizedBox(height: 22),
                                      const Row(
                                        children: [
                                          Expanded(
                                            child: Divider(
                                              color: _border,
                                              thickness: 1,
                                            ),
                                          ),
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            child: Text(
                                              'ou',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: _textMuted,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Divider(
                                              color: _border,
                                              thickness: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      const Text(
                                        'Quer levar o GymPix para sua academia?',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: _ink,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Entre em contato para obter o app.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: _textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        height: 44,
                                        child: OutlinedButton.icon(
                                          onPressed: _openWhatsAppContact,
                                          icon: const WhatsAppIcon(size: 18),
                                          label: const Text(
                                            'Entrar em contato no WhatsApp',
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            backgroundColor: Colors.white,
                                            foregroundColor: _ink,
                                            side: const BorderSide(
                                              color: _border,
                                            ),
                                            shape: const RoundedRectangleBorder(
                                              borderRadius: BorderRadius.zero,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      const Text(
                                        'Todos os direitos reservados a Ryan Estácio',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: _textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
