import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:acervovivo/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('AcervoVivo exige login ao iniciar', (tester) async {
    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();

    expect(find.text('AcervoVivo'), findsOneWidget);
    expect(find.text('Entre para acessar sua biblioteca'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Catálogo de livros'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login valida e-mail e senha antes de enviar', (tester) async {
    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('Informe um e-mail válido.'), findsOneWidget);
    expect(find.text('Informe sua senha.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login explica como solicitar cadastro e recuperar acesso',
      (tester) async {
    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();

    expect(find.text('Solicitar cadastro'), findsOneWidget);
    expect(find.text('Esqueci minha senha'), findsOneWidget);

    await tester.tap(find.text('Solicitar cadastro'));
    await tester.pumpAndSettle();
    expect(find.text('Solicitar cadastro'), findsNWidgets(2));
    expect(
      find.textContaining('O cadastro de leitores é feito pelo bibliotecário'),
      findsOneWidget,
    );
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Esqueci minha senha'));
    await tester.pumpAndSettle();
    expect(find.text('Recuperação de acesso'), findsOneWidget);
    expect(
      find.textContaining('redefinição automática de senha'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
