import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../alunos/models/dashboard_stats.dart';

Future<void> mostrarParcelas(
  BuildContext context,
  String titulo,
  DateTime competencia,
  Iterable<Parcela> parcelas,
) {
  final rows = parcelas.toList();
  final total = rows.fold<int>(
    0,
    (s, r) => s + (r.pagamento.valor * 100).round(),
  );
  final money = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: r'R$',
    decimalDigits: 2,
  );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: .8,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: rows.length + 1,
        itemBuilder: (ctx, i) {
          if (i == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$titulo • ${DateFormat('MM/yyyy').format(competencia)}',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                    ),
                    const CloseButton(),
                  ],
                ),
                Text('${rows.length} parcelas • ${money.format(total / 100)}'),
                const Divider(),
              ],
            );
          }
          final row = rows[i - 1], p = row.pagamento;
          final parts = p.competencia.split('-');
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.aluno.nome,
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                Text(
                  '${parts.last}/${parts.first} • ${p.statusLabel} • ${money.format(p.valor)}',
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
