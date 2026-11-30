import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../theme/app_theme.dart';

class PlatformAdminScreen extends StatefulWidget {
  const PlatformAdminScreen({required this.onLogout, super.key});
  final Future<void> Function() onLogout;
  @override
  State<PlatformAdminScreen> createState() => _PlatformAdminScreenState();
}

class _PlatformAdminScreenState extends State<PlatformAdminScreen> {
  List<dynamic> _requests = [];
  bool _loading = true;
  String? _error;
  int _loadGeneration = 0;

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sair da administração?'),
        content: const Text('Você voltará à tela de acesso do AcervoVivo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Continuar no painel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.logout),
            label: const Text('Sair do painel'),
          ),
        ],
      ),
    );
    if (!mounted || shouldLogout != true) return;
    await widget.onLogout();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final requests =
          await ApiClient.instance.get('/admin/library-requests') as List;
      if (!mounted || generation != _loadGeneration) return;
      _requests = requests;
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      _error = error.toString().replaceFirst('Exception: ', '');
    }
    if (mounted && generation == _loadGeneration) {
      setState(() => _loading = false);
    }
  }

  Future<void> _decide(Map<String, dynamic> request, bool approve) async {
    String? reason;
    if (!approve) {
      final controller = TextEditingController();
      reason = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
                title: const Text('Rejeitar solicitação'),
                content: TextField(
                    controller: controller,
                    maxLines: 3,
                    decoration:
                        const InputDecoration(labelText: 'Motivo (opcional)')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, controller.text.trim()),
                      child: const Text('Rejeitar'))
                ],
              ));
      controller.dispose();
      if (!mounted || reason == null) return;
    } else {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                title: const Text('Aprovar biblioteca?'),
                content: Text(
                    'Será criada a instituição “${request['institution_name']}” e o responsável receberá acesso de bibliotecário.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Aprovar'))
                ],
              ));
      if (!mounted || confirmed != true) return;
    }
    try {
      final path =
          '/admin/library-requests/${request['id']}/${approve ? 'approve' : 'reject'}';
      await ApiClient.instance
          .post(path, body: approve ? null : {'reason': reason});
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(approve
                ? (ApiClient.demoMode
                    ? 'Biblioteca aprovada. O responsável já pode entrar com o e-mail e a senha usados no cadastro demo.'
                    : 'Biblioteca aprovada. O responsável já pode entrar com as credenciais informadas no cadastro.')
                : 'Solicitação rejeitada.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', ''))));
      }
    }
  }

  Widget _detail(String label, dynamic value) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
            '$label: ${value?.toString().isNotEmpty == true ? value : '—'}'),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Administração AcervoVivo',
              overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: 'Atualizar solicitações',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
            TextButton.icon(
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout),
              label: const Text('Sair do painel'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.all(18), children: [
            if (ApiClient.demoMode)
              const Card(
                color: AppColors.mint,
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Painel de demonstração local. Aprovações e rejeições são temporárias e não chamam a API.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            const Text('Solicitações pendentes de novas bibliotecas.'),
            const SizedBox(height: 14),
            if (_loading)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator()))
            else if (_error != null)
              Card(
                  child: ListTile(
                      title:
                          const Text('Não foi possível carregar solicitações'),
                      subtitle: Text(_error!),
                      trailing: IconButton(
                          onPressed: _load, icon: const Icon(Icons.refresh))))
            else if (_requests.isEmpty)
              const Card(
                  child: ListTile(
                      leading: Icon(Icons.inbox_outlined),
                      title: Text('Nenhuma solicitação pendente')))
            else
              ..._requests.map((value) {
                final request = Map<String, dynamic>.from(value as Map);
                return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(request['institution_name'],
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 10),
                              _detail('Tipo', request['institution_type']),
                              _detail('Responsável', request['applicant_name']),
                              _detail('E-mail', request['applicant_email']),
                              _detail('Telefone', request['institution_phone']),
                              _detail('Endereço',
                                  '${request['address']}, ${request['city']}, ${request['state']}, ${request['country']}'),
                              _detail('Site', request['website']),
                              _detail(
                                  'Justificativa', request['justification']),
                              _detail('Termos aceitos',
                                  '${request['terms_version']} — ${request['terms_accepted_at']}'),
                              _detail('Política reconhecida',
                                  '${request['privacy_version']} — ${request['privacy_acknowledged_at']}'),
                              const SizedBox(height: 10),
                              Wrap(spacing: 8, children: [
                                OutlinedButton(
                                    onPressed: () => _decide(request, false),
                                    child: const Text('Rejeitar')),
                                FilledButton(
                                    onPressed: () => _decide(request, true),
                                    child: const Text('Aprovar'))
                              ]),
                            ])));
              }),
          ]),
        ),
      );
}
