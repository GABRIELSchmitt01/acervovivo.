import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:acervovivo/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('AcervoVivo apresenta escolha de perfil ao iniciar',
      (tester) async {
    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();

    expect(find.text('AcervoVivo'), findsOneWidget);
    expect(find.textContaining('Sou bibliotec'), findsOneWidget);
    expect(find.text('Sou leitor'), findsOneWidget);
    expect(find.textContaining('Esta escolha'), findsOneWidget);
    expect(find.text('Entrar'), findsNothing);
    expect(find.textContaining('de livros'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('acesso de leitor explica como solicitar cadastro',
      (tester) async {
    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Sou leitor'));
    await tester.tap(find.text('Sou leitor'));
    await tester.pumpAndSettle();

    expect(find.text('Acesso do leitor'), findsOneWidget);
    expect(find.textContaining('O cadastro'), findsOneWidget);
    expect(find.text('Escolher perfil'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login valida e-mail e senha antes de enviar', (tester) async {
    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Sou bibliotec'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Informe um e-mail'), findsOneWidget);
    expect(find.textContaining('Informe sua senha'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cadastro de biblioteca exige aceites desmarcados por padrÃ£o',
      (tester) async {
    await tester.pumpWidget(const AcervoVivoApp());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Cadastrar uma biblioteca'));
    expect(find.text('Cadastrar uma biblioteca'), findsOneWidget);
    await tester.tap(find.ancestor(
      of: find.text('Cadastrar uma biblioteca'),
      matching: find.byType(InkWell),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dados da institui'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('O envio não libera acesso'),
      250,
      scrollable: find
          .byWidgetPredicate((widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down)
          .first,
    );
    final consentCheckboxes = tester.widgetList<CheckboxListTile>(
      find.byType(CheckboxListTile),
    );
    expect(consentCheckboxes, hasLength(2));
    expect(
        consentCheckboxes.every((checkbox) => checkbox.value == false), isTrue);
    expect(tester.takeException(), isNull);
  });
}
