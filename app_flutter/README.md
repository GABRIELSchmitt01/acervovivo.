# AcervoVivo — aplicativo Flutter (primeira etapa)

## Demonstração local sem API

Para visualizar o cadastro de biblioteca e o painel administrativo sem enviar
requisições a qualquer servidor, execute na pasta `app_flutter`:

```powershell
flutter run -d chrome --dart-define=DEMO_MODE=true
```

No modo de demonstração, nenhum endpoint é chamado: solicitações, decisões,
contas e dados de teste existem somente na memória desta execução. Senhas não
são gravadas em preferências nem armazenamento do navegador. Recarregar ou
fechar a página limpa os dados.

Para percorrer o fluxo completo:

1. Abra **Cadastrar uma biblioteca** e envie uma solicitação fictícia. Use um
   e-mail ainda não usado nesta sessão e guarde a senha informada.
2. Volte à tela inicial e abra **Administrador da plataforma (demo local)**.
   Esse é um acesso demonstrativo separado das contas de bibliotecário.
3. No painel, abra a solicitação e escolha **Aprovar** ou **Rejeitar**. Ao
   aprovar, a biblioteca e a conta de bibliotecário são criadas na memória.
4. Saia do painel pelo Perfil, volte à tela inicial, escolha **Sou bibliotecário**
   e entre com o e-mail e a senha do cadastro aprovado.
5. A conta abre a navegação de bibliotecário; as listas locais começam vazias e
   livros, leitores e empréstimos criados durante a sessão ficam isolados nessa
   biblioteca demo.

Acesso administrativo real continua separado: use **Equipe AcervoVivo** com
uma conta de administrador provisionada pelo servidor. O botão de demo existe
somente quando `DEMO_MODE=true`.

Esta pasta contém o primeiro incremento de interface do AcervoVivo em Flutter.

## O que já foi iniciado

- Estrutura de pastas para telas, dados demonstrativos, modelos, tema e widgets.
- Tela inicial baseada no primeiro protótipo do Figma.
- Navegação inferior entre Início, Catálogo, Histórico e Perfil.
- Pesquisa por título ou autor no catálogo.
- Filtros de categoria.
- Visualização demonstrativa dos detalhes de um livro.
- Dois testes de widget preparados para verificar a abertura do app e a navegação até o catálogo.

## O que ainda não está implementado

- Banco de dados e persistência.
- Login e identificação real de perfis.
- Cadastro e edição de livros e usuários.
- Empréstimos, devoluções e histórico real.
- Sincronização entre vários dispositivos.

Os livros presentes em `lib/data/sample_books.dart` são exemplos fictícios para demonstrar a interface. Não representam dados de uma biblioteca real.

## Preparar o projeto no Windows

É necessário ter Flutter SDK instalado e configurado no PATH.

1. Abra o terminal dentro desta pasta (`app_flutter`).
2. Gere os arquivos de plataforma para Windows e Android:

   ```bash
   flutter create --platforms=windows,android .
   ```

3. Baixe e configure as dependências:

   ```bash
   flutter pub get
   ```

4. Confira os dispositivos disponíveis:

   ```bash
   flutter devices
   ```

5. Para executar no Windows (com suporte a desktop habilitado):

   ```bash
   flutter run -d windows
   ```

   Para executar em um emulador Android ou celular conectado, use o identificador exibido por `flutter devices`.

## Próxima etapa técnica

Antes de conectar um banco de dados, será necessário confirmar com o professor e com o cenário de uso se a biblioteca terá um único dispositivo ou vários dispositivos compartilhados. Essa decisão define se o armazenamento local é suficiente ou se será necessário um serviço sincronizado.


## Preparação Android / Google Play

O projeto está sendo preparado para distribuição somente no Android. A pasta `android/` é gerada no computador com o Flutter SDK instalado, usando o script na raiz do repositório:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\preparar-android.ps1
```

O script usa como Application ID sugerido `com.gabrielschmitt.acervovivo`, configura o target API 36, define o rótulo AcervoVivo e protege arquivos locais de assinatura contra inclusão acidental no Git. O Application ID ainda deve ser confirmado antes do registro definitivo na Play Console.

Consulte [docs/publicacao-google-play.md](../docs/publicacao-google-play.md) para ver os passos, limitações, assinatura, testes e requisitos da loja.

A estrutura gerada ainda precisa ser compilada e testada em Android. A interface atual continua usando dados demonstrativos e não representa uma versão funcional pronta para publicação.
