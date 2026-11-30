import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../models/book.dart';
import '../theme/app_theme.dart';
import '../widgets/book_details_sheet.dart';
import '../widgets/book_list_tile.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _search = TextEditingController();
  List<Book> _books = [];
  bool _loading = true;
  String? _error;
  String _category = 'Todos';
  int _loadGeneration = 0;

  List<String> get _categories {
    final categories = _books
        .map((book) => book.category)
        .where((category) => category.isNotEmpty && category != 'Sem categoria')
        .toSet()
        .toList()
      ..sort();
    return ['Todos', ...categories];
  }

  List<Book> get _filtered {
    final query = _search.text.trim().toLowerCase();
    return _books.where((book) {
      final matchesQuery = query.isEmpty ||
          book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query);
      final matchesCategory =
          _category == 'Todos' || book.category == _category;
      return matchesQuery && matchesCategory;
    }).toList();
  }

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
      final rows = await ApiClient.instance.get('/books') as List;
      final books = rows.map((row) {
        final data = Map<String, dynamic>.from(row);
        final total = data['total_copies'];
        final available = data['available_copies'];
        if (total is! int ||
            available is! int ||
            total < 0 ||
            available < 0 ||
            available > total) {
          throw const FormatException(
            'A API retornou dados de disponibilidade inválidos.',
          );
        }
        return Book(
          id: data['id'].toString(),
          title: data['title']?.toString() ?? '',
          author: data['author']?.toString() ?? '',
          category: data['category']?.toString() ?? 'Sem categoria',
          description: data['description']?.toString() ?? '',
          totalCopies: total,
          availableCopies: available,
        );
      }).toList();
      if (!mounted || generation != _loadGeneration) return;
      _books = books;
      if (!_categories.contains(_category)) _category = 'Todos';
      _error = null;
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      _error = error is FormatException
          ? error.message.toString()
          : error.toString().replaceFirst('Exception: ', '');
    }
    if (mounted && generation == _loadGeneration) {
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final books = _filtered;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Catálogo de livros',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: AppColors.deep,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              IconButton(
                onPressed: _loading ? null : _load,
                tooltip: 'Atualizar catálogo',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Pesquise obras cadastradas na biblioteca.',
            style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Buscar por título ou autor...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpar busca',
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          if (_categories.length > 1) ...[
            const SizedBox(height: 13),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 7),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  final selected = category == _category;
                  return ChoiceChip(
                    label: Text(category),
                    selected: selected,
                    onSelected: (_) => setState(() => _category = category),
                    showCheckmark: false,
                    selectedColor: AppColors.forest,
                    backgroundColor: AppColors.card,
                    side: BorderSide(
                      color: selected ? AppColors.forest : AppColors.border,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppColors.secondaryText,
                      fontSize: 11,
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 54),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 14),
                    Text(
                      'Carregando catálogo...',
                      style: TextStyle(color: AppColors.secondaryText),
                    ),
                  ],
                ),
              ),
            )
          else if (_error != null)
            _messageCard(
              icon: Icons.cloud_off_outlined,
              title: 'Não foi possível carregar o catálogo',
              message: _error!,
              action: FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Tentar novamente'),
              ),
            )
          else ...[
            Text(
              '${books.length} ${books.length == 1 ? 'livro encontrado' : 'livros encontrados'}',
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (books.isEmpty)
              _messageCard(
                icon: Icons.menu_book_outlined,
                title: _books.isEmpty
                    ? 'O catálogo ainda está vazio'
                    : 'Nenhum livro encontrado',
                message: _books.isEmpty
                    ? 'Os livros cadastrados pela biblioteca aparecerão aqui.'
                    : 'Tente outro termo de busca ou selecione outra categoria.',
              )
            else
              ...books.map(
                (book) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: BookListTile(
                    book: book,
                    onTap: () => showBookDetails(context, book),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _messageCard({
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
  }) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.forest),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action,
          ],
        ],
      ),
    );
  }
}
