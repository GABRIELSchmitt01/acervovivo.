// Validações compartilhadas entre as telas de acesso e de bibliotecário.
// Mantêm as mensagens consistentes e evitam duplicação de regras simples
// que são validadas antes de chamar a API.

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

bool isValidEmail(String value) => _emailPattern.hasMatch(value.trim());

String? validateEmail(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty || !isValidEmail(text)) {
    return 'Informe um e-mail válido.';
  }
  return null;
}

String? validatePassword(
  String? value, {
  String emptyMessage = 'Informe sua senha.',
}) {
  if (value == null || value.isEmpty) return emptyMessage;
  if (value.length < 10) return 'Use pelo menos 10 caracteres.';
  return null;
}

String? validateRequired(
  String? value, {
  String message = 'Campo obrigatório.',
}) {
  if (value == null || value.trim().isEmpty) return message;
  return null;
}

String? validatePasswordConfirmation(String? value, String password) {
  if (value == null || value.isEmpty) return 'Confirme a senha.';
  if (value != password) return 'As senhas não coincidem.';
  return null;
}

String? validateInteger(
  String? value, {
  bool required = false,
  String message = 'Informe um número válido.',
}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return required ? message : null;
  return int.tryParse(text) == null ? message : null;
}

/// Valida a data no formato aceito pelo backend (`AAAA-MM-DD`).
String? validateDueDate(String? value) {
  final text = value?.trim() ?? '';
  if (!_datePattern.hasMatch(text)) {
    return 'Informe uma data válida (AAAA-MM-DD).';
  }
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return 'Informe uma data válida (AAAA-MM-DD).';

  final now = DateTime.now();
  final date = DateTime(parsed.year, parsed.month, parsed.day);
  final today = DateTime(now.year, now.month, now.day);
  if (date.isBefore(today)) return 'A data não pode ser anterior a hoje.';
  return null;
}
