import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:gympix/core/constants/app_constants.dart';
import 'package:gympix/core/router/app_router.dart';
import 'package:flutter/material.dart' show TextField;
import 'package:gympix/features/alunos/models/aluno.dart';
import 'package:gympix/features/alunos/providers/alunos_providers.dart';
import 'package:gympix/features/auth/models/auth_access_state.dart';
import 'package:gympix/features/auth/models/auth_session.dart';
import 'package:gympix/features/auth/providers/auth_providers.dart';
import 'package:gympix/features/relatorios/models/competencia_report.dart';
import 'package:gympix/features/relatorios/providers/competencia_report_providers.dart';
import 'package:gympix/main.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  testWidgets('App inicializa com ProviderScope e renderiza Home', (
    WidgetTester tester,
  ) async {
    const session = AuthSession(
      uid: 'uid_teste',
      email: 'owner@gympix.com',
      displayName: 'Owner Teste',
      tenantId: 'tenant_a',
      role: TenantRole.owner,
    );

    const report = CompetenciaReportData(
      competencia: '2026-03',
      totais: CompetenciaReportTotals(
        totalAlunos: 0,
        pendentes: 0,
        atrasados: 0,
        recebidoMes: 0,
        previstoMes: 0,
        inadimplenciaPercent: 0,
      ),
      alunosSnapshot: [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authAccessStateProvider.overrideWith(
            (ref) => Stream.value(const AuthAccessState.authorized(session)),
          ),
          authSessionProvider.overrideWithValue(session),
          historicoPorSessaoProvider.overrideWith(
            (ref, _) => Stream.value(<Aluno>[]),
          ),
          competenciaReportProvider.overrideWith((ref) => report),
        ],
        child: const GymPixApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.textContaining('GymPix'), findsWidgets);
    expect(find.textContaining('Resumo'), findsWidgets);
    Finder logo(String path) => find.byWidgetPredicate((widget) {
      if (widget is! Image) return false;
      final provider = widget.image;
      return (provider is ResizeImage ? provider.imageProvider : provider) ==
          AssetImage(path);
    });
    expect(logo(AppConstants.logoColor), findsOneWidget);

    final first = tester.getCenter(find.text('Início'));
    final second = tester.getCenter(find.text('Alunos'));
    expect(second.dx - first.dx, greaterThan(100));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1260, 780);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('Alunos')).dy,
      greaterThan(tester.getCenter(find.text('Início')).dy),
    );
    expect(find.text('Exportar relatório'), findsOneWidget);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();
    expect(logo(AppConstants.logoDark), findsOneWidget);
    expect(find.text('Alunos com dívida vencida hoje'), findsOneWidget);
    if (AppConstants.portalMaintenance) {
      final router = ProviderScope.containerOf(
        tester.element(find.text('Alunos com dívida vencida hoje')),
        listen: false,
      ).read(appRouterProvider);
      for (final path in ['/portal?tenant=demo', '/portal/painel']) {
        router.go(path);
        await tester.pumpAndSettle();
        expect(find.text('Portal em manutenção'), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
      }
    }
  });
}
