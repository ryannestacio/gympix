import 'package:flutter_test/flutter_test.dart';
import 'package:gympix/features/alunos/repository/aluno_mapper.dart';

void main() {
  test(
    'dados legados não propagam credenciais ao criar, editar ou projetar',
    () {
      final aluno = AlunoMapper.fromData({
        'matricula': '01',
        'senha': 'antiga',
        'senhaHash': 'legado',
        'telefone': 'privado',
      }, id: 'id');
      for (final map in [
        AlunoMapper.toFirestoreCreate(aluno),
        AlunoMapper.toFirestoreUpdate(aluno),
        AlunoMapper.toPortalFirestore(aluno, tenantId: 'gym')!,
      ]) {
        expect(map.containsKey('senha'), isFalse);
        expect(map.containsKey('senhaHash'), isFalse);
      }
    },
  );
}
