import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const kYoutubeScope = 'https://www.googleapis.com/auth/youtube';

class YoutubeAuthException implements Exception {
  final String message;
  const YoutubeAuthException(this.message);
  @override
  String toString() => message;
}

abstract class YoutubeAuthProvider extends ChangeNotifier {
  YoutubeAuthProvider();

  bool get isSignedIn;
  String? get userEmail;
  bool get needsDesktopClientConfig => false;
  String get desktopClientId => '';
  String get desktopClientSecret => '';

  Future<void> init();
  Future<bool> signIn();
  Future<void> signOut();
  Future<String> getAccessToken({bool allowInteractive = true});
  Future<void> invalidateAndClear({bool clearRefresh = false});
  Future<void> configureDesktopClient({
    required String clientId,
    required String clientSecret,
  }) async {}

  factory YoutubeAuthProvider.create() {
    if (Platform.isAndroid || Platform.isIOS) {
      return AndroidGoogleAuthProvider();
    }
    return LinuxLoopbackAuthProvider();
  }
}

class AndroidGoogleAuthProvider extends YoutubeAuthProvider {
  bool _initialized = false;
  String? _cachedToken;

  @override
  bool get isSignedIn => _cachedToken != null && _cachedToken!.isNotEmpty;

  @override
  String? get userEmail => isSignedIn ? 'Cuenta Google autorizada (YouTube)' : null;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize();
    _initialized = true;
  }

  @override
  Future<void> init() async {
    try {
      await _ensureInitialized();
      // En google_sign_in v7, authorizationClient usa Google Play Services
      // directamente con el Android OAuth Client ID (paquete + SHA-1),
      // sin exigir serverClientId ni CredentialManager.
      final auth = await GoogleSignIn.instance.authorizationClient
          .authorizationForScopes(const [kYoutubeScope]);
      if (auth != null && auth.accessToken.isNotEmpty) {
        _cachedToken = auth.accessToken;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[CARLITOS_AUTH] Android silent auth: $e');
    }
  }

  @override
  Future<bool> signIn() async {
    await _ensureInitialized();
    try {
      final client = GoogleSignIn.instance.authorizationClient;
      final auth = await client.authorizationForScopes(const [kYoutubeScope]) ??
          await client.authorizeScopes(const [kYoutubeScope]);
      _cachedToken = auth.accessToken;
      notifyListeners();
      return _cachedToken != null && _cachedToken!.isNotEmpty;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return false;
      }
      debugPrint('[CARLITOS_AUTH] Android signIn error: $e');
      rethrow;
    } catch (e) {
      debugPrint('[CARLITOS_AUTH] Android signIn error: $e');
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await invalidateAndClear(clearRefresh: true);
  }

  @override
  Future<String> getAccessToken({bool allowInteractive = true}) async {
    await _ensureInitialized();
    if (_cachedToken != null && _cachedToken!.isNotEmpty) {
      return _cachedToken!;
    }

    final client = GoogleSignIn.instance.authorizationClient;
    var auth = await client.authorizationForScopes(const [kYoutubeScope]);
    if (auth == null && allowInteractive) {
      try {
        auth = await client.authorizeScopes(const [kYoutubeScope]);
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) {
          throw const YoutubeAuthException('Inicio de sesión cancelado');
        }
        rethrow;
      }
    }
    if (auth == null || auth.accessToken.isEmpty) {
      throw const YoutubeAuthException('No se obtuvo token de acceso de YouTube');
    }
    _cachedToken = auth.accessToken;
    notifyListeners();
    return _cachedToken!;
  }

  @override
  Future<void> invalidateAndClear({bool clearRefresh = false}) async {
    await _ensureInitialized();
    final oldToken = _cachedToken;
    _cachedToken = null;
    if (oldToken != null && oldToken.isNotEmpty) {
      try {
        await GoogleSignIn.instance.authorizationClient
            .clearAuthorizationToken(accessToken: oldToken);
      } catch (e) {
        debugPrint('[CARLITOS_AUTH] clearAuthorizationToken: $e');
      }
    }
    if (clearRefresh) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    notifyListeners();
  }
}

class LinuxLoopbackAuthProvider extends YoutubeAuthProvider {
  static const _envClientId = String.fromEnvironment('YT_DESKTOP_CLIENT_ID');
  static const _envClientSecret = String.fromEnvironment('YT_DESKTOP_CLIENT_SECRET');

  String _clientId = _envClientId;
  String _clientSecret = _envClientSecret;
  String? _accessToken;
  String? _refreshToken;
  DateTime? _expiresAt;
  String? _email;

  @override
  bool get isSignedIn => _refreshToken != null || _accessToken != null;

  @override
  String? get userEmail => _email;

  @override
  bool get needsDesktopClientConfig => _clientId.trim().isEmpty;

  @override
  String get desktopClientId => _clientId;

  @override
  String get desktopClientSecret => _clientSecret;

  Future<File> _tokenFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'yt_oauth.json'));
  }

  Future<void> _saveState() async {
    try {
      final file = await _tokenFile();
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      final payload = jsonEncode({
        'client_id': _clientId,
        'client_secret': _clientSecret,
        'access_token': _accessToken,
        'refresh_token': _refreshToken,
        'expires_at': _expiresAt?.toUtc().toIso8601String(),
        'email': _email,
      });
      final tmpFile = File('${file.path}.tmp');
      // Restrict permissions to owner-only BEFORE writing secrets (eliminates TOCTOU window).
      if (!await tmpFile.exists()) {
        await tmpFile.create();
      }
      if (Platform.isLinux || Platform.isMacOS) {
        await Process.run('chmod', ['600', tmpFile.path]);
      }
      await tmpFile.writeAsString(payload, flush: true);
      await tmpFile.rename(file.path);
    } catch (e) {
      debugPrint('[CARLITOS_AUTH] saveState error: $e');
    }
  }

  String _safeOAuthError(int statusCode, String rawBody) {
    try {
      final m = jsonDecode(rawBody);
      if (m is Map) {
        final code = (m['error'] ?? '').toString().trim();
        final desc = (m['error_description'] ?? '').toString().trim();
        final msg = [if (code.isNotEmpty) code, if (desc.isNotEmpty) desc].join(': ');
        if (msg.isNotEmpty) {
          return msg.length > 160 ? msg.substring(0, 160) : msg;
        }
      }
    } catch (_) {}
    return 'HTTP $statusCode';
  }

  @override
  Future<void> init() async {
    try {
      final file = await _tokenFile();
      if (!await file.exists()) return;
      final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final savedId = (data['client_id'] as String?)?.trim() ?? '';
      final savedSecret = (data['client_secret'] as String?)?.trim() ?? '';
      if (savedId.isNotEmpty) _clientId = savedId;
      if (savedSecret.isNotEmpty) _clientSecret = savedSecret;
      _accessToken = data['access_token'] as String?;
      _refreshToken = data['refresh_token'] as String?;
      final expStr = data['expires_at'] as String?;
      if (expStr != null) _expiresAt = DateTime.tryParse(expStr);
      _email = data['email'] as String?;
      notifyListeners();
    } catch (e) {
      debugPrint('[CARLITOS_AUTH] init error: $e');
    }
  }

  @override
  Future<void> configureDesktopClient({
    required String clientId,
    required String clientSecret,
  }) async {
    _clientId = clientId.trim();
    _clientSecret = clientSecret.trim();
    await _saveState();
    notifyListeners();
  }

  @override
  Future<bool> signIn() async {
    if (_clientId.trim().isEmpty) {
      throw const YoutubeAuthException(
        'Configura tu Desktop Client ID de Google Cloud en Ajustes primero',
      );
    }

    final verifier = _randomUrlSafe(64);
    final challenge = base64UrlEncode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');
    final state = _randomUrlSafe(24);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = 'http://127.0.0.1:${server.port}';
    final codeCompleter = Completer<String?>();

    final sub = server.listen((request) async {
      // Ignore secondary browser requests like /favicon.ico without aborting the OAuth flow.
      if (request.uri.path != '/') {
        request.response
          ..statusCode = HttpStatus.notFound
          ..write('Not Found');
        await request.response.close();
        return;
      }
      final qp = request.uri.queryParameters;
      if (qp['state'] == state && qp.containsKey('code')) {
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.html
          ..write(
            '<html><body style="background:#0c0f14;color:#f5f5f5;font-family:sans-serif;text-align:center;padding:48px">'
            '<h2>Autorizacion completada</h2>'
            '<p>Ya puedes cerrar esta pestana y volver a The Final Music.</p>'
            '</body></html>',
          );
        await request.response.close();
        if (!codeCompleter.isCompleted) codeCompleter.complete(qp['code']);
      } else {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.html
          ..write('<html><body>Error de autorizacion OAuth.</body></html>');
        await request.response.close();
        if (!codeCompleter.isCompleted) codeCompleter.complete(null);
      }
    });

    try {
      final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': _clientId.trim(),
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': '$kYoutubeScope https://www.googleapis.com/auth/userinfo.email',
        'access_type': 'offline',
        'prompt': 'consent',
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'state': state,
      });

      await Process.run('xdg-open', [authUri.toString()]);

      final code = await codeCompleter.future.timeout(
        const Duration(minutes: 3),
        onTimeout: () => null,
      );
      if (code == null || code.isEmpty) {
        return false;
      }

      final tokenBody = <String, String>{
        'client_id': _clientId.trim(),
        if (_clientSecret.trim().isNotEmpty) 'client_secret': _clientSecret.trim(),
        'code': code,
        'code_verifier': verifier,
        'grant_type': 'authorization_code',
        'redirect_uri': redirectUri,
      };
      final tokenResp = await http
          .post(
            Uri.parse('https://oauth2.googleapis.com/token'),
            headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
            body: tokenBody,
          )
          .timeout(const Duration(seconds: 12));

      if (tokenResp.statusCode != 200) {
        throw YoutubeAuthException(
          'Error OAuth (${tokenResp.statusCode}): ${_safeOAuthError(tokenResp.statusCode, tokenResp.body)}',
        );
      }

      final tokenJson = jsonDecode(tokenResp.body) as Map<String, dynamic>;
      _accessToken = tokenJson['access_token'] as String?;
      final newRefresh = tokenJson['refresh_token'] as String?;
      if (newRefresh != null && newRefresh.isNotEmpty) {
        _refreshToken = newRefresh;
      }
      final expiresIn = (tokenJson['expires_in'] as num?)?.toInt() ?? 3500;
      _expiresAt = DateTime.now().toUtc().add(Duration(seconds: expiresIn));

      if (_accessToken != null) {
        _email = await _fetchEmail(_accessToken!);
      }
      await _saveState();
      notifyListeners();
      return _accessToken != null && _accessToken!.isNotEmpty;
    } finally {
      await sub.cancel();
      await server.close(force: true);
    }
  }

  Future<String?> _fetchEmail(String token) async {
    try {
      final r = await http
          .get(
            Uri.parse('https://www.googleapis.com/oauth2/v2/userinfo'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final m = jsonDecode(r.body) as Map<String, dynamic>;
        return m['email'] as String?;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> signOut() async {
    final tokenToRevoke = _refreshToken ?? _accessToken;
    if (tokenToRevoke != null && tokenToRevoke.isNotEmpty) {
      try {
        await http
            .post(
              Uri.parse('https://oauth2.googleapis.com/revoke'),
              headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
              body: {'token': tokenToRevoke},
            )
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        // Best-effort revocation; proceed with local cleanup if offline.
      }
    }
    _accessToken = null;
    _refreshToken = null;
    _expiresAt = null;
    _email = null;
    await _saveState();
    notifyListeners();
  }

  @override
  Future<String> getAccessToken({bool allowInteractive = true}) async {
    if (_accessToken != null &&
        _expiresAt != null &&
        _expiresAt!.isAfter(DateTime.now().toUtc().add(const Duration(seconds: 60)))) {
      return _accessToken!;
    }

    if (_refreshToken != null && _refreshToken!.isNotEmpty && _clientId.isNotEmpty) {
      try {
        final resp = await http
            .post(
              Uri.parse('https://oauth2.googleapis.com/token'),
              headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
              body: {
                'client_id': _clientId.trim(),
                if (_clientSecret.trim().isNotEmpty) 'client_secret': _clientSecret.trim(),
                'refresh_token': _refreshToken!,
                'grant_type': 'refresh_token',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          _accessToken = data['access_token'] as String?;
          final expiresIn = (data['expires_in'] as num?)?.toInt() ?? 3500;
          _expiresAt = DateTime.now().toUtc().add(Duration(seconds: expiresIn));
          await _saveState();
          if (_accessToken != null && _accessToken!.isNotEmpty) {
            return _accessToken!;
          }
        } else if (resp.body.contains('invalid_grant') || resp.statusCode == 400 || resp.statusCode == 401) {
          debugPrint('[CARLITOS_AUTH] Refresh token expired/invalid_grant -> clearing');
          await invalidateAndClear(clearRefresh: true);
        }
      } catch (e) {
        debugPrint('[CARLITOS_AUTH] Refresh error: $e');
      }
    }

    if (!allowInteractive) {
      throw const YoutubeAuthException('Sesión expirada — inicia sesión de nuevo');
    }
    final ok = await signIn();
    if (!ok || _accessToken == null || _accessToken!.isEmpty) {
      throw const YoutubeAuthException('Autorización cancelada o fallida');
    }
    return _accessToken!;
  }

  @override
  Future<void> invalidateAndClear({bool clearRefresh = false}) async {
    _accessToken = null;
    _expiresAt = null;
    if (clearRefresh) {
      _refreshToken = null;
      _email = null;
    }
    await _saveState();
    notifyListeners();
  }

  String _randomUrlSafe(int length) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final rng = Random.secure();
    return List.generate(length, (_) => chars[rng.nextInt(chars.length)]).join();
  }
}
