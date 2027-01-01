import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:gympix/core/utils/password_hasher.dart';
import 'package:gympix/features/alunos/models/aluno.dart';
import 'package:gympix/features/alunos/repository/aluno_mapper.dart';
import 'package:gympix/features/relatorios/models/competencia_report.dart';
import 'package:gympix/features/relatorios/services/report_export_service.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  group('PasswordHasher', () {
    test('gera hash SHA-256 com salt por tenant e matricula', () {
      final h1 = PasswordHasher.hashPortalPassword(
        tenantId: 'academia_a',
        matricula: '0001',
        senha: '1234',
      );
      final h2 = PasswordHasher.hashPortalPassword(
        tenantId: 'academia_b',
        matricula: '0001',
        senha: '1234',
      );

      expect(PasswordHasher.isHashed(h1), isTrue);
      expect(h1, isNot(equals(h2)));
    });

    test('verifica storedHash corretamente e aceita fallback legado', () {
      final hash = PasswordHasher.hashPortalPassword(
        tenantId: 'tenant_1',
        matricula: '0042',
        senha: 'minha-senha',
      );

      expect(
        PasswordHasher.verifyPortalPassword(
          tenantId: 'tenant_1',
          matricula: '0042',
          candidateSenha: 'minha-senha',
          storedHash: hash,
        ),
        isTrue,
      );

      expect(
        PasswordHasher.verifyPortalPassword(
          tenantId: 'tenant_1',
          matricula: '0042',
          candidateSenha: 'errada',
          storedHash: hash,
        ),
        isFalse,
      );

      // Fallback legado texto puro
      expect(
        PasswordHasher.verifyPortalPassword(
          tenantId: 'tenant_1',
          matricula: '0042',
          candidateSenha: 'legado123',
          legacyPlainSenha: 'legado123',
        ),
        isTrue,
      );
    });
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
        senha: 'segredo-texto-puro',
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
      expect(projection['senhaHash'], startsWith('sha256\$'));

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
