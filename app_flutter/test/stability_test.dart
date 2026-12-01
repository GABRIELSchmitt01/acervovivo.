import 'dart:async';
import 'dart:convert';

import 'package:acervovivo/data/api_client.dart';
import 'package:acervovivo/main.dart';
import 'package:acervovivo/screens/library_registration_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    if (ApiClient.demoMode) {
      ApiClient.instance.resetDemoDataForTesting();
    }
  });

  group('API real com cliente HTTP isolado', () {
    test('login, logout e novo login nÃ£o deixam sessÃ£o obsoleta', () async {
      if (ApiClient.demoMode) return;
      final api = ApiClient.withHttpClient(MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return _loginResponse(body['email'] as String);
      }));

      await api.login('biblioteca@example.test', 'senha-segura');
      expect(api.isLoggedIn, isTrue);
      expect(api.user?['role'], 'librarian');

      await api.clearSession();
      expect(api.isLoggedIn, isFalse);
      expect(api.user, isNull);

      await api.login('biblioteca@example.test', 'senha-segura');
      expect(api.isLoggedIn, isTrue);
      await api.clearSession();
    }, skip: ApiClient.demoMode);

    test('admin e bibliotecÃ¡rio mantÃªm papÃ©is separados apÃ³s troca',
        () async {
      if (ApiClient.demoMode) return;
      final api = ApiClient.withHttpClient(MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final role = body['email'] == 'admin@example.test'
            ? 'platform_admin'
            : 'librarian';
        return http.Response(
          jsonEncode({
            'access_token': 'test-token',
            'user': {
              'id': role == 'platform_admin' ? 10 : 20,
              'name': 'Teste',
              'email': body['email'],
              'role': role,
              'active': true,
              'library_id': role == 'librarian' ? 5 : null,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }));

      await api.login('admin@example.test', 'senha');
      expect(api.isPlatformAdmin, isTrue);
      expect(api.isLibrarian, isFalse);
      await api.clearSession();
      await api.login('biblioteca@example.test', 'senha');
      expect(api.isLibrarian, isTrue);
      expect(api.isPlatformAdmin, isFalse);
      await api.clearSession();
    }, skip: ApiClient.demoMode);

    test('erros HTTP sÃ£o devolvidos ao chamador sem criar sessÃ£o', () async {
      if (ApiClient.demoMode) return;
      final api = ApiClient.withHttpClient(MockClient((_) async =>
          http.Response('{"detail":"Credenciais invÃ¡lidas"}', 401)));

      await expectLater(
        api.login('invalid@example.test', 'senha'),
        throwsA(isA<Exception>()),
      );
      expect(api.isLoggedIn, isFalse);
    }, skip: ApiClient.demoMode);

    test('requisiÃ§Ã£o lenta termina pelo timeout configurado', () async {
      if (ApiClient.demoMode) return;
      final api = ApiClient.withHttpClient(
        MockClient((_) async {
          await Future<void>.delayed(const Duration(seconds: 1));
          return _loginResponse('slow@example.test');
        }),
        requestTimeout: const Duration(milliseconds: 30),
      );

      await expectLater(
        api.login('slow@example.test', 'senha'),
        throwsA(isA<TimeoutException>()),
      );
      expect(api.isLoggedIn, isFalse);
    }, skip: ApiClient.demoMode);
  });

  test('demo aprova cadastro, permite login e nunca envia HTTP', () async {
    if (!ApiClient.demoMode) return;
    var networkCalls = 0;
    final api = ApiClient.withHttpClient(MockClient((_) async {
      networkCalls++;
      return http.Response('{}', 200);
    }));

    await api.submitLibraryRequest(_demoRequest());
    await expectLater(
      api.login('responsavel@example.test', 'senha-demo-segura'),
      throwsA(isA<Exception>()),
    );
    api.enterDemoAdmin();
    final rows = await api.get('/admin/library-requests') as List;
    expect(rows, hasLength(1));
    expect(rows.single.containsKey('_password'), isFalse);
    expect(rows.single.toString().contains('senha-demo-segura'), isFalse);
    await api.post('/admin/library-requests/1/approve');

    await api.clearSession();
    await api.login('responsavel@example.test', 'senha-demo-segura');
    expect(api.isLibrarian, isTrue);
    expect(api.isPlatformAdmin, isFalse);
    await expectLater(
      api.get('/admin/library-requests'),
      throwsA(isA<Exception>()),
    );
    await api.clearSession();
    expect(networkCalls, 0);
  }, skip: !ApiClient.demoMode);

  test('demo leitor cadastrado entra com senha e rejeita senha incorreta',
      () async {
    if (!ApiClient.demoMode) return;
    final api = ApiClient.instance;
    await api.submitLibraryRequest(_demoRequest());
    api.enterDemoAdmin();
    await api.post('/admin/library-requests/1/approve');
    await api.clearSession();
    await api.login('responsavel@example.test', 'senha-demo-segura');

    const readerEmail = 'leitor@example.test';
    const readerPassword = 'senha-leitor-segura';
    final created = await api.post('/users', body: {
      'name': 'Leitor de teste',
      'email': readerEmail,
      'password': readerPassword,
      'role': 'reader',
    }) as Map<String, dynamic>;
    expect(created['role'], 'reader');
    expect(created['library_id'], api.user?['library_id']);
    expect(created.containsKey('password'), isFalse);
    expect(created.containsKey('_password'), isFalse);

    final listedReaders = await api.get('/users') as List;
    expect(listedReaders.single['email'], readerEmail);
    expect(listedReaders.toString().contains(readerPassword), isFalse);

    await api.clearSession();
    await expectLater(
      api.login(readerEmail, 'senha-incorreta'),
      throwsA(isA<Exception>()),
    );
    expect(api.isLoggedIn, isFalse);
    await api.login(readerEmail, readerPassword);
    expect(api.user?['role'], 'reader');
    expect(api.user?['library_id'], created['library_id']);
    await api.clearSession();
  }, skip: !ApiClient.demoMode);

  test('demo mantem disponibilidade, emprestimos e historico consistentes',
      () async {
    if (!ApiClient.demoMode) return;
    final api = ApiClient.instance;
    await api.submitLibraryRequest(_demoRequest());
    api.enterDemoAdmin();
    await api.post('/admin/library-requests/1/approve');
    await api.clearSession();
    await api.login('responsavel@example.test', 'senha-demo-segura');

    final reader = await api.post('/users', body: {
      'name': 'Leitor de estoque',
      'email': 'leitor-estoque@example.test',
      'password': 'senha-leitor-segura',
      'role': 'reader',
    }) as Map<String, dynamic>;
    final book = await api.post('/books', body: {
      'title': 'Livro de estoque',
      'author': 'Autor de teste',
      'total_copies': 1,
    }) as Map<String, dynamic>;

    final listedBooks = await api.get('/books') as List;
    expect(listedBooks.single['available_copies'], 1);
    expect(
      (await api.get('/books/${book['id']}'))['available_copies'],
      1,
    );

    final dueDate = DateTime.now()
        .add(const Duration(days: 7))
        .toIso8601String()
        .substring(0, 10);
    final loan = await api.post('/loans', body: {
      'book_id': book['id'],
      'user_id': reader['id'],
      'due_date': dueDate,
    }) as Map<String, dynamic>;
    expect(loan['book_title'], 'Livro de estoque');
    expect(loan['user_name'], 'Leitor de estoque');
    expect((await api.get('/books') as List).single['available_copies'], 0);

    await expectLater(
      api.post('/loans', body: {
        'book_id': book['id'],
        'user_id': reader['id'],
        'due_date': dueDate,
      }),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      api.post('/loans', body: {
        'book_id': book['id'],
        'user_id': -1,
        'due_date': dueDate,
      }),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      api.post('/loans', body: {
        'book_id': book['id'],
        'user_id': reader['id'],
        'due_date': '2000-01-01',
      }),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      api.put('/books/${book['id']}', body: {
        'title': book['title'],
        'author': book['author'],
        'total_copies': 0,
      }),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      api.delete('/books/${book['id']}'),
      throwsA(isA<Exception>()),
    );

    await api.post('/loans/${loan['id']}/return');
    expect((await api.get('/books') as List).single['available_copies'], 1);
    final history = await api.get('/loans') as List;
    expect(history, hasLength(1));
    expect(history.single['returned_at'], isNotNull);
    await expectLater(
      api.post('/loans/${loan['id']}/return'),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      api.delete('/books/${book['id']}'),
      throwsA(isA<Exception>()),
    );
    await api.clearSession();
  }, skip: !ApiClient.demoMode);

  testWidgets(
      'fluxo real no app demo: bibliotecario cadastra, sai e leitor entra',
      (tester) async {
    if (!ApiClient.demoMode) return;
    final api = ApiClient.instance;
    await api.submitLibraryRequest(_demoRequest());
    api.enterDemoAdmin();
    await api.post('/admin/library-requests/1/approve');
    await api.clearSession();

    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Sou bibliotec'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextFormField).at(0), 'responsavel@example.test');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'senha-demo-segura');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(api.isLibrarian, isTrue);
    expect(api.user?['library_id'], isNotNull);

    await tester.tap(find.text('Biblioteca'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leitores').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Novo leitor'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextFormField).at(0), 'Leitor de ponta a ponta');
    await tester.enterText(
        find.byType(TextFormField).at(1), ' Leitor@Example.Test ');
    await tester.enterText(
        find.byType(TextFormField).at(2), 'senha-leitor-segura');
    await tester.tap(find.text('Cadastrar'));
    await tester.pumpAndSettle();
    expect(find.text('Leitor de ponta a ponta'), findsOneWidget);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair da conta'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sair'));
    await tester.pumpAndSettle();
    expect(api.isLoggedIn, isFalse);

    final readerAccessOption = find.text('Sou leitor');
    await tester.ensureVisible(readerAccessOption);
    await tester.tap(readerAccessOption);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextFormField).at(0), 'leitor@example.test');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'senha-leitor-segura');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(api.isLoggedIn, isTrue);
    expect(api.user?['role'], 'reader');
    expect(api.user?['library_id'], isNotNull);
    expect(find.text('Acesso do leitor'), findsNothing);
    expect(
        find.text(
            'E-mail ou senha incorretos, ou a solicitação ainda não foi aprovada.'),
        findsNothing);
    expect(tester.takeException(), isNull);
  }, skip: !ApiClient.demoMode);

  testWidgets('troca perfil, navega e logout retorna Ã  tela de acesso',
      (tester) async {
    if (!ApiClient.demoMode) return;
    final api = ApiClient.instance;
    await api.submitLibraryRequest(_demoRequest());
    api.enterDemoAdmin();
    await api.post('/admin/library-requests/1/approve');
    await api.clearSession();

    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Administrador da plataforma (demo local)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AcervoVivo'), findsOneWidget);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair da conta'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sair'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sou bibliotec'), findsOneWidget);

    await tester.tap(find.textContaining('Sou bibliotec'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextFormField).at(0), 'responsavel@example.test');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'senha-demo-segura');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Biblioteca'));
    await tester.pumpAndSettle();
    expect(find.text('Painel do bibliotecário'), findsOneWidget);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair da conta'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Administrador da plataforma (demo local)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AcervoVivo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: !ApiClient.demoMode);

  testWidgets('admin sai do painel e acessa cadastro publico', (tester) async {
    if (!ApiClient.demoMode) return;
    final api = ApiClient.instance;
    await api.submitLibraryRequest(_demoRequest());
    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Administrador da plataforma (demo local)'));
    await tester.pumpAndSettle();

    expect(
      find.ancestor(
        of: find.text('Sair do painel'),
        matching: find.byType(AppBar),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Sair do painel').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sair da'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sair do painel'));
    await tester.pumpAndSettle();

    final registerOption = find.text('Cadastrar uma biblioteca');
    await tester.ensureVisible(registerOption);
    expect(registerOption, findsOneWidget);
    await tester.tap(registerOption);
    await tester.pumpAndSettle();
    expect(find.byType(LibraryRegistrationScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: !ApiClient.demoMode);
}

http.Response _loginResponse(String email) => http.Response(
      jsonEncode({
        'access_token': 'test-token',
        'user': {
          'id': 22,
          'name': 'BibliotecÃ¡rio de teste',
          'email': email,
          'role': 'librarian',
          'active': true,
          'library_id': 5,
        },
      }),
      200,
      headers: {'content-type': 'application/json'},
    );

Map<String, dynamic> _demoRequest() => {
      'institution_name': 'Biblioteca de teste',
      'institution_type': 'Publica',
      'institution_phone': '000000000',
      'address': 'Rua de teste',
      'city': 'Cidade',
      'state': 'UF',
      'country': 'Brasil',
      'applicant_name': 'ResponsÃ¡vel de teste',
      'applicant_email': 'responsavel@example.test',
      'password': 'senha-demo-segura',
      'password_confirmation': 'senha-demo-segura',
      'terms_accepted': true,
      'privacy_acknowledged': true,
    };
