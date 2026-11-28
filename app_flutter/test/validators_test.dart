import 'package:flutter_test/flutter_test.dart';
import 'package:acervovivo/data/validators.dart';

void main() {
  group('validateEmail', () {
    test('rejeita vazio, sem @ e sem domínio', () {
      expect(validateEmail(null), 'Informe um e-mail válido.');
      expect(validateEmail(''), 'Informe um e-mail válido.');
      expect(validateEmail('usuario'), 'Informe um e-mail válido.');
      expect(validateEmail('usuario@'), 'Informe um e-mail válido.');
    });

    test('aceita e-mail válido com espaços ao redor', () {
      expect(validateEmail('  leitor@exemplo.com  '), isNull);
      expect(isValidEmail('leitor@exemplo.com'), isTrue);
    });
  });

  group('validatePassword', () {
    test('exige senha e tamanho mínimo de 10 caracteres', () {
      expect(validatePassword(''), 'Informe sua senha.');
      expect(validatePassword('curta'), 'Use pelo menos 10 caracteres.');
      expect(validatePassword('Teste-1234'), isNull);
    });
  });

  group('validatePasswordConfirmation', () {
    test('confere a confirmação com a senha informada', () {
      expect(validatePasswordConfirmation('', 'Teste-1234'),
          'Confirme a senha.');
      expect(validatePasswordConfirmation('Teste-4321', 'Teste-1234'),
          'As senhas não coincidem.');
      expect(validatePasswordConfirmation('Teste-1234', 'Teste-1234'), isNull);
    });
  });

  group('validateDueDate', () {
    test('exige formato AAAA-MM-DD e data não anterior a hoje', () {
      final today = DateTime.now();
      final future = DateTime(today.year, today.month, today.day + 7)
          .toIso8601String()
          .substring(0, 10);
      final past = DateTime(today.year, today.month, today.day - 1)
          .toIso8601String()
          .substring(0, 10);

      expect(validateDueDate('14/12/2026'),
          'Informe uma data válida (AAAA-MM-DD).');
      expect(validateDueDate(past), 'A data não pode ser anterior a hoje.');
      expect(validateDueDate(future), isNull);
    });
  });
}
