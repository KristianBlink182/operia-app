import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const String baseUrl = 'https://operia.pe/api.php';
  static final LocalAuthentication _localAuth = LocalAuthentication();

  // Iniciar Sesión
  static Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      final response = await http.post(
        Uri.parse('$baseUrl?action=login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'login',
          'email': cleanEmail,
          'password': password,
        }),
      );

      final data = jsonDecode(response.body);

      if (data['success'] == true) {
        final userObj = data['user'] ?? data['data'] ?? {'email': cleanEmail};
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_logged_in', true);
        await prefs.setString('user_data', jsonEncode(userObj));
        // Guardamos credenciales para desbloqueo rápido con Face ID si el usuario lo activa
        await prefs.setString('biometric_email', cleanEmail);
        await prefs.setString('biometric_pass', password);
        return {'success': true, 'user': userObj};
      } else {
        return {'success': false, 'message': data['message'] ?? 'Credenciales inválidas'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Error de conexión: $e'};
    }
  }

  // Registro B2B
  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String role,
    String? dni,
  }) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      final response = await http.post(
        Uri.parse('$baseUrl?action=register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'register',
          'name': name.trim(),
          'full_name': name.trim(),
          'email': cleanEmail,
          'password': password,
          'phone': phone.trim(),
          'role': role,
          'dni': dni ?? '',
        }),
      );

      final data = jsonDecode(response.body);

      if (data['success'] == true) {
        final userObj = data['user'] ?? data['data'] ?? {
          'name': name.trim(),
          'email': cleanEmail,
          'phone': phone.trim(),
          'role': role,
        };
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_logged_in', true);
        await prefs.setString('user_data', jsonEncode(userObj));
        await prefs.setString('biometric_email', cleanEmail);
        await prefs.setString('biometric_pass', password);
        return {'success': true, 'user': userObj};
      } else {
        return {'success': false, 'message': data['message'] ?? 'Error al registrar'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Error de conexión: $e'};
    }
  }

  // Cambiar contraseña del usuario logueado
  static Future<Map<String, dynamic>> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl?action=change_password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'change_password',
          'email': email.trim().toLowerCase(),
          'current_password': currentPassword,
          'new_password': newPassword,
        }),
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('biometric_pass', newPassword);
        return {'success': true, 'message': data['message'] ?? 'Contraseña actualizada con éxito'};
      }
      return {'success': false, 'message': data['message'] ?? 'No se pudo cambiar la contraseña'};
    } catch (e) {
      return {'success': false, 'message': 'Error de conexión: $e'};
    }
  }

  // Recuperar contraseña olvidada (envía clave temporal al correo)
  static Future<Map<String, dynamic>> recoverPassword(String email) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl?action=recover_password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'recover_password',
          'email': email.trim().toLowerCase(),
        }),
      );
      final data = jsonDecode(response.body);
      return {
        'success': data['success'] == true,
        'message': data['message'] ?? 'Si el correo existe, recibirás una clave temporal.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Error de conexión: $e'};
    }
  }

  // ================= FACE ID / BIOMETRÍA =================

  static Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isFaceIdEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('face_id_enabled') ?? false;
  }

  static Future<bool> hasSavedBiometricCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('face_id_enabled') ?? false;
    final email = prefs.getString('biometric_email') ?? '';
    final pass = prefs.getString('biometric_pass') ?? '';
    return enabled && email.isNotEmpty && pass.isNotEmpty;
  }

  static Future<void> setFaceIdEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('face_id_enabled', enabled);
  }

  static Future<Map<String, dynamic>> loginWithFaceId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString('biometric_email') ?? '';
      final pass = prefs.getString('biometric_pass') ?? '';

      if (email.isEmpty || pass.isEmpty) {
        return {'success': false, 'message': 'Inicia sesión primero con tu correo para activar Face ID.'};
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Usa Face ID para ingresar a tu cuenta de OPERIA',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );

      if (!authenticated) {
        return {'success': false, 'message': 'Autenticación cancelada.'};
      }

      return await login(email, pass);
    } catch (e) {
      return {'success': false, 'message': 'Error con Face ID: $e'};
    }
  }

  // Obtener sesión activa
  static Future<Map<String, dynamic>?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('is_logged_in') ?? false;
    if (!isLoggedIn) return null;

    final userDataStr = prefs.getString('user_data');
    if (userDataStr == null || userDataStr.isEmpty) return null;

    try {
      final decoded = jsonDecode(userDataStr);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  // Cerrar Sesión (mantiene la configuración de Face ID para volver a entrar con 1 toque)
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', false);
    await prefs.remove('user_data');
  }
}