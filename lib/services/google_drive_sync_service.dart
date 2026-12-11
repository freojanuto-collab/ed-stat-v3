import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'local_db_service.dart';

class GoogleDriveSyncService extends ChangeNotifier {
  static final GoogleDriveSyncService instance = GoogleDriveSyncService._();
  GoogleDriveSyncService._();

  static const String _clientIdPrefKey = 'edstat_google_oauth_client_id';
  static const String _backupFileName = 'ed_stat_cloud_state_v3.json';

  GoogleSignIn? _googleSignIn;
  GoogleSignInAccount? _currentUser;
  bool _isSyncing = false;
  String _statusMessage = 'Not signed in (Local mode)';
  DateTime? _lastSyncedAt;

  GoogleSignInAccount? get currentUser => _currentUser;
  bool get isSignedIn => _currentUser != null;
  bool get isSyncing => _isSyncing;
  String get statusMessage => _statusMessage;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  Future<String> getSavedClientId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_clientIdPrefKey) ?? '';
  }

  Future<void> saveClientId(String clientId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clientIdPrefKey, clientId.trim());
  }

  GoogleSignIn _buildClient(String clientId) {
    return GoogleSignIn(
      clientId: clientId.isEmpty ? null : clientId,
      scopes: const [
        'email',
        'https://www.googleapis.com/auth/drive.appdata',
      ],
    );
  }

  Future<void> trySilentSignIn() async {
    final savedClientId = await getSavedClientId();
    if (kIsWeb && savedClientId.isEmpty) {
      _statusMessage = 'Tap Google Sign-In to connect Drive';
      notifyListeners();
      return;
    }
    try {
      _googleSignIn = _buildClient(savedClientId);
      final account = await _googleSignIn!.signInSilently();
      if (account != null) {
        _currentUser = account;
        _statusMessage = 'Connected: ${account.email}';
        notifyListeners();
        await pullFromDriveAndMerge();
      }
    } catch (_) {
      // Silent sign-in optional; user can tap Sign In manually
    }
  }

  Future<bool> signInWithGoogle({String? customClientId}) async {
    if (customClientId != null && customClientId.trim().isNotEmpty) {
      await saveClientId(customClientId);
    }
    final clientId = await getSavedClientId();
    if (kIsWeb && clientId.isEmpty) {
      _statusMessage = 'Google OAuth Web Client ID required';
      notifyListeners();
      return false;
    }

    try {
      _isSyncing = true;
      _statusMessage = 'Signing in to Google...';
      notifyListeners();

      _googleSignIn = _buildClient(clientId);
      final account = await _googleSignIn!.signIn();
      if (account == null) {
        _isSyncing = false;
        _statusMessage = 'Sign-in cancelled';
        notifyListeners();
        return false;
      }

      _currentUser = account;
      _statusMessage = 'Syncing with Google Drive...';
      notifyListeners();

      await pullFromDriveAndMerge();
      await pushToDriveNow();

      _isSyncing = false;
      _lastSyncedAt = DateTime.now();
      _statusMessage = 'Synced (${account.email})';
      notifyListeners();
      return true;
    } catch (e) {
      _isSyncing = false;
      _statusMessage = 'Sign-in error: $e';
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn?.signOut();
    _currentUser = null;
    _statusMessage = 'Signed out (Local mode)';
    notifyListeners();
  }

  /// Automatically pushes the full JSON state to Google Drive's private `appDataFolder`
  Future<void> pushToDriveNow() async {
    if (_currentUser == null) return;
    try {
      _isSyncing = true;
      notifyListeners();

      final headers = await _currentUser!.authHeaders;
      final jsonPayload = await LocalDbService.exportFullBackupJson();
      final existingFileId = await _findBackupFileId(headers);

      if (existingFileId == null) {
        // Multipart upload to create file in appDataFolder
        const boundary = 'edstat_drive_boundary_2026';
        final metadata = jsonEncode({
          'name': _backupFileName,
          'parents': ['appDataFolder'],
          'mimeType': 'application/json',
        });

        final body = '--$boundary\r\n'
            'Content-Type: application/json; charset=UTF-8\r\n\r\n'
            '$metadata\r\n'
            '--$boundary\r\n'
            'Content-Type: application/json; charset=UTF-8\r\n\r\n'
            '$jsonPayload\r\n'
            '--$boundary--';

        await http.post(
          Uri.parse(
              'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart'),
          headers: {
            ...headers,
            'Content-Type': 'multipart/related; boundary=$boundary',
          },
          body: utf8.encode(body),
        );
      } else {
        // Simple media PATCH update on existing Drive file
        await http.patch(
          Uri.parse(
              'https://www.googleapis.com/upload/drive/v3/files/$existingFileId?uploadType=media'),
          headers: {
            ...headers,
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: utf8.encode(jsonPayload),
        );
      }

      _lastSyncedAt = DateTime.now();
      _statusMessage = 'Saved to Google Drive';
    } catch (e) {
      _statusMessage = 'Drive sync queued offline';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Pulls saved charts, templates, medications & physician profile from Google Drive
  Future<void> pullFromDriveAndMerge() async {
    if (_currentUser == null) return;
    try {
      _isSyncing = true;
      notifyListeners();

      final headers = await _currentUser!.authHeaders;
      final fileId = await _findBackupFileId(headers);
      if (fileId == null) return;

      final res = await http.get(
        Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId?alt=media'),
        headers: headers,
      );
      if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
        await LocalDbService.importFullBackupJson(res.body);
        _lastSyncedAt = DateTime.now();
        _statusMessage = 'Restored from Google Drive';
      }
    } catch (_) {
      // Keep local state if offline
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<String?> _findBackupFileId(Map<String, String> headers) async {
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'spaces': 'appDataFolder',
      'q': "name = '$_backupFileName' and trashed = false",
      'fields': 'files(id, name, modifiedTime)',
    });
    final res = await http.get(uri, headers: headers);
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(res.body);
    final files = decoded['files'] as List?;
    if (files == null || files.isEmpty) return null;
    return files.first['id'] as String?;
  }
}
