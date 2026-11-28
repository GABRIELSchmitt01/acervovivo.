import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({required this.onLoggedIn, super.key});
  final VoidCallback onLoggedIn;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _loading = false, _showPassword = false, _creatingAccount = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      if (_creatingAccount) {
        await ApiClient.instance.registerReader(
          name: _name.text,
          email: _email.text,
          password: _password.text,
        );
      }
      await ApiClient.instance.login(_email.text, _password.text);
      if (mounted) widget.onLoggedIn();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Recuperar acesso'),
        content: const Text(
          'Por segurança, a recuperação é feita pelo bibliotecário. '
          'Peça à equipe da biblioteca para redefinir sua senha. '
          'Após receber uma senha temporária, entre e altere-a em Meu perfil.',
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Entendi'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.canvas,
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Form(
        key: _formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height: 68, alignment: Alignment.center, decoration: BoxDecoration(color: AppColors.forest, borderRadius: BorderRadius.circular(22)), child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 36)),
          const SizedBox(height: 22),
          Text('AcervoVivo', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: AppColors.deep, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(_creatingAccount ? 'Crie sua conta de leitor' : 'Entre para acessar sua biblioteca', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.secondaryText)),
          const SizedBox(height: 28),
          if (_creatingAccount) ...[
            TextFormField(controller: _name, textCapitalization: TextCapitalization.words, autofillHints: const [AutofillHints.name], decoration: const InputDecoration(labelText: 'Nome completo', prefixIcon: Icon(Icons.person_outline)), validator: (v) => v == null || v.trim().length < 2 ? 'Informe seu nome completo.' : null),
            const SizedBox(height: 14),
          ],
          TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'E-mail', prefixIcon: Icon(Icons.email_outlined)), validator: (v) => v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+).hasMatch(v.trim()) ? 'Informe um e-mail válido.' : null),
          const SizedBox(height: 14),
          TextFormField(controller: _password, obscureText: !_showPassword, autofillHints: _creatingAccount ? const [AutofillHints.newPassword] : const [AutofillHints.password], decoration: InputDecoration(labelText: _creatingAccount ? 'Senha (mínimo 10 caracteres)' : 'Senha', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(onPressed: () => setState(() => _showPassword = !_showPassword), icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility))), validator: (v) => v == null || v.isEmpty ? 'Informe sua senha.' : _creatingAccount && v.length < 10 ? 'Use pelo menos 10 caracteres.' : null, onFieldSubmitted: (_) { if (!_creatingAccount) _submit(); }),
          if (_creatingAccount) ...[
            const SizedBox(height: 14),
            TextFormField(controller: _confirmPassword, obscureText: !_showPassword, decoration: const InputDecoration(labelText: 'Confirmar senha', prefixIcon: Icon(Icons.lock_outline)), validator: (v) => v != _password.text ? 'As senhas não coincidem.' : null),
          ] else
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _loading ? null : _forgotPassword, child: const Text('Esqueci minha senha'))),
          if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center)],
          const SizedBox(height: 18),
          FilledButton(onPressed: _loading ? null : _submit, style: FilledButton.styleFrom(backgroundColor: AppColors.forest, padding: const EdgeInsets.symmetric(vertical: 16)), child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(_creatingAccount ? 'Criar conta' : 'Entrar')),
          const SizedBox(height: 8),
          TextButton(onPressed: _loading ? null : () => setState(() { _creatingAccount = !_creatingAccount; _error = null; }), child: Text(_creatingAccount ? 'Já tenho uma conta • Entrar' : 'Não tem conta? Criar conta de leitor')),
          const SizedBox(height: 10),
          Text(_creatingAccount ? 'O cadastro cria uma conta de leitor. O acesso de bibliotecário é autorizado pela biblioteca.' : 'O cadastro de leitor é gratuito. O acesso de bibliotecário é fornecido pela biblioteca.', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.secondaryText, fontSize: 12, height: 1.5)),
        ]),
      )),
    ))),
  );
}
).hasMatch(v.trim()) ? 'Informe um e-mail válido.' : null),
          const SizedBox(height: 14),
          TextFormField(controller: _password, obscureText: !_showPassword, autofillHints: _creatingAccount ? const [AutofillHints.newPassword] : const [AutofillHints.password], decoration: InputDecoration(labelText: _creatingAccount ? 'Senha (mínimo 10 caracteres)' : 'Senha', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(onPressed: () => setState(() => _showPassword = !_showPassword), icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility))), validator: (v) => v == null || v.isEmpty ? 'Informe sua senha.' : _creatingAccount && v.length < 10 ? 'Use pelo menos 10 caracteres.' : null, onFieldSubmitted: (_) { if (!_creatingAccount) _submit(); }),
          if (_creatingAccount) ...[
            const SizedBox(height: 14),
            TextFormField(controller: _confirmPassword, obscureText: !_showPassword, decoration: const InputDecoration(labelText: 'Confirmar senha', prefixIcon: Icon(Icons.lock_outline)), validator: (v) => v != _password.text ? 'As senhas não coincidem.' : null),
          ] else
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _loading ? null : _forgotPassword, child: const Text('Esqueci minha senha'))),
          if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center)],
          const SizedBox(height: 18),
          FilledButton(onPressed: _loading ? null : _submit, style: FilledButton.styleFrom(backgroundColor: AppColors.forest, padding: const EdgeInsets.symmetric(vertical: 16)), child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(_creatingAccount ? 'Criar conta' : 'Entrar')),
          const SizedBox(height: 8),
          TextButton(onPressed: _loading ? null : () => setState(() { _creatingAccount = !_creatingAccount; _error = null; }), child: Text(_creatingAccount ? 'Já tenho uma conta • Entrar' : 'Não tem conta? Criar conta de leitor')),
          const SizedBox(height: 10),
          Text(_creatingAccount ? 'O cadastro cria uma conta de leitor. O acesso de bibliotecário é autorizado pela biblioteca.' : 'O cadastro de leitor é gratuito. O acesso de bibliotecário é fornecido pela biblioteca.', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.secondaryText, fontSize: 12, height: 1.5)),
        ]),
      )),
    ))),
  );
}
