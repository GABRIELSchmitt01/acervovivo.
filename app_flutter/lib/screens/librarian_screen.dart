import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/validators.dart';
import '../theme/app_theme.dart';

class LibrarianScreen extends StatefulWidget {
  const LibrarianScreen({super.key});
  @override
  State<LibrarianScreen> createState() => _LibrarianScreenState();
}

class _LibrarianScreenState extends State<LibrarianScreen> {
  List<dynamic> _books = [], _readers = [], _loans = [];
  bool _loading = true;
  String? _error;
  int _tab = 0;
  int _loadGeneration = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() => _loading = true);
    try {
      final a = await ApiClient.instance.get('/books') as List;
      final u = await ApiClient.instance.get('/users') as List;
      final l = await ApiClient.instance
          .get('/loans', query: {'open_only': 'true'}) as List;
      if (!mounted || generation != _loadGeneration) return;
      _books = a;
      _readers = u.where((x) => x['role'] == 'reader').toList();
      _loans = l;
      _error = null;
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted && generation == _loadGeneration) {
      setState(() => _loading = false);
    }
  }

  void _msg(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.replaceFirst('Exception: ', ''))));
  }

  String? _clean(String s) => s.trim().isEmpty ? null : s.trim();
  Future<bool> _confirmDeleteBook(Map<String, dynamic> book) async {
    return await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
                  title: const Text('Excluir livro?'),
                  content: Text(
                      'Deseja excluir “${book['title']}”? Livros com empréstimos em aberto ou histórico não podem ser removidos.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Cancelar')),
                    FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Excluir')),
                  ],
                )) ??
        false;
  }

  Future<void> _bookForm([Map<String, dynamic>? b]) async {
    final title = TextEditingController(text: b?['title']?.toString() ?? '');
    final author = TextEditingController(text: b?['author']?.toString() ?? '');
    final isbn = TextEditingController(text: b?['isbn']?.toString() ?? '');
    final cat = TextEditingController(text: b?['category']?.toString() ?? '');
    final year =
        TextEditingController(text: b?['publication_year']?.toString() ?? '');
    final qty =
        TextEditingController(text: b?['total_copies']?.toString() ?? '1');
    final publisher =
        TextEditingController(text: b?['publisher']?.toString() ?? '');
    final desc =
        TextEditingController(text: b?['description']?.toString() ?? '');
    final key = GlobalKey<FormState>();
    final data = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (c) => AlertDialog(
                title: Text(b == null ? 'Cadastrar livro' : 'Editar livro'),
                content: SizedBox(
                    width: 430,
                    child: SingleChildScrollView(
                        child: Form(
                            key: key,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _field(title, 'Título', required: true),
                                  _field(author, 'Autor', required: true),
                                  _field(isbn, 'ISBN'),
                                  _field(cat, 'Categoria/gênero'),
                                  _field(year, 'Ano', numeric: true),
                                  _field(qty, 'Quantidade de exemplares',
                                      numeric: true, required: true),
                                  _field(publisher, 'Editora'),
                                  _field(desc, 'Descrição', lines: 3)
                                ])))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => key.currentState!.validate()
                          ? Navigator.pop(c, {
                              'title': title.text.trim(),
                              'author': author.text.trim(),
                              'isbn': _clean(isbn.text),
                              'category': _clean(cat.text),
                              'publication_year': year.text.trim().isEmpty
                                  ? null
                                  : int.tryParse(year.text),
                              'total_copies': int.tryParse(qty.text) ?? 1,
                              'publisher': _clean(publisher.text),
                              'description': _clean(desc.text)
                            })
                          : null,
                      child: const Text('Salvar'))
                ]));
    if (data != null) {
      try {
        if (b == null) {
          await ApiClient.instance.post('/books', body: data);
        } else {
          await ApiClient.instance.put('/books/${b['id']}', body: data);
        }
        await _load();
      } catch (e) {
        _msg(e.toString());
      }
    }
    for (final c in [title, author, isbn, cat, year, qty, publisher, desc]) {
      c.dispose();
    }
  }

  Widget _field(TextEditingController c, String label,
          {bool required = false,
          bool numeric = false,
          bool email = false,
          bool obscureText = false,
          int lines = 1,
          int minLength = 0}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: TextFormField(
              controller: c,
              obscureText: obscureText,
              maxLines: lines,
              keyboardType: numeric ? TextInputType.number : null,
              decoration: InputDecoration(labelText: label),
              validator: (v) {
                if (required && (v == null || v.trim().isEmpty)) {
                  return 'Campo obrigatório.';
                }
                if (email && v != null && v.trim().isNotEmpty) {
                  return validateEmail(v);
                }
                if (minLength > 0 && (v == null || v.length < minLength)) {
                  return 'Use pelo menos $minLength caracteres.';
                }
                if (numeric) {
                  return validateInteger(v ?? '', required: required);
                }
                return null;
              }));
  Future<void> _readerForm() async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _ReaderRegistrationDialog(),
    );
    if (data == null) return;
    try {
      await ApiClient.instance.post('/users', body: data);
      await _load();
    } catch (error) {
      _msg(error.toString());
    }
  }

  Future<void> _loanForm() async {
    if (_books.isEmpty || _readers.isEmpty) {
      _msg('Cadastre livros e leitores antes de registrar empréstimos.');
      return;
    }
    final availableBooks = _books.where((book) {
      final available = int.tryParse(book['available_copies'].toString()) ?? 0;
      return available > 0;
    }).toList();
    if (availableBooks.isEmpty) {
      _msg('Nao ha exemplares disponiveis para emprestimo.');
      return;
    }
    int? bid = int.tryParse(availableBooks.first['id'].toString()),
        uid = int.tryParse(_readers.first['id'].toString());
    final due = TextEditingController(
        text: DateTime.now()
            .add(const Duration(days: 14))
            .toIso8601String()
            .substring(0, 10));
    final key = GlobalKey<FormState>();
    final data = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (c) => AlertDialog(
                title: const Text('Registrar empréstimo'),
                content: Form(
                    key: key,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<int>(
                          initialValue: bid,
                          decoration: const InputDecoration(labelText: 'Livro'),
                          items: availableBooks
                              .map<DropdownMenuItem<int>>((x) =>
                                  DropdownMenuItem(
                                      value: int.parse(x['id'].toString()),
                                      child: SizedBox(
                                          width: 220,
                                          child: Text(x['title'],
                                              overflow:
                                                  TextOverflow.ellipsis))))
                              .toList(),
                          onChanged: (v) => bid = v),
                      DropdownButtonFormField<int>(
                          initialValue: uid,
                          decoration:
                              const InputDecoration(labelText: 'Leitor'),
                          items: _readers
                              .map<DropdownMenuItem<int>>((x) =>
                                  DropdownMenuItem(
                                      value: int.parse(x['id'].toString()),
                                      child: SizedBox(
                                          width: 220,
                                          child: Text(x['name'],
                                              overflow:
                                                  TextOverflow.ellipsis))))
                              .toList(),
                          onChanged: (v) => uid = v),
                      TextFormField(
                          controller: due,
                          decoration: const InputDecoration(
                              labelText: 'Devolução prevista (AAAA-MM-DD)'),
                          validator: validateDueDate),
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => key.currentState!.validate()
                          ? Navigator.pop(c, {
                              'book_id': bid,
                              'user_id': uid,
                              'due_date': due.text
                            })
                          : null,
                      child: const Text('Registrar'))
                ]));
    if (data != null) {
      try {
        await ApiClient.instance.post('/loans', body: data);
        await _load();
      } catch (e) {
        _msg(e.toString());
      }
    }
    due.dispose();
  }

  Future<void> _return(Map<String, dynamic> l) async {
    try {
      await ApiClient.instance.post('/loans/${l['id']}/return');
      await _load();
    } catch (e) {
      _msg(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          Expanded(
              child: Text('Painel do bibliotecário',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: AppColors.deep, fontWeight: FontWeight.w800))),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh))
        ]),
        const SizedBox(height: 5),
        const Text('Gerencie o acervo, leitores e empréstimos.',
            style: TextStyle(color: AppColors.secondaryText)),
        if (!_loading && _error == null) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _stat('Acervo', _books.length, Icons.menu_book),
            _stat('Leitores', _readers.length, Icons.people),
            _stat('Em aberto', _loans.length, Icons.assignment)
          ]),
        ],
        const SizedBox(height: 16),
        SegmentedButton<int>(segments: const [
          ButtonSegment(value: 0, label: Text('Livros')),
          ButtonSegment(value: 1, label: Text('Leitores')),
          ButtonSegment(value: 2, label: Text('Empréstimos'))
        ], selected: {
          _tab
        }, onSelectionChanged: (s) => setState(() => _tab = s.first)),
        const SizedBox(height: 12),
        Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
                onPressed: _loading
                    ? null
                    : (_tab == 0
                        ? _bookForm
                        : _tab == 1
                            ? _readerForm
                            : _loanForm),
                icon: const Icon(Icons.add),
                label: Text(_tab == 0
                    ? 'Novo livro'
                    : _tab == 1
                        ? 'Novo leitor'
                        : 'Novo empréstimo'))),
        if (_loading)
          const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                  child: Column(children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Atualizando dados da biblioteca...',
                    style: TextStyle(color: AppColors.secondaryText))
              ])))
        else if (_error != null)
          _statusCard('Não foi possível carregar o painel', _error!,
              Icons.cloud_off_outlined,
              action: FilledButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tentar novamente')))
        else if (_tab == 0 && _books.isEmpty)
          _statusCard(
              'Nenhum livro cadastrado',
              'Cadastre o primeiro livro para organizar o acervo.',
              Icons.menu_book_outlined)
        else if (_tab == 1 && _readers.isEmpty)
          _statusCard(
              'Nenhum leitor cadastrado',
              'Os leitores cadastrados pela biblioteca aparecerão aqui.',
              Icons.people_outline_rounded)
        else if (_tab == 2 && _loans.isEmpty)
          _statusCard(
              'Nenhum empréstimo em aberto',
              'Os empréstimos ativos aparecerão aqui.',
              Icons.assignment_outlined)
        else if (_tab == 0)
          ..._books.map((b) => Card(
              child: ListTile(
                  title: Text(b['title']),
                  subtitle: Text(
                      '${b['author']} • ${b['available_copies']} disponível(is) de ${b['total_copies']}'),
                  trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'edit') {
                          await _bookForm(Map<String, dynamic>.from(b));
                        }
                        if (v == 'delete' &&
                            await _confirmDeleteBook(
                                Map<String, dynamic>.from(b))) {
                          try {
                            await ApiClient.instance
                                .delete('/books/${b['id']}');
                            await _load();
                          } catch (e) {
                            _msg(e.toString());
                          }
                        }
                      },
                      itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Editar')),
                            PopupMenuItem(
                                value: 'delete', child: Text('Excluir'))
                          ]))))
        else if (_tab == 1)
          ..._readers.map((u) => Card(
              child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(u['name']),
                  subtitle: Text(
                      '${u['email']} • ${u['registration_code'] ?? 'Sem matrícula'}'))))
        else if (_tab == 2)
          ..._loans.map((l) => Card(
              child: ListTile(
                  title: Text(l['book_title']),
                  subtitle:
                      Text('${l['user_name']} • devolver até ${l['due_date']}'),
                  trailing: TextButton(
                      onPressed: () => _return(Map<String, dynamic>.from(l)),
                      child: const Text('Devolver'))))),
      ]));
  Widget _statusCard(String title, String message, IconData icon,
          {Widget? action}) =>
      Container(
          margin: const EdgeInsets.symmetric(vertical: 12),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border)),
          child: Column(children: [
            Icon(icon, color: AppColors.forest, size: 38),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.secondaryText, fontSize: 12, height: 1.4)),
            if (action != null) ...[const SizedBox(height: 14), action]
          ]));
  Widget _stat(String t, int n, IconData i) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, color: AppColors.forest),
        const SizedBox(width: 7),
        Text('$t: $n', style: const TextStyle(fontWeight: FontWeight.w700))
      ]));
}

class _ReaderRegistrationDialog extends StatefulWidget {
  const _ReaderRegistrationDialog();

  @override
  State<_ReaderRegistrationDialog> createState() =>
      _ReaderRegistrationDialogState();
}

class _ReaderRegistrationDialogState extends State<_ReaderRegistrationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? _optional(String value) => value.trim().isEmpty ? null : value.trim();

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool email = false,
    bool obscureText = false,
    int minLength = 0,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: TextFormField(
          controller: controller,
          obscureText: obscureText,
          decoration: InputDecoration(labelText: label),
          validator: (value) {
            if (required && (value == null || value.trim().isEmpty)) {
              return 'Campo obrigatório.';
            }
            if (email && value != null && value.trim().isNotEmpty) {
              return validateEmail(value);
            }
            if (minLength > 0 && (value == null || value.length < minLength)) {
              return 'Use pelo menos $minLength caracteres.';
            }
            return null;
          },
        ),
      );

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    Navigator.of(context).pop<Map<String, dynamic>>({
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'password': _password.text,
      'registration_code': _optional(_code.text),
      'phone': _optional(_phone.text),
      'role': 'reader',
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Cadastrar leitor'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(_name, 'Nome completo', required: true),
                    _field(_email, 'E-mail', required: true, email: true),
                  _field(
                    _password,
                    'Senha inicial (mínimo 10 caracteres)',
                    obscureText: true,
                    required: true,
                    minLength: 10,
                  ),
                  _field(_code, 'Matrícula/código'),
                  _field(_phone, 'Telefone'),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(onPressed: _submit, child: const Text('Cadastrar')),
        ],
      );
}
