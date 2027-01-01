import 'package:gympix/features/relatorios/services/report_export_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gympix/features/alunos/models/aluno.dart';
import 'package:gympix/features/alunos/models/dashboard_stats.dart';
import 'package:gympix/features/relatorios/models/competencia_report.dart';

Aluno exemplo(int i, {DateTime? inicio}) => Aluno(
  id: '$i',
  nome: 'Aluno $i',
  telefone: '',
  observacao: '',
  diaVencimento: 15,
  mensalidade: 60.17,
  criadoEm: inicio ?? DateTime(2026, 12),
  pagamentos: const {},
);

void main() {
  final hoje = DateTime(2027, 1, 1);
  test(
    'sete dívidas anteriores, nenhuma vencida no mês, valores com centavos',
    () {
      final alunos = List.generate(7, exemplo);
      final stats = buildDashboardStats(alunos, hoje, agora: hoje);
      expect(stats.atrasados, 0);
      expect(stats.pendentes, 7);
      expect(stats.devedores, hasLength(7));
      expect(stats.abertas, hasLength(14));
      expect(stats.previstoMes, 421.19);
      expect(stats.emAbertoAcumulado, 842.38);
      expect(stats.inadimplenciaPercent, 100);
      final dezembro = buildDashboardStats(
        alunos,
        DateTime(2026, 12),
        agora: hoje,
      );
      expect(dezembro.atrasados, 7);
      expect(dezembro.emAbertoAcumulado, 421.19);
    },
  );
  test('pagamento retroativo, aluno no prazo e inativo', () {
    final alunos = [
      exemplo(1).copyWith(
        pagamentos: {
          '2026-12': PagamentoMensal(
            competencia: '2026-12',
            valor: 60.17,
            diaVencimento: 15,
            status: PagamentoStatus.pago,
            pagoEm: hoje,
          ),
        },
      ),
      exemplo(2).copyWith(ativo: false),
      exemplo(3, inicio: hoje),
    ];
    final stats = buildDashboardStats(alunos, hoje, agora: hoje);
    expect(stats.totalAlunos, 2);
    expect(stats.inadimplenciaPercent, 0);
    expect(stats.emAbertoAcumulado, 120.34);
    final dez = DateTime(2026, 12);
    final anterior = buildDashboardStats(alunos, dez, agora: hoje);
    expect(anterior.totalAlunos, 1);
    expect(anterior.recebidoMes, 60.17);
    final relatorio = CompetenciaReportTotals.fromAlunos(alunos, dez);
    final csv = ReportExportService().buildCsvMensal(alunos, referencia: dez);
    expect(csv, contains('Aluno 1'));
    expect(csv, isNot(contains('Aluno 2')));
    expect(csv, isNot(contains('Aluno 3')));
    expect(csv, contains('60,17'));
    expect(relatorio.recebidoMes, anterior.recebidoMes);
    expect(relatorio.inadimplenciaPercent, 0);
  });
}
