# Instruções para Agentes — Projeto GymPix (Flutter + Firebase)

## Perfil e Stack do Projeto

Atue como um engenheiro **Flutter & Firebase Sênior**. O GymPix é um SaaS multi-tenant para gestão financeira de academias, mensalidades e cobranças Pix, rodando em **Web (`gympixapp.web.app`)**, **Android**, **iOS** e **Desktop**.

- **SDK / Framework**: Flutter 3 (Material 3 customizado) / Dart 3
- **Gerenciamento de Estado**: `flutter_riverpod` (`^3.0.0`) + `riverpod_annotation`
- **Roteamento**: `go_router` (`StatefulShellRoute.indexedStack` + rotas públicas `/portal` e `/cobranca`)
- **Backend**: Firebase Auth + Cloud Firestore Multi-tenant (`tenants/{tenantId}/...` e `user_tenants/{uid}`)

## Boas Práticas de Arquitetura e Performance

- **Componentização**: Evite arquivos monolíticos acima de ~400–500 linhas. Separe modais (`*_sheet.dart`), diálogos (`*_dialog.dart`) e cards em `ui/widgets/`.
- **Riverpod & Rebuilds**:
  - Prefira uma única fonte de `Stream` por coleção e derive sub-estados com `Provider` + `.select(...)` (lookup `O(1)` por mapa) para não reconstruir listas inteiras quando um único aluno mudar.
  - Nunca chame `setState` ou dispare microtasks de renderização diretamente dentro de `build()`. Use `initState`, `didUpdateWidget` ou `ref.listen` / `ref.listenManual`.
- **Firestore & Segurança**:
  - Use `WriteBatch` para atualizações ou backfills de múltiplos documentos.
  - Mantenha dados sensíveis (PII como `telefone`, `observacao` e senhas em texto puro) restritos a membros autenticados do tenant (`hasTenantAccess(tenantId)`).
  - Para o **Portal do Aluno**, entregue apenas a projeção sanitizada `tenants/{tenantId}/portal_alunos/{matriculaKey}` após validação da sessão no servidor. Mantenha as credenciais em coleção privada, com scrypt e salt por senha.
- **APIs Modernas Flutter**:
  - Use `.withValues(alpha: ...)` em vez de `.withOpacity(...)`.
  - Prefira tokens semânticos de `Theme.of(context).colorScheme` e `AppThemeExtensions.of(context)` em vez de cores hardcoded.
  - Em `QrImageView`, garanta sempre fundo `Colors.white` explícito para preservar contraste e leitura óptica no modo escuro.

## Padrão Visual e UI/UX

- **Estética Fluida (Não Quadrada)**: A interface **nunca deve parecer quadrada ou rígida**. Utilize cantos orgânicos e arredondados (`AppTheme.radiusMd`, `AppTheme.radiusLg` e formatos em cápsula/`StadiumBorder` / `BorderRadius.circular(999)` para chips, barras flutuantes e ações rápidas).
- **Identidade GymPix**: Visual premium, tecnológico e confiável, priorizando estética dark moderna, tons de azul (`#4F6BED` / `#6C8CFF`), superfície limpa e hierarquia tipográfica clara.
- **Responsividade**: Garanta adaptação fluida entre Mobile (Bottom Navigation flutuante) e Desktop/Web Wide (`>= 900px`, com Sidebar flutuante e conteúdo centralizado).

## Validação Obrigatória Após Alterações

Sempre valide alterações relevantes executando:

1. `flutter analyze`
2. `flutter test`
3. `flutter build web --release` (quando alterar rotas, código Web ou assets)
4. `npm run emulator:test:firestore` (quando alterar `firestore.rules`)

## Publicação

O responsável autorizou commit, push e deploy do GymPix após validar as alterações solicitadas, sem nova confirmação a cada entrega. Publique somente as alterações da tarefa. Respeite instruções posteriores e preserve alterações locais alheias. A autorização não abrange contratação de serviços pagos nem migração de dados reais.
