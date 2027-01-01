import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/aluno.dart';
import '../../providers/alunos_providers.dart';
import '../../repository/alunos_repository.dart';

bool semHistorico(AsyncValue<List<Aluno>> dados) {
  final lista = dados.value;
  return dados.isReloading ||
      lista == null ||
      (lista is AlunosSnapshot && lista.cache && lista.isEmpty);
}

class AlunosIndisponiveis extends ConsumerWidget {
  const AlunosIndisponiveis(this.dados, {super.key});
  final AsyncValue<List<Aluno>> dados;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: Center(
        child: dados.isLoading && !dados.hasError
            ? const CircularProgressIndicator()
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Não foi possível confirmar os dados da academia.',
                    ),
                    _Retry(),
                  ],
                ),
              ),
      ),
    ),
  );
}

class AlunosSync extends StatelessWidget {
  const AlunosSync(this.dados, {super.key});
  final AsyncValue<List<Aluno>> dados;
  @override
  Widget build(BuildContext context) {
    final lista = dados.value;
    final meta = lista is AlunosSnapshot ? lista : null;
    final antigo = dados.hasError || meta?.cache == true;
    final hora = meta?.confirmadoEm;
    if (!antigo && !dados.isLoading && meta?.pendente != true && hora == null) {
      return const SizedBox.shrink();
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      children: [
        if (antigo)
          const Text('Dados locais. Os valores podem estar desatualizados.'),
        if (meta?.pendente == true || dados.isLoading)
          const Text('Aguardando sincronização…'),
        if (hora != null)
          Text(
            'Última confirmação em ${DateFormat('dd/MM HH:mm').format(hora)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (antigo) _Retry(),
      ],
    );
  }
}

class _Retry extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton(
    onPressed: () => ref.invalidate(historicoPorSessaoProvider),
    child: const Text('Tentar novamente'),
  );
}
