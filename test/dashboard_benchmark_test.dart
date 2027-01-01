import 'package:flutter_test/flutter_test.dart';
import 'package:gympix/features/alunos/models/dashboard_stats.dart';
import 'dashboard_periodo_test.dart' show exemplo;

void main() {
  test(
    'comparação local com 1000 alunos e 24 competências',
    () {
      final data = DateTime(2027, 1, 20);
      final alunos = List.generate(
        1000,
        (i) => exemplo(i, inicio: DateTime(2025, 2)),
      );
      // Caminho anterior. Duas varreduras de histórico mais o pagamento do mês.
      (int, int, int) antes() {
        var aberto = 0, devedores = 0, previsto = 0;
        for (final a in alunos) {
          previsto += (a.pagamentoDoMes(data).valor * 100).round();
          aberto += (a.valorEmAbertoAte(data, referenciaStatus: data) * 100)
              .round();
          if (a.temEmAbertoAte(data, referenciaStatus: data)) devedores++;
        }
        return (aberto, devedores, previsto);
      }

      (int, int, int) depois() {
        final stats = buildDashboardStats(alunos, data, agora: data);
        return (
          (stats.emAbertoAcumulado * 100).round(),
          stats.devedores.length,
          (stats.previstoMes * 100).round(),
        );
      }

      final esperado = antes();
      expect(depois(), esperado);
      final antigos = <int>[], novos = <int>[];
      void medir((int, int, int) Function() fn, List<int> tempos) {
        final watch = Stopwatch()..start();
        final valores = fn();
        watch.stop();
        tempos.add(watch.elapsedMicroseconds);
        expect(valores, esperado);
      }

      for (var i = 0; i < 21; i++) {
        if (i.isEven) {
          medir(antes, antigos);
          medir(depois, novos);
        } else {
          medir(depois, novos);
          medir(antes, antigos);
        }
      }
      antigos.sort();
      novos.sort();
      // ignore: avoid_print
      print(
        'Benchmark em microssegundos. Antes p50=${antigos[10]} p95=${antigos[19]}. Depois p50=${novos[10]} p95=${novos[19]}. Firestore 0 leituras.',
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
    skip: !const bool.fromEnvironment('BENCHMARK'),
  );
}
