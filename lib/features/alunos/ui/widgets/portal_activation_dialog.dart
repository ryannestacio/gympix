import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/firebase_providers.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../portal_aluno/providers/portal_api.dart';
import '../../models/aluno.dart';

Future<void> issuePortalCode(
  BuildContext context,
  WidgetRef ref,
  Aluno aluno,
) async {
  final session = ref.read(authSessionProvider);
  if (session == null) return;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Ativar ou redefinir acesso'),
      content: Text(
        'Gerar um código para ${aluno.nome}? Isso invalida a senha, o código e a sessão anteriores. Entregue o código somente ao aluno após confirmar sua identidade.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Gerar código'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    final token = await ref
        .read(firebaseAuthProvider)
        .currentUser
        ?.getIdToken();
    if (!context.mounted || token == null) return;
    final result = await ref.read(portalApiProvider).request({
      'action': 'issue',
      'tenantId': session.tenantId,
      'alunoId': aluno.id,
      'matricula': aluno.matricula!,
    }, idToken: token);
    if (!context.mounted || ref.read(authSessionProvider)?.uid != session.uid) {
      return;
    }
    final code = result?['code'] as String;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Código do portal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${aluno.nome} • Matrícula ${aluno.matricula}'),
            const SizedBox(height: 16),
            SelectableText(code),
            const SizedBox(height: 16),
            const Text('Uso único. Válido por 15 minutos.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível gerar o código. Verifique a matrícula e tente novamente.',
          ),
        ),
      );
    }
  }
}
