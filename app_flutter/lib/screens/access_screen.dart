import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../theme/app_theme.dart';
import 'login_screen.dart';
import 'library_registration_screen.dart';

enum AccessAudience { librarian, reader, platformAdmin }

class AccessScreen extends StatelessWidget {
  const AccessScreen({required this.onLoggedIn, this.onDemoAdmin, super.key});

  final VoidCallback onLoggedIn;
  final VoidCallback? onDemoAdmin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 76,
                    decoration: BoxDecoration(
                      color: AppColors.forest,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.menu_book_rounded,
                      color: Colors.white,
                      size: 40,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'AcervoVivo',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: AppColors.deep,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 8),
                  if (ApiClient.demoMode && onDemoAdmin != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.mint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Demonstração local: os cadastros ficam somente nesta sessão e nenhuma chamada é enviada à API.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.forest, height: 1.4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _AccessOption(
                      icon: Icons.preview_outlined,
                      title: 'Administrador da plataforma (demo local)',
                      subtitle: 'Abrir painel sem usar uma conta de bibliotecário',
                      onTap: onDemoAdmin!,
                    ),
                  ],
                  if (ApiClient.demoMode && onDemoAdmin != null)
                    const SizedBox(height: 12),
                  const Text(
                    'Sua biblioteca conectada. Consulte o acervo e acompanhe a circulação dos livros.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 30),
                  _AccessOption(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'Sou bibliotecário',
                    subtitle: 'Acessar ferramentas de gerenciamento',
                    onTap: () => _openLogin(context, AccessAudience.librarian),
                  ),
                  const SizedBox(height: 12),
                  _AccessOption(
                    icon: Icons.verified_user_outlined,
                    title: 'Equipe AcervoVivo',
                    subtitle: 'Acesso administrativo da plataforma',
                    onTap: () => _openLogin(context, AccessAudience.platformAdmin),
                  ),
                  const SizedBox(height: 12),
                  _AccessOption(
                    icon: Icons.person_add_alt_1_rounded,
                    title: 'Cadastrar uma biblioteca',
                    subtitle: 'Solicitar acesso para sua instituição',
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const LibraryRegistrationScreen(),
                    )),
                  ),
                  const SizedBox(height: 12),
                  _AccessOption(
                    icon: Icons.person_outline_rounded,
                    title: 'Sou leitor',
                    subtitle: 'Consultar catálogo e meu histórico',
                    onTap: () => _openLogin(context, AccessAudience.reader),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Esta escolha só orienta a tela de acesso. As permissões são definidas pela conta autenticada.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openLogin(BuildContext context, AccessAudience audience) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          audience: audience,
          onLoggedIn: onLoggedIn,
        ),
      ),
    );
  }
}

class _AccessOption extends StatelessWidget {
  const _AccessOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.mint,
                foregroundColor: AppColors.forest,
                child: Icon(icon),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.deep,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
