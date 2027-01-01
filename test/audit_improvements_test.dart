import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:gympix/features/alunos/models/aluno.dart';
import 'package:gympix/features/alunos/repository/aluno_mapper.dart';
import 'package:gympix/features/relatorios/models/competencia_report.dart';
import 'package:gympix/features/relatorios/services/report_export_service.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  group('AlunoMapper.toPortalFirestore (Zero PII)', () {
    test('omite telefone, observacao e senha em texto puro', () {
      final aluno = Aluno(
        id: 'aluno_99',
        nome: 'Maria Oliveira',
        telefone: '(82) 99999-1234',
        observacao: 'Desconto plano anual confidencial',
        diaVencimento: 15,
        mensalidade: 110,
        criadoEm: DateTime(2026, 2, 1),
        matricula: '0099',
        pagamentos: {
          '2026-02': PagamentoMensal(
            competencia: '2026-02',
            valor: 110,
            status: PagamentoStatus.pago,
            diaVencimento: 15,
            pagoEm: DateTime(2026, 2, 14),
            observacao: 'nota interna',
          ),
        },
      );

      final projection = AlunoMapper.toPortalFirestore(
        aluno,
        tenantId: 'tenant_alagoas',
      );

      expect(projection, isNotNull);
      expect(projection!.containsKey('telefone'), isFalse);
      expect(projection.containsKey('observacao'), isFalse);
      expect(projection.containsKey('senha'), isFalse);
      expect(projection.containsKey('senhaHash'), isFalse);

      final pagamentos = projection['pagamentos'] as Map<String, Object?>;
      final mes = pagamentos['2026-02'] as Map<String, Object?>;
      expect(mes.containsKey('observacao'), isFalse);
    });
  });

  group('ReportExportService CSV', () {
    test('gera CSV com UTF-8 BOM, delimitador ponto-e-virgula e escape', () {
      final service = ReportExportService();
      final alunos = [
        Aluno(
          id: '1',
          nome: 'João; Silva',
          telefone: '(82) 98888-7777',
          observacao: 'Plano "VIP"',
          diaVencimento: 10,
          mensalidade: 95,
          criadoEm: DateTime(2026, 1, 1),
          matricula: '0001',
          pagamentos: const {},
        ),
      ];

      final csvCadastro = service.buildCsvCadastroGeral(alunos);
      expect(csvCadastro.startsWith('\uFEFF'), isTrue);
      expect(csvCadastro, contains('"João; Silva"'));
      expect(csvCadastro, contains('"Plano ""VIP"""'));

      const report = CompetenciaReportData(
        competencia: '2026-12',
        totais: CompetenciaReportTotals(
          totalAlunos: 1,
          pendentes: 0,
          atrasados: 0,
          recebidoMes: 95,
          previstoMes: 95,
          inadimplenciaPercent: 0,
        ),
        alunosSnapshot: [
          CompetenciaReportItem(
            alunoId: '1',
            nome: 'Maria',
            telefone: '82999990000',
            ativoNoFechamento: true,
            diaVencimento: 10,
            valor: 95,
            status: PagamentoStatus.pago,
          ),
        ],
      );
      final csvComp = service.buildCsvCompetencia(report);
      expect(csvComp, contains('2026-12;Maria;82999990000;10;'));
    });
  });
}
