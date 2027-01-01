import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:gympix/features/portal_aluno/providers/portal_api.dart';
import 'package:gympix/features/portal_aluno/providers/portal_auth_provider.dart';
import 'package:gympix/core/utils/portal_session_storage/portal_session_storage.dart';

void main() {
  tearDown(clearPortalSession);
  test(
    'login, restauração e saída usam sessão validada pelo servidor',
    () async {
      final actions = <String>[];
      final client = MockClient((req) async {
        final body = jsonDecode(req.body);
        actions.add(body['action']);
        if (body['action'] == 'restore' || body['action'] == 'logout') {
          expect(body['token'], 'token');
          expect(body.containsKey('senha'), false);
        }
        if (body['senha'] == 'bad') return Response('', 401);
        return Response(
          jsonEncode({
            'token': 'token',
            'pixCode': 'teste@example.com',
            'expiresAt': DateTime.now().millisecondsSinceEpoch + 3600000,
            'aluno': {
              'matricula': '01',
              'tenantId': 'gym',
              'alunoId': '1',
              'nome': 'Aluno',
              'mensalidade': 60.17,
            },
          }),
          200,
        );
      });
      ProviderContainer container() {
        final c = ProviderContainer(
          overrides: [portalApiProvider.overrideWithValue(PortalApi(client))],
        );
        addTearDown(c.dispose);
        c.listen(portalAuthProvider, (_, _) {});
        return c;
      }

      final c = container();
      final notifier = c.read(portalAuthProvider.notifier);
      expect(await notifier.login('01', 'bad', 'gym'), false);
      expect(c.read(portalAuthProvider).aluno, isNull);
      expect(
        await notifier.login('01', 'teste-portal', 'gym', code: 'code'),
        true,
      );
      final pix = await c.read(portalPixPayloadProvider.future);
      expect(pix, contains('teste@example.com'));
      expect(pix, contains('60.17'));
      final restored = container();
      await Future<void>.delayed(Duration.zero);
      expect(restored.read(portalAuthProvider).aluno?.id, '1');
      restored.read(portalAuthProvider.notifier).logout();
      await Future<void>.delayed(Duration.zero);
      expect(loadPortalSession(), isNull);
      expect(actions, ['login', 'activate', 'restore', 'logout']);
    },
  );
}
