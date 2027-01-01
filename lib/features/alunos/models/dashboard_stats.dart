import 'aluno.dart';

typedef Parcela = ({Aluno aluno, PagamentoMensal pagamento});

class DashboardStats {
  const DashboardStats({
    required this.totalAlunos,
    this.mensais = const [],
    this.abertas = const [],
    this.devedores = const [],
    required this.pendentes,
    required this.atrasados,
    required this.recebidoMes,
    required this.previstoMes,
    required this.emAbertoAcumulado,
    required this.inadimplenciaPercent,
  });

  final List<Parcela> mensais, abertas;
  final List<Aluno> devedores;
  final int totalAlunos;
  final int pendentes;
  final int atrasados;
  final double recebidoMes;
  final double previstoMes;
  final double emAbertoAcumulado;
  final double inadimplenciaPercent;
}

DashboardStats buildDashboardStats(
  Iterable<Aluno> alunos,
  DateTime referencia, {
  DateTime? agora,
}) {
  final status = Aluno.referenciaStatusDaCompetencia(referencia, agora: agora);
  final mensais = <Parcela>[], abertas = <Parcela>[];
  final calendario = <String, DateTime>{};
  final devedores = <Aluno>[];
  var pendentes = 0, atrasados = 0, previsto = 0, recebido = 0, aberto = 0;
  for (final aluno in alunos) {
    if (!aluno.ativo) continue;
    final pagamentos = aluno.pagamentosAte(
      referencia,
      referenciaStatus: status,
      calendario: calendario,
    );
    if (pagamentos.isEmpty) continue;
    final atual = pagamentos.last;
    mensais.add((aluno: aluno, pagamento: atual));
    previsto += (atual.valor * 100).round();
    if (atual.pago) {
      recebido += (atual.valor * 100).round();
    } else if (atual.status == PagamentoStatus.atrasado) {
      atrasados++;
    } else {
      pendentes++;
    }
    var vencido = false;
    for (final p in pagamentos) {
      if (p.pago) continue;
      abertas.add((aluno: aluno, pagamento: p));
      aberto += (p.valor * 100).round();
      if (p.status == PagamentoStatus.atrasado) vencido = true;
    }
    if (vencido) devedores.add(aluno);
  }
  return DashboardStats(
    totalAlunos: mensais.length,
    pendentes: pendentes,
    atrasados: atrasados,
    recebidoMes: recebido / 100,
    previstoMes: previsto / 100,
    emAbertoAcumulado: aberto / 100,
    inadimplenciaPercent: mensais.isEmpty
        ? 0
        : devedores.length * 100 / mensais.length,
    mensais: mensais,
    abertas: abertas,
    devedores: devedores,
  );
}

List<Aluno> proximosVencimentos(DashboardStats hoje, DateTime agora) {
  final vencidos = hoje.devedores.map((a) => a.id).toSet();
  final inicio = DateTime(agora.year, agora.month, agora.day);
  final limite = DateTime(agora.year, agora.month, agora.day + 7);
  final proximos = <Aluno>[];
  for (final row in hoje.mensais) {
    final aluno = row.aluno;
    if (vencidos.contains(aluno.id)) continue;
    for (final mes in [inicio, if (inicio.month != limite.month) limite]) {
      final p = mes == inicio
          ? row.pagamento
          : aluno.pagamentoDaCompetencia(
              Aluno.competenciaAtual(mes),
              referenciaStatus: inicio,
            );
      final dia = Aluno.dataVencimento(p.diaVencimento, mes);
      if (!p.pago && !dia.isBefore(inicio) && !dia.isAfter(limite)) {
        proximos.add(aluno);
        break;
      }
    }
  }
  return proximos;
}
