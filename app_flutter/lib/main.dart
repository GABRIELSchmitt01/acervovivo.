import 'package:flutter/material.dart';
import 'data/api_client.dart';
import 'screens/catalog_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/librarian_screen.dart';
import 'screens/access_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/platform_admin_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AcervoVivoApp());
}

class AcervoVivoApp extends StatelessWidget {
  const AcervoVivoApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: 'AcervoVivo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const SessionGate());
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  bool _ready = false;
  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      await ApiClient.instance.restoreSession();
    } catch (_) {
      try {
        await ApiClient.instance.clearSession();
      } catch (_) {
        // Show the access screen even if local session storage is unavailable.
      }
    } finally {
      if (mounted) setState(() => _ready = true);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!ApiClient.instance.isLoggedIn) {
      return AccessScreen(
        onLoggedIn: _changed,
        onDemoAdmin: ApiClient.demoMode
            ? () {
                ApiClient.instance.enterDemoAdmin();
                _changed();
              }
            : null,
      );
    }
    final identity = ApiClient.instance.user;
    return AppShell(
      key: ValueKey('${identity?['role']}:${identity?['id']}'),
      onLogout: () async {
        // clearSession clears the in-memory identity synchronously; switch the
        // root UI immediately while local preferences are removed.
        final clearing = ApiClient.instance.clearSession();
        _changed();
        try {
          await clearing;
        } catch (_) {
          // Logout still returns to the access screen if storage cleanup fails.
        }
      },
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({required this.onLogout, super.key});
  final Future<void> Function() onLogout;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selected = 0;
  final Set<int> _visited = {0};
  void _open(int i) => setState(() {
        _selected = i;
        _visited.add(i);
      });
  @override
  Widget build(BuildContext context) {
    final librarian = ApiClient.instance.isLibrarian;
    final platformAdmin = ApiClient.instance.isPlatformAdmin;
    if (platformAdmin) {
      final adminPages = <Widget>[
        PlatformAdminScreen(onLogout: widget.onLogout),
        ProfileScreen(onLogout: widget.onLogout)
      ];
      final adminDestinations = <NavigationDestination>[
        const NavigationDestination(
            icon: Icon(Icons.verified_user_outlined),
            selectedIcon: Icon(Icons.verified_user),
            label: 'Solicitações'),
        const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil'),
      ];
      final selectedIndex = _selected < adminPages.length ? _selected : 0;
      final visiblePages = _visited.where((i) => i < adminPages.length).toList()
        ..sort();
      return Scaffold(
        body: SafeArea(
          child: IndexedStack(
            index: visiblePages.indexOf(selectedIndex),
            children: [
              for (final i in visiblePages)
                KeyedSubtree(
                    key: ValueKey('platform-page-$i'), child: adminPages[i]),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: _open,
            destinations: adminDestinations),
      );
    }
    final allPages = <Widget>[
      HomeScreen(onOpenCatalog: () => _open(1), onOpenHistory: () => _open(2)),
      const CatalogScreen(),
      const HistoryScreen(),
      ProfileScreen(onLogout: widget.onLogout),
      if (librarian) const LibrarianScreen(),
    ];
    final destinations = <NavigationDestination>[
      const NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Início'),
      const NavigationDestination(
          icon: Icon(Icons.menu_book_outlined),
          selectedIcon: Icon(Icons.menu_book_rounded),
          label: 'Catálogo'),
      const NavigationDestination(
          icon: Icon(Icons.history_rounded), label: 'Histórico'),
      const NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Perfil'),
      if (librarian)
        const NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: Icon(Icons.admin_panel_settings),
            label: 'Biblioteca'),
    ];
    final visiblePages = _visited.where((i) => i < allPages.length).toList()
      ..sort();
    return Scaffold(
        body: SafeArea(
            child:
                IndexedStack(index: visiblePages.indexOf(_selected), children: [
          for (final i in visiblePages)
            KeyedSubtree(key: ValueKey('app-page-$i'), child: allPages[i]),
        ])),
        bottomNavigationBar: NavigationBar(
            selectedIndex: _selected,
            onDestinationSelected: _open,
            destinations: destinations));
  }
}
