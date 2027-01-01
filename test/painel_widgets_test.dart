import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:gympix/core/theme/app_theme.dart';
import 'package:gympix/features/alunos/models/aluno.dart';
import 'package:gympix/features/alunos/providers/alunos_providers.dart';
import 'package:gympix/features/alunos/repository/alunos_repository.dart';
import 'package:gympix/features/alunos/ui/aluno_form_sheet.dart';
import 'package:gympix/features/alunos/ui/alunos_page.dart';
import 'package:gympix/features/auth/models/auth_session.dart';
import 'package:gympix/features/auth/providers/auth_providers.dart';
import 'package:gympix/features/configuracoes/providers/config_providers.dart';
import 'package:gympix/features/home/ui/home_page.dart';
import 'dashboard_periodo_test.dart' show exemplo;

AuthSession sessao(String id) => AuthSession(
  uid: id,
  email: '',
  displayName: '',
  tenantId: id,
  role: TenantRole.owner,
);

Widget app(
  Widget child, {
  Stream<List<Aluno>>? stream,
  double scale = 1,
  bool dark = false,
  ValueNotifier<String>? tenant,
}) => ProviderScope(
  overrides: [
    authSessionProvider.overrideWithValue(sessao(tenant?.value ?? 'A')),
    historicoPorSessaoProvider.overrideWith(
      (ref, _) => stream ?? Stream.value(<Aluno>[]),
    ),
    pixCodeStreamProvider.overrideWith((ref) => Stream.value('demo')),
    tenantSlugStreamProvider.overrideWith((ref) => Stream.value('demo')),
    defaultMensalidadeStreamProvider.overrideWith((ref) => Stream.value(55)),
    pagamentosAcumuladosBackfillRunnerProvider.overrideWith((ref) => 0),
    matriculasBackfillRunnerProvider.overrideWith((ref) => 0),
    vencimentoHojeNotificationRunnerProvider.overrideWith((ref) => 0),
  ],
  child: MaterialApp(
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    builder: (context, w) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: w!,
    ),
    home: child,
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));
  for (final width in [320.0, 390.0, 1260.0]) {
    for (final dark in [false, true]) {
      testWidgets('painel e formulário a 200% • $width • escuro $dark', (
        t,
      ) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 900);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(app(const HomePage(), scale: 2, dark: dark));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Mês anterior'));
        await t.pumpAndSettle();
        final hoje = find.widgetWithText(TextButton, 'Ir para hoje');
        expect(t.getSize(hoje).height, greaterThanOrEqualTo(48));
        await t.tap(hoje);
        await t.pumpAndSettle();
        expect(find.text('Mês atual'), findsOneWidget);
        await t.drag(find.byType(ListView), const Offset(0, -900));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.pumpWidget(
          app(
            const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: AlunoFormSheet(title: 'Novo aluno'),
              ),
            ),
            scale: 2,
            dark: dark,
          ),
        );
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Adicionar aluno'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }
  testWidgets('erro inicial, recuperação, dados em cache e academia vazia', (
    t,
  ) async {
    final stream = StreamController<List<Aluno>>.broadcast();
    addTearDown(stream.close);
    await t.pumpWidget(app(const HomePage(), stream: stream.stream));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    stream.addError(Exception('offline'));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('Previsto'), findsNothing);
    expect(find.text('Tentar novamente'), findsOneWidget);
    await t.tap(find.text('Tentar novamente'));
    await t.pump();
    stream.add(
      AlunosSnapshot(
        [exemplo(1)],
        cache: true,
        pendente: false,
        confirmadoEm: null,
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('desatualizados'), findsOneWidget);
    stream.add([]);
    await t.pumpAndSettle();
    expect(find.text('Previsto'), findsOneWidget);
    expect(find.textContaining('desatualizados'), findsNothing);
  });

  testWidgets('100 alunos, rolagem, busca e troca de academia', (t) async {
    final tenant = ValueNotifier('A');
    final controller = StreamController<List<Aluno>>.broadcast();
    addTearDown(controller.close);
    await t.pumpWidget(
      ValueListenableBuilder(
        valueListenable: tenant,
        builder: (_, _, _) =>
            app(const AlunosPage(), stream: controller.stream, tenant: tenant),
      ),
    );
    controller.add(List.generate(100, exemplo));
    await t.pumpAndSettle();
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, -1300));
    await t.pumpAndSettle();
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, 1700));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Pagos  '));
    await t.pumpAndSettle();
    expect(find.text('Aluno 0'), findsNothing);
    await t.tap(find.textContaining('Ativos  '));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'Aluno 99');
    await t.pump(const Duration(milliseconds: 350));
    await t.pumpAndSettle();
    expect(find.text('Aluno 99'), findsNWidgets(2));
    expect(find.text('Aluno 98'), findsNothing);
    tenant.value = 'B';
    await t.pump();
    expect(find.text('Aluno 99'), findsNothing);
    controller.add([exemplo(300)]);
    await t.pumpAndSettle();
    expect(find.text('Aluno 99'), findsNothing);
    expect(find.text('Aluno 300'), findsOneWidget);
  });
}
