import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../theme/app_theme.dart';

class LibraryRegistrationScreen extends StatefulWidget {
  const LibraryRegistrationScreen({super.key});

  @override
  State<LibraryRegistrationScreen> createState() =>
      _LibraryRegistrationScreenState();
}

class _LibraryRegistrationScreenState extends State<LibraryRegistrationScreen> {
  final _form = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{
    for (final key in [
      'institution_name',
      'institution_type',
      'institution_email',
      'institution_phone',
      'address',
      'city',
      'state',
      'postal_code',
      'country',
      'website',
      'justification',
      'applicant_name',
      'applicant_email',
      'password',
      'password_confirmation',
    ])
      key: TextEditingController(),
  };
  bool _terms = false;
  bool _privacy = false;
  bool _loading = false;
  String? _error;
  String? _statusMessage;
  Map<String, dynamic>? _status;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    try {
      final value = await ApiClient.instance.libraryRequestStatus();
      if (mounted) setState(() => _status = value);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _statusMessage = 'Não foi possível consultar a solicitação agora.');
      }
    }
  }

  Future<void> _submit() async {
    if (_loading) return;
    if (!_form.currentState!.validate()) return;
    if (_fields['password']!.text.length < 10) {
      setState(() => _error = 'A senha deve ter pelo menos 10 caracteres.');
      return;
    }
    if (_fields['password']!.text != _fields['password_confirmation']!.text) {
      setState(() => _error = 'As senhas não coincidem.');
      return;
    }
    if (!_terms || !_privacy) {
      setState(() => _error =
          'Aceite os Termos de Uso e confirme a ciência da Política de Privacidade.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = <String, dynamic>{};
      for (final entry in _fields.entries) {
        final raw = entry.value.text;
        final value =
            entry.key == 'password' || entry.key == 'password_confirmation'
                ? raw
                : raw.trim();
        data[entry.key] = value.isEmpty &&
                const {'institution_email', 'postal_code', 'website'}
                    .contains(entry.key)
            ? null
            : value;
      }
      await ApiClient.instance.submitLibraryRequest({
        ...data,
        'terms_accepted': _terms,
        'privacy_acknowledged': _privacy,
      });
      if (!mounted) return;
      setState(() => _status = {
            'status': 'pending',
            'message':
                'Solicitação enviada. A equipe AcervoVivo analisará os dados antes de liberar o acesso.',
          });
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _field(String key, String label,
      {bool required = true,
      bool email = false,
      bool secret = false,
      int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _fields[key],
        obscureText: secret,
        maxLines: secret ? 1 : lines,
        keyboardType: email
            ? TextInputType.emailAddress
            : (lines > 1 ? TextInputType.multiline : null),
        decoration: InputDecoration(labelText: label),
        validator: (value) {
          if (!required && (value == null || value.trim().isEmpty)) {
            return null;
          }
          if (required && (value == null || value.trim().isEmpty)) {
            return 'Campo obrigatório.';
          }
          if (email &&
              value != null &&
              !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim())) {
            return 'Informe um e-mail válido.';
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(ApiClient.demoMode
            ? 'Cadastrar biblioteca · Demo'
            : 'Cadastrar biblioteca'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (ApiClient.demoMode) ...[
                  const Card(
                    color: AppColors.mint,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Demonstração local: este envio não acessa nem grava dados no servidor.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (status != null) ...[
                  Card(
                      color: AppColors.mint,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Status: ${status['status']}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              Text(status['message']?.toString() ?? ''),
                              if (status['decision_reason'] != null)
                                Text('Motivo: ${status['decision_reason']}'),
                              if (status['status'] != 'approved')
                                TextButton.icon(
                                  onPressed: _refreshStatus,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Atualizar status'),
                                ),
                            ]),
                      )),
                  const SizedBox(height: 12),
                ] else if (_statusMessage != null) ...[
                  Text(_statusMessage!,
                      style: const TextStyle(color: AppColors.secondaryText)),
                ],
                const Text('Dados da instituição',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Form(
                    key: _form,
                    child: Column(children: [
                      _field('institution_name',
                          'Nome da biblioteca ou instituição'),
                      _field('institution_type',
                          'Tipo de instituição (ex.: pública, escolar, comunitária)'),
                      _field('institution_email',
                          'E-mail institucional (opcional)',
                          required: false, email: true),
                      _field('institution_phone', 'Telefone institucional'),
                      _field('address', 'Endereço'),
                      Row(children: [
                        Expanded(child: _field('city', 'Cidade')),
                        const SizedBox(width: 10),
                        Expanded(child: _field('state', 'Estado / região'))
                      ]),
                      Row(children: [
                        Expanded(
                            child: _field('postal_code', 'CEP / código postal',
                                required: false)),
                        const SizedBox(width: 10),
                        Expanded(child: _field('country', 'País'))
                      ]),
                      _field('website', 'Site institucional (opcional)',
                          required: false),
                      _field('justification',
                          'Conte brevemente sobre a biblioteca e o uso pretendido',
                          lines: 4),
                      const SizedBox(height: 6),
                      const Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Responsável pela solicitação',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700))),
                      const SizedBox(height: 12),
                      _field('applicant_name', 'Nome completo'),
                      _field('applicant_email',
                          'E-mail para acesso e acompanhamento',
                          email: true),
                      _field('password', 'Senha (mínimo de 10 caracteres)',
                          secret: true),
                      _field('password_confirmation', 'Confirme a senha',
                          secret: true),
                    ])),
                CheckboxListTile(
                  value: _terms,
                  onChanged: (value) => setState(() => _terms = value ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Wrap(children: [
                    const Text('Li e aceito os '),
                    _legalLink(context, 'Termos de Uso (rascunho)',
                        LegalDocument.terms)
                  ]),
                ),
                CheckboxListTile(
                  value: _privacy,
                  onChanged: (value) =>
                      setState(() => _privacy = value ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Wrap(children: [
                    const Text('Li e estou ciente da '),
                    _legalLink(context, 'Política de Privacidade (rascunho)',
                        LegalDocument.privacy)
                  ]),
                ),
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(_error!,
                          style: const TextStyle(color: AppColors.danger))),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _loading ? null : _submit,
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.forest,
                      padding: const EdgeInsets.symmetric(vertical: 15)),
                  child: _loading
                      ? const CircularProgressIndicator()
                      : const Text('Enviar solicitação'),
                ),
                const SizedBox(height: 10),
                const Text(
                    'O envio não libera acesso automaticamente. A solicitação será analisada pela equipe AcervoVivo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.secondaryText)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _legalLink(
          BuildContext context, String label, LegalDocument document) =>
      InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => LegalDocumentScreen(document: document))),
        child: Text(label,
            style: const TextStyle(
                color: AppColors.forest, decoration: TextDecoration.underline)),
      );
}

enum LegalDocument { terms, privacy }

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({required this.document, super.key});
  final LegalDocument document;

  @override
  Widget build(BuildContext context) {
    final isTerms = document == LegalDocument.terms;
    return Scaffold(
      appBar: AppBar(
          title: Text(isTerms
              ? 'Termos de Uso — rascunho'
              : 'Política de Privacidade — rascunho')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        const Text(
            'DOCUMENTO INICIAL PARA REVISÃO. Este texto é um rascunho e não substitui a revisão jurídica antes da publicação.',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        Text(isTerms ? _termsText : _privacyText),
      ]),
    );
  }
}

const _termsText = '''Versão rascunho-2026-11-29

1. O AcervoVivo oferece ferramentas digitais para consulta e gestão de acervos bibliográficos.
2. A solicitação de uma biblioteca fica pendente e depende de análise da equipe AcervoVivo. O envio não concede acesso administrativo.
3. O responsável deve fornecer informações corretas e proteger suas credenciais. Cada conta deve ser utilizada por seu titular.
4. Bibliotecários podem administrar somente os dados da instituição à qual sua conta está vinculada.
5. A instituição é responsável pela exatidão dos registros de acervo e circulação inseridos por seus usuários.
6. O serviço poderá receber atualizações e manutenção. A equipe buscará preservar os registros e comunicar mudanças relevantes.
7. Contato para dúvidas: equipe responsável pelo serviço AcervoVivo.

Rascunho sujeito a revisão jurídica e operacional.''';

const _privacyText = '''Versão rascunho-2026-11-29

1. Para operar o serviço, o AcervoVivo pode tratar nome, e-mail, telefone, dados institucionais, credenciais protegidas por hash e registros de uso relacionados a livros e empréstimos.
2. Os dados são usados para analisar solicitações, autenticar usuários e fornecer as funções da biblioteca vinculada à conta.
3. Senhas são armazenadas como hash e não devem ser incluídas em registros de diagnóstico. Dados de uma instituição não devem ser exibidos a outra.
4. Dados podem ser mantidos enquanto a conta ou os registros da instituição forem necessários para o serviço e para preservar o histórico de circulação.
5. O responsável pela instituição deve cadastrar somente informações necessárias e ter autorização para incluir dados de leitores.
6. Para solicitações de acesso, correção ou dúvidas sobre dados, procure a equipe responsável pelo AcervoVivo.

Rascunho sujeito a revisão jurídica e operacional.''';
