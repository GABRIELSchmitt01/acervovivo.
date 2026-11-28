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
  List<dynamic> _books = [];
  List<dynamic> _readers = [];
  List<dynamic> _loans = [];
  bool _loading = true;
  String? _error;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);

    try {
      final books = await ApiClient.instance.get('/books') as List;
      final users = await ApiClient.instance.get('/users') as List;
      final loans = await ApiClient.instance.get(
        '/loans',
        query: {'open_only': 'true'},
      ) as List;
      if (!mounted) return;
      setState(() {
        _books = books;
        _readers = users.where((user) => user['role'] == 'reader').toList();
        _loans = loans;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _msg(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message.replaceFirst('Exception: ', ''))),
    );
  }

  String? _clean(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool numeric = false,
    bool obscure = false,
    bool email = false,
    int lines = 1,
    int minLength = 0,
    TextEditingController? confirmation,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        maxLines: lines,
        keyboardType: numeric
            ? TextInputType.number
            : email
                ? TextInputType.emailAddress
                : null,
        decoration: InputDecoration(labelText: label),
        validator: (value) {
          final text = value ?? '';
          if (required && text.trim().isEmpty) return 'Campo obrigatório.';
          if (email && text.trim().isNotEmpty && !isValidEmail(text)) {
            return 'Informe um e-mail válido.';
          }
          if (minLength > 0 && text.length < minLength) {
            return 'Use pelo menos $minLength caracteres.';
          }
          if (numeric) {
            return validateInteger(
              text,
              required: required,
              message: 'Informe um número válido.',
            );
          }
          if (confirmation != null && text != confirmation.text) {
            return 'As senhas não coincidem.';
          }
          return null;
        },
      ),
    );
  }

  Future<void> _bookForm([Map<String, dynamic>? book]) async {
    final title = TextEditingController(text: book?['title']?.toString() ?? '');
    final author =
        TextEditingController(text: book?['author']?.toString() ?? '');
    final isbn = TextEditingController(text: book?['isbn']?.toString() ?? '');
    final category =
        TextEditingController(text: book?['category']?.toString() ?? '');
    final year =
        TextEditingController(text: book?['publication_year']?.toString() ?? '');
    final copies =
        TextEditingController(text: book?['total_copies']?.toString() ?? '1');
    final publisher =
        TextEditingController(text: book?['publisher']?.toString() ?? '');
    final description =
        TextEditingController(text: book?['description']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();

    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(book == null ? 'Cadastrar livro' : 'Editar livro'),
        content: SizedBox(
          width: 430,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(title, 'Título', required: true),
                  _field(author, 'Autor', required: true),
                  _field(isbn, 'ISBN'),
                  _field(category, 'Categoria/gênero'),
                  _field(year, 'Ano', numeric: true),
                  _field(copies, 'Quantidade de exemplares',
                      numeric: true, required: true),
                  _field(publisher, 'Editora'),
                  _field(description, 'Descrição', lines: 3),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(dialogContext, <String, dynamic>{
                'title': title.text.trim(),
                'author': author.text.trim(),
                'isbn': _clean(isbn.text),
                'category': _clean(category.text),
                'publication_year': year.text.trim().isEmpty
                    ? null
                    : int.tryParse(year.text.trim()),
                'total_copies': int.tryParse(copies.text.trim()) ?? 1,
                'publisher': _clean(publisher.text),
                'description': _clean(description.text),
              });
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    if (data != null) {
      try {
        if (book == null) {
          await ApiClient.instance.post('/books', body: data);
        } else {
          await ApiClient.instance.put('/books/${book['id']}', body: data);
        }
        await _load();
      } catch (e) {
        _msg(e.toString());
      }
    }

    for (final controller in [
      title,
      author,
      isbn,
      category,
      year,
      copies,
      publisher,
      description,
    ]) {
      controller.dispose();
    }
  }

  Future<void> _readerForm() async {
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    final passwordConfirmation = TextEditingController();
    final registration = TextEditingController();
    final phone = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cadastrar leitor'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(name, 'Nome completo', required: true),
                  _field(email, 'E-mail', required: true, email: true),
                  _field(password, 'Senha inicial (mínimo 10 caracteres)',
                      required: true, obscure: true, minLength: 10),
                  _field(passwordConfirmation, 'Confirme a senha inicial',
                      required: true,
                      obscure: true,
                      confirmation: password),
                  _field(registration, 'Matrícula/código'),
                  _field(phone, 'Telefone'),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(dialogContext, <String, dynamic>{
                'name': name.text.trim(),
                'email': email.text.trim(),
                'password': password.text,
                'registration_code': _clean(registration.text),
                'phone': _clean(phone.text),
                'role': 'reader',
              });
            },
            child: const Text('Cadastrar'),
          ),
        ],
      ),
    );

    if (data != null) {
      try {
        await ApiClient.instance.post('/users', body: data);
        await _load();
      } catch (e) {
        _msg(e.toString());
      }
    }

    for (final controller in [
      name,
      email,
      password,
      passwordConfirmation,
      registration,
      phone,
    ]) {
      controller.dispose();
    }
  }

  Future<void> _loanForm() async {
    if (_books.isEmpty || _readers.isEmpty) {
      _msg('Cadastre livros e leitores antes de registrar empréstimos.');
      return;
    }

    int? bookId = int.tryParse(_books.first['id'].toString());
    int? readerId = int.tryParse(_readers.first['id'].toString());
    final now = DateTime.now();
    final due = TextEditingController(
      text: DateTime(now.year, now.month, now.day + 14)
          .toIso8601String()
          .substring(0, 10),
    );
    final formKey = GlobalKey<FormState>();

    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Registrar empréstimo'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: bookId,
                decoration: const InputDecoration(labelText: 'Livro'),
                items: _books.map<DropdownMenuItem<int>>((book) {
                  return DropdownMenuItem<int>(
                    value: int.parse(book['id'].toString()),
                    child: SizedBox(
                      width: 220,
                      child: Text(
                        book['title'].toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (value) => bookId = value,
              ),
              const SizedBox(height: 9),
              DropdownButtonFormField<int>(
                initialValue: readerId,
                decoration: const InputDecoration(labelText: 'Leitor'),
                items: _readers.map<DropdownMenuItem<int>>((reader) {
                  return DropdownMenuItem<int>(
                    value: int.parse(reader['id'].toString()),
                    child: SizedBox(
                      width: 220,
                      child: Text(
                        reader['name'].toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (value) => readerId = value,
              ),
              const SizedBox(height: 9),
              TextFormField(
                controller: due,
                decoration: const InputDecoration(
                  labelText: 'Devolução prevista (AAAA-MM-DD)',
                ),
                validator: validateDueDate,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(dialogContext, <String, dynamic>{
                'book_id': bookId,
                'user_id': readerId,
                'due_date': due.text.trim(),
              });
            },
            child: const Text('Registrar'),
          ),
        ],
      ),
    );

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

  Future<void> _return(Map<String, dynamic> loan) async {
    try {
      await ApiClient.instance.post('/loans/${loan['id']}/return');
      await _load();
    } catch (e) {
      _msg(e.toString());
    }
  }

  Widget _stat(String label, int count, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.forest),
          const SizedBox(width: 7),
          Text('$label: $count',
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Painel do bibliotecário',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: AppColors.deep,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Gerencie o acervo, leitores e empréstimos.',
            style: TextStyle(color: AppColors.secondaryText),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _stat('Acervo', _books.length, Icons.menu_book),
              _stat('Leitores', _readers.length, Icons.people),
              _stat('Em aberto', _loans.length, Icons.assignment),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Livros')),
              ButtonSegment(value: 1, label: Text('Leitores')),
              ButtonSegment(value: 2, label: Text('Empréstimos')),
            ],
            selected: {_tab},
            onSelectionChanged: (selection) {
              setState(() => _tab = selection.first);
            },
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _loading
                  ? null
                  : _tab == 0
                      ? _bookForm
                      : _tab == 1
                          ? _readerForm
                          : _loanForm,
              icon: const Icon(Icons.add),
              label: Text(_tab == 0
                  ? 'Novo livro'
                  : _tab == 1
                      ? 'Novo leitor'
                      : 'Novo empréstimo'),
            ),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.danger),
              ),
            )
          else if (_tab == 0)
            ..._books.map((book) => Card(
                  child: ListTile(
                    title: Text(book['title'].toString()),
                    subtitle: Text(
                      '${book['author']} • ${book['available_copies']} '
                      'disponível(is) de ${book['total_copies']}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) async {
                        if (value == 'edit') {
                          await _bookForm(Map<String, dynamic>.from(book));
                        }
                        if (value == 'delete') {
                          try {
                            await ApiClient.instance
                                .delete('/books/${book['id']}');
                            await _load();
                          } catch (e) {
                            _msg(e.toString());
                          }
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Editar')),
                        PopupMenuItem(value: 'delete', child: Text('Excluir')),
                      ],
                    ),
                  ),
                ))
          else if (_tab == 1)
            ..._readers.map((reader) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(reader['name'].toString()),
                    subtitle: Text(
                      '${reader['email']} • '
                      '${reader['registration_code'] ?? 'Sem matrícula'}',
                    ),
                  ),
                ))
          else
            ..._loans.map((loan) => Card(
                  child: ListTile(
                    title: Text(loan['book_title'].toString()),
                    subtitle: Text(
                      '${loan['user_name']} • devolver até ${loan['due_date']}',
                    ),
                    trailing: TextButton(
                      onPressed: () => _return(Map<String, dynamic>.from(loan)),
                      child: const Text('Devolver'),
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}
