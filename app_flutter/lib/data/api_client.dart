import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  ApiClient._()
      : _http = http.Client(),
        requestTimeout = defaultRequestTimeout;

  ApiClient.withHttpClient(
    http.Client client, {
    this.requestTimeout = defaultRequestTimeout,
  }) : _http = client;

  static final ApiClient instance = ApiClient._();
  static const defaultRequestTimeout = Duration(seconds: 8);
  final http.Client _http;
  final Duration requestTimeout;

  /// When enabled, every API operation is handled locally and sends no HTTP.
  static const bool demoMode = bool.fromEnvironment(
    'DEMO_MODE',
    defaultValue: false,
  );

  // Demo builds route every API operation to in-memory data, so they need no
  // network base URL.
  static const baseUrl = demoMode
      ? ''
      : String.fromEnvironment(
          'API_BASE_URL',
          defaultValue: 'https://acervovivo-api.duckdns.org',
        );

  String? _token;
  Map<String, dynamic>? _user;
  final List<Map<String, dynamic>> _demoRequests = [];
  final List<Map<String, dynamic>> _demoLibraries = [];
  final List<Map<String, dynamic>> _demoAccounts = [];
  final List<Map<String, dynamic>> _demoBooks = [];
  final List<Map<String, dynamic>> _demoReaders = [];
  final List<Map<String, dynamic>> _demoLoans = [];
  int _demoRequestSequence = 0;
  int _demoLibrarySequence = 0;
  int _demoAccountSequence = 0;
  int _demoBookSequence = 0;
  int _demoLoanSequence = 0;
  int? _lastDemoRequestId;
  Map<String, dynamic>? get user => _user;
  bool get isLoggedIn => _token != null && _user != null;
  bool get isLibrarian => _user?['role'] == 'librarian';
  bool get isPlatformAdmin => _user?['role'] == 'platform_admin';

  void resetDemoDataForTesting() {
    if (!demoMode) {
      throw StateError('This reset is only available in demo builds.');
    }
    _token = null;
    _user = null;
    _demoRequests.clear();
    _demoLibraries.clear();
    _demoAccounts.clear();
    _demoBooks.clear();
    _demoReaders.clear();
    _demoLoans.clear();
    _demoRequestSequence = 0;
    _demoLibrarySequence = 0;
    _demoAccountSequence = 0;
    _demoBookSequence = 0;
    _demoLoanSequence = 0;
    _lastDemoRequestId = null;
  }

  Future<void> restoreSession() async {
    if (demoMode) {
      _token = null;
      _user = null;
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('access_token');
    final raw = prefs.getString('user_json');
    if (raw != null) {
      try {
        _user = Map<String, dynamic>.from(jsonDecode(raw));
      } catch (_) {
        await clearSession();
      }
    }
    if (_token != null) {
      try {
        _user = Map<String, dynamic>.from(await get('/auth/me'));
      } catch (_) {
        try {
          await clearSession();
        } catch (_) {
          // An expired or unreachable session must not block app startup.
        }
      }
    }
  }

  Future<void> login(String email, String password) async {
    if (demoMode) {
      final normalizedEmail = email.trim().toLowerCase();
      Map<String, dynamic>? account;
      for (final candidate in [..._demoAccounts, ..._demoReaders]) {
        if (candidate['email'] == normalizedEmail) {
          account = candidate;
          break;
        }
      }
      final passwordValid = account?['_password'] == password;
      debugPrint(
        '[DEMO_AUTH] login email_found=${account != null} '
        'account_type=${account?['role'] ?? 'none'} '
        'password_valid=$passwordValid '
        'instance_id=${identityHashCode(this)}',
      );
      if (account == null || !passwordValid) {
        throw Exception(
          'E-mail ou senha incorretos, ou a solicitação ainda não foi aprovada.',
        );
      }
      _token = 'demo-only-in-memory';
      _user = _publicDemoAccount(account);
      return;
    }
    final response = await _http
        .post(
          Uri.parse('$baseUrl/auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(requestTimeout);
    final data = _decode(response);
    final token = data['access_token'] as String;
    final user = Map<String, dynamic>.from(data['user']);
    final prefs = await SharedPreferences.getInstance();
    try {
      await prefs.setString('access_token', token);
      await prefs.setString('user_json', jsonEncode(user));
    } catch (_) {
      await prefs.remove('access_token');
      await prefs.remove('user_json');
      rethrow;
    }
    _token = token;
    _user = user;
  }

  Future<void> submitLibraryRequest(Map<String, dynamic> data) async {
    if (demoMode) {
      final now = DateTime.now().toUtc().toIso8601String();
      final id = ++_demoRequestSequence;
      _lastDemoRequestId = id;
      _demoRequests.add({
        'id': id,
        'institution_name': data['institution_name'],
        'institution_type': data['institution_type'],
        'institution_email': data['institution_email'],
        'institution_phone': data['institution_phone'],
        'address': data['address'],
        'city': data['city'],
        'state': data['state'],
        'postal_code': data['postal_code'],
        'country': data['country'],
        'website': data['website'],
        'justification': data['justification'],
        'applicant_name': data['applicant_name'],
        'applicant_email':
            (data['applicant_email'] as String).trim().toLowerCase(),
        '_password': data['password'],
        'terms_version': 'rascunho-2026-11-29',
        'terms_accepted_at': now,
        'privacy_version': 'rascunho-2026-11-29',
        'privacy_acknowledged_at': now,
        'status': 'pending',
        'decision_reason': null,
        'decided_at': null,
        'created_at': now,
      });
      return;
    }
    final response = await _http
        .post(
          Uri.parse('$baseUrl/library-requests'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(data),
        )
        .timeout(requestTimeout);
    final result = _decode(response) as Map<String, dynamic>;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'library_request_status_token', result['status_token'] as String);
  }

  Future<Map<String, dynamic>?> libraryRequestStatus() async {
    if (demoMode) {
      final id = _lastDemoRequestId;
      if (id == null) return null;
      final request = _demoRequests.firstWhere((item) => item['id'] == id);
      final status = request['status'];
      return {
        'status': status,
        'institution_name': request['institution_name'],
        'decision_reason': request['decision_reason'],
        'message': switch (status) {
          'approved' =>
            'Solicitação aprovada. Entre como bibliotecário com o e-mail e a senha informados no cadastro demo.',
          'rejected' => 'Solicitação rejeitada na demonstração.',
          _ => 'Solicitação de demonstração enviada e aguardando análise.',
        },
      };
    }
    final prefs = await SharedPreferences.getInstance();
    final statusToken = prefs.getString('library_request_status_token');
    if (statusToken == null) return null;
    final response = await _http
        .post(
          Uri.parse('$baseUrl/library-requests/status'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'status_token': statusToken}),
        )
        .timeout(requestTimeout);
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<void> clearSession() async {
    _token = null;
    _user = null;
    if (demoMode) return;
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.remove('access_token'),
      prefs.remove('user_json'),
    ]);
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _request('GET', path, query: query);
  Future<dynamic> post(String path, {Object? body}) =>
      _request('POST', path, body: body);
  Future<dynamic> put(String path, {Object? body}) =>
      _request('PUT', path, body: body);
  Future<dynamic> delete(String path) => _request('DELETE', path);

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) async {
    if (demoMode) {
      return _demoRequest(method, path, body: body, query: query);
    }

    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (_token != null) headers['Authorization'] = 'Bearer $_token';

    late http.Response response;
    switch (method) {
      case 'GET':
        response =
            await _http.get(uri, headers: headers).timeout(requestTimeout);
        break;
      case 'POST':
        response = await _http
            .post(
              uri,
              headers: headers,
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(requestTimeout);
        break;
      case 'PUT':
        response = await _http
            .put(
              uri,
              headers: headers,
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(requestTimeout);
        break;
      case 'DELETE':
        response =
            await _http.delete(uri, headers: headers).timeout(requestTimeout);
        break;
      default:
        throw Exception('Método HTTP não suportado.');
    }
    if (response.statusCode == 204 || response.body.isEmpty) return null;
    return _decode(response);
  }

  void enterDemoAdmin() {
    if (!demoMode) return;
    _token = 'demo-only-in-memory';
    _user = {
      'id': 0,
      'name': 'Administrador de demonstração',
      'email': 'admin@demo.local',
      'role': 'platform_admin',
      'active': true,
      'library_id': null,
    };
  }

  dynamic _demoRequest(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) {
    if (path.startsWith('/admin/')) {
      if (!isPlatformAdmin) {
        throw Exception('Acesso restrito ao administrador da plataforma.');
      }
      return _demoAdminRequest(method, path, body: body, query: query);
    }
    if (!isLoggedIn) {
      throw Exception('Entre para acessar os dados da biblioteca.');
    }
    final libraryId = _user!['library_id'];

    if (path == '/books' && method == 'GET') {
      return _demoBooks
          .where((book) => book['library_id'] == libraryId)
          .map((book) => _demoBookWithAvailability(book))
          .toList();
    }
    if (path == '/books' && method == 'POST') {
      _requireDemoLibrarian();
      final book = Map<String, dynamic>.from(body as Map);
      book.remove('available_copies');
      book.addAll({'id': ++_demoBookSequence, 'library_id': libraryId});
      _demoBooks.add(book);
      return Map<String, dynamic>.from(book);
    }
    final bookDetailPath = RegExp(r'^/books/(\d+)$').firstMatch(path);
    if (bookDetailPath != null && method == 'GET') {
      final id = int.parse(bookDetailPath.group(1)!);
      final index = _demoBooks.indexWhere(
          (book) => book['id'] == id && book['library_id'] == libraryId);
      if (index < 0) throw Exception('Livro não encontrado nesta biblioteca.');
      return _demoBookWithAvailability(_demoBooks[index]);
    }
    final bookPath = RegExp(r'^/books/(\d+)$').firstMatch(path);
    if (bookPath != null) {
      _requireDemoLibrarian();
      final id = int.parse(bookPath.group(1)!);
      final index = _demoBooks.indexWhere(
          (book) => book['id'] == id && book['library_id'] == libraryId);
      if (index < 0) throw Exception('Livro não encontrado nesta biblioteca.');
      if (method == 'PUT') {
        final updated = Map<String, dynamic>.from(body as Map);
        final activeLoans = _demoLoans.where((loan) =>
            loan['book_id'] == id && loan['library_id'] == libraryId &&
            loan['returned_at'] == null).length;
        final totalCopies = updated['total_copies'] as int? ?? 0;
        if (totalCopies < activeLoans) {
          throw Exception(
              'Quantidade inválida: há $activeLoans empréstimo(s) em aberto para este livro.');
        }
        updated.remove('available_copies');
        updated.addAll({'id': id, 'library_id': libraryId});
        _demoBooks[index] = updated;
        return Map<String, dynamic>.from(updated);
      }
      if (method == 'DELETE') {
        if (_demoLoans.any((loan) =>
            loan['book_id'] == id && loan['library_id'] == libraryId)) {
          throw Exception(
              'Livro possui empréstimos ou histórico e não pode ser excluído.');
        }
        _demoBooks.removeAt(index);
        return null;
      }
    }
    if (path == '/users' && method == 'GET') {
      _requireDemoLibrarian();
      return _demoReaders
          .where((reader) => reader['library_id'] == libraryId)
          .map(_publicDemoAccount)
          .toList();
    }
    if (path == '/users' && method == 'POST') {
      _requireDemoLibrarian();
      final values = Map<String, dynamic>.from(body as Map);
      final email = (values['email'] as String).trim().toLowerCase();
      if ([..._demoAccounts, ..._demoReaders]
          .any((account) => account['email'] == email)) {
        throw Exception('E-mail já cadastrado.');
      }
      final password = values.remove('password') as String?;
      if (password == null || password.length < 10 || password.length > 128) {
        throw Exception('A senha deve ter entre 10 e 128 caracteres.');
      }
      values.remove('role');
      final reader = <String, dynamic>{
        ...values,
        'email': email,
        'id': ++_demoAccountSequence,
        'role': 'reader',
        'active': true,
        'library_id': libraryId,
        '_password': password,
      };
      _demoReaders.add(reader);
      debugPrint(
        '[DEMO_AUTH] reader_created role=${reader['role']} '
        'password_saved=${reader['_password'] == password} '
        'library_associated=${reader['library_id'] == libraryId} '
        'instance_id=${identityHashCode(this)}',
      );
      return _publicDemoAccount(reader);
    }
    if (path == '/loans' && method == 'GET') {
      final rows = _demoLoans.where((loan) => loan['library_id'] == libraryId);
      return rows
          .where((loan) =>
              query?['open_only'] != 'true' || loan['returned_at'] == null)
          .map((loan) => Map<String, dynamic>.from(loan))
          .toList();
    }
    if (path == '/loans' && method == 'POST') {
      _requireDemoLibrarian();
      final loan = Map<String, dynamic>.from(body as Map);
      final bookId = int.tryParse(loan['book_id'].toString());
      final readerId = int.tryParse(loan['user_id'].toString());
      final bookIndex = _demoBooks.indexWhere((book) =>
          book['id'] == bookId && book['library_id'] == libraryId);
      if (bookIndex < 0) {
        throw Exception('Livro não encontrado nesta biblioteca.');
      }
      final readerIndex = _demoReaders.indexWhere((reader) =>
          reader['id'] == readerId && reader['library_id'] == libraryId);
      if (readerIndex < 0) {
        throw Exception('Leitor ativo não encontrado nesta biblioteca.');
      }
      final dueDate = DateTime.tryParse(loan['due_date']?.toString() ?? '');
      final today = DateTime.now();
      if (dueDate == null ||
          DateTime(dueDate.year, dueDate.month, dueDate.day)
              .isBefore(DateTime(today.year, today.month, today.day))) {
        throw Exception('Data prevista deve ser hoje ou futura.');
      }
      final book = _demoBooks[bookIndex];
      final activeLoans = _demoLoans.where((item) =>
          item['book_id'] == bookId &&
          item['library_id'] == libraryId &&
          item['returned_at'] == null).length;
      final totalCopies = book['total_copies'] as int? ?? 0;
      if (activeLoans >= totalCopies) {
        throw Exception('Não há exemplares disponíveis.');
      }
      loan.addAll({
        'id': ++_demoLoanSequence,
        'library_id': libraryId,
        'book_id': bookId,
        'user_id': readerId,
        'loan_date': DateTime(today.year, today.month, today.day)
            .toIso8601String()
            .substring(0, 10),
        'book_title': book['title'],
        'user_name': _demoReaders[readerIndex]['name'],
        'returned_at': null,
      });
      _demoLoans.add(loan);
      return Map<String, dynamic>.from(loan);
    }
    final returnPath = RegExp(r'^/loans/(\d+)/return$').firstMatch(path);
    if (method == 'POST' && returnPath != null) {
      _requireDemoLibrarian();
      final id = int.parse(returnPath.group(1)!);
      final loan = _demoLoans.firstWhere(
        (item) => item['id'] == id && item['library_id'] == libraryId,
        orElse: () =>
            throw Exception('Empréstimo não encontrado nesta biblioteca.'),
      );
      if (loan['returned_at'] != null) {
        throw Exception('Empréstimo já devolvido.');
      }
      loan['returned_at'] = DateTime.now().toIso8601String().substring(0, 10);
      return Map<String, dynamic>.from(loan);
    }
    if (path == '/auth/change-password' && method == 'POST') {
      final accounts = [..._demoAccounts, ..._demoReaders];
      final accountIndex = accounts.indexWhere((item) =>
          item['id'] == _user!['id'] && item['role'] == _user!['role']);
      if (accountIndex < 0) {
        throw Exception(
            'Este acesso demonstrativo não possui uma senha para alterar.');
      }
      final account = accounts[accountIndex];
      final values = Map<String, dynamic>.from(body as Map);
      if (account['_password'] != values['current_password']) {
        throw Exception('Senha atual incorreta.');
      }
      final newPassword = values['new_password'] as String?;
      if (newPassword == null ||
          newPassword.length < 10 ||
          newPassword.length > 128) {
        throw Exception('A senha deve ter entre 10 e 128 caracteres.');
      }
      account['_password'] = newPassword;
      return null;
    }

    throw Exception(
        'Esta operação não está disponível no modo de demonstração local.');
  }

  void _requireDemoLibrarian() {
    if (!isLibrarian) {
      throw Exception('Acesso restrito ao bibliotecário da instituição.');
    }
  }

  Map<String, dynamic> _publicDemoAccount(Map<String, dynamic> account) => {
        'id': account['id'],
        'name': account['name'],
        'email': account['email'],
        'role': account['role'],
        'active': true,
        'library_id': account['library_id'],
      };

  Map<String, dynamic> _demoBookWithAvailability(Map<String, dynamic> book) {
    final openLoans = _demoLoans.where((loan) =>
        loan['book_id'] == book['id'] &&
        loan['library_id'] == book['library_id'] &&
        loan['returned_at'] == null).length;
    final totalCopies = book['total_copies'] as int? ?? 0;
    final availableCopies = totalCopies - openLoans;
    return Map<String, dynamic>.from(book)
      ..['available_copies'] = availableCopies < 0 ? 0 : availableCopies;
  }

  dynamic _demoAdminRequest(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) {
    if (method == 'GET' && path == '/admin/library-requests') {
      final status = query?['status'] ?? 'pending';
      return _demoRequests
          .where((request) => request['status'] == status)
          .map((request) =>
              Map<String, dynamic>.from(request)..remove('_password'))
          .toList();
    }

    final decision = RegExp(
      r'^/admin/library-requests/(\d+)/(approve|reject)$',
    ).firstMatch(path);
    if (method == 'POST' && decision != null) {
      final id = int.parse(decision.group(1)!);
      final request = _demoRequests.firstWhere(
        (item) => item['id'] == id,
        orElse: () =>
            throw Exception('Solicitação de demonstração não encontrada.'),
      );
      final action = decision.group(2);
      if (request['status'] != 'pending') {
        throw Exception('Esta solicitação já foi analisada na demonstração.');
      }
      final approved = action == 'approve';
      int? libraryId;
      if (approved) {
        if (request['applicant_email'] == _user?['email']) {
          throw Exception(
              'O solicitante não pode aprovar a própria solicitação.');
        }
        if (_demoAccounts
            .any((account) => account['email'] == request['applicant_email'])) {
          throw Exception('Já existe uma conta demo com este e-mail.');
        }
        libraryId = ++_demoLibrarySequence;
        _demoLibraries.add({
          'id': libraryId,
          'name': request['institution_name'],
          'city': request['city'],
          'state': request['state'],
        });
        _demoAccounts.add({
          'id': ++_demoAccountSequence,
          'name': request['applicant_name'],
          'email': request['applicant_email'],
          '_password': request['_password'],
          'role': 'librarian',
          'library_id': libraryId,
        });
      }
      request['status'] = approved ? 'approved' : 'rejected';
      request['decision_reason'] =
          action == 'reject' && body is Map ? body['reason'] : null;
      request['decided_at'] = DateTime.now().toUtc().toIso8601String();
      request['resulting_library_id'] = libraryId;
      request.remove('_password');
      return Map<String, dynamic>.from(request);
    }

    throw Exception(
        'Esta tela não está disponível no modo de demonstração local.');
  }

  dynamic _decode(http.Response response) {
    dynamic data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      data = {'detail': 'Resposta inválida do servidor.'};
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final msg = data is Map ? data['detail']?.toString() : null;
      throw Exception(msg ?? 'Falha na comunicação (${response.statusCode}).');
    }
    return data;
  }
}
