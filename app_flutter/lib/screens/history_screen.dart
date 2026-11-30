import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../theme/app_theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<dynamic> _loans = [];
  bool _loading = true;
  String? _error;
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
      final loans = await ApiClient.instance.get('/loans') as List;
      if (!mounted || generation != _loadGeneration) return;
      _loans = loans;
      _error = null;
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      _error = error.toString().replaceFirst('Exception: ', '');
    }
    if (mounted && generation == _loadGeneration) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Meu histórico',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: AppColors.deep,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              IconButton(
                onPressed: _loading ? null : _load,
                tooltip: 'Atualizar histórico',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Acompanhe seus empréstimos e devoluções.',
            style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
          ),
          const SizedBox(height: 22),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 52),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 14),
                    Text(
                      'Carregando seu histórico...',
                      style: TextStyle(color: AppColors.secondaryText),
                    ),
                  ],
                ),
              ),
            )
          else if (_error != null)
            _messageCard(
              icon: Icons.cloud_off_outlined,
              title: 'Não foi possível carregar o histórico',
              message: _error!,
              action: FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Tentar novamente'),
              ),
            )
          else if (_loans.isEmpty)
            _messageCard(
              icon: Icons.history_rounded,
              title: 'Ainda não há empréstimos registrados',
              message:
                  'Quando a biblioteca registrar um empréstimo para sua conta, ele aparecerá aqui.',
            )
          else
            ..._loans.map(_loanCard),
        ],
      ),
    );
  }

  Widget _loanCard(dynamic loan) {
    final returned = loan['returned_at'] != null;
    final dueDate = DateTime.tryParse(loan['due_date']?.toString() ?? '');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = dueDate == null
        ? null
        : DateTime(dueDate.year, dueDate.month, dueDate.day);
    final overdue = !returned && dueDay != null && dueDay.isBefore(today);
    final status = returned
        ? 'Devolvido'
        : overdue
            ? 'Atrasado'
            : 'Em aberto';
    final statusColor = overdue ? AppColors.danger : AppColors.forest;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: overdue
                ? AppColors.danger.withValues(alpha: 0.1)
                : AppColors.mint,
            child: Icon(
              returned
                  ? Icons.check_rounded
                  : overdue
                      ? Icons.warning_amber_rounded
                      : Icons.menu_book_rounded,
              color: statusColor,
            ),
          ),
          title: Text(
            loan['book_title']?.toString() ?? 'Livro',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              'Retirada: ${loan['loan_date'] ?? '—'}\n'
              'Prevista: ${loan['due_date'] ?? '—'}'
              '${returned ? '\nDevolvido: ${loan['returned_at']}' : ''}',
              style: const TextStyle(height: 1.45),
            ),
          ),
          isThreeLine: true,
          trailing: Text(
            status,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
        ),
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
          Icon(icon, size: 42, color: AppColors.forest),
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
