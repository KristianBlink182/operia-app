import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({Key? key}) : super(key: key);

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  // Paleta Oficial Operia Q1 2026
  static const Color azulOperia = Color(0xFF0B2D4A);
  static const Color tealOperia = Color(0xFF0F9D8E);
  static const Color grisFondo = Color(0xFFF1F5F9);
  static const Color grisTexto = Color(0xFF6B7280);

  bool _isLoading = true;
  bool _isLoggedIn = false;
  bool _isLoginTab = true; // true = Login, false = Registro
  bool _obscurePassword = true;

  Map<String, dynamic>? _userData;

  // Controladores Login
  final TextEditingController _loginEmailCtrl = TextEditingController();
  final TextEditingController _loginPassCtrl = TextEditingController();

  // Controladores Registro
  final TextEditingController _regNameCtrl = TextEditingController();
  final TextEditingController _regEmailCtrl = TextEditingController();
  final TextEditingController _regPhoneCtrl = TextEditingController();
  final TextEditingController _regDniCtrl = TextEditingController();
  final TextEditingController _regPassCtrl = TextEditingController();
  String _regRole = 'broker';

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  @override
  void dispose() {
    _loginEmailCtrl.dispose();
    _loginPassCtrl.dispose();
    _regNameCtrl.dispose();
    _regEmailCtrl.dispose();
    _regPhoneCtrl.dispose();
    _regDniCtrl.dispose();
    _regPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkSession() async {
    final prefs = await SharedPreferences.getInstance();
    final rawUser = prefs.getString('operia_user_session');

    if (rawUser != null) {
      setState(() {
        _isLoggedIn = true;
        _userData = jsonDecode(rawUser);
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoggedIn = false;
        _userData = null;
        _isLoading = false;
      });
    }
  }

  Future<void> _executeLogin() async {
    final email = _loginEmailCtrl.text.trim();
    final password = _loginPassCtrl.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _showMessage('Ingresa tu correo y contraseña.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('https://operia.pe/api.php?action=login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('operia_user_session', jsonEncode(data['user']));

        setState(() {
          _isLoggedIn = true;
          _userData = data['user'];
        });

        _showMessage('¡Bienvenido a Operia!');
      } else {
        _showMessage(data['message'] ?? 'Credenciales no válidas.');
      }
    } catch (e) {
      _showMessage('No se pudo conectar con el servidor de Operia.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _executeRegister() async {
    final name = _regNameCtrl.text.trim();
    final email = _regEmailCtrl.text.trim();
    final phone = _regPhoneCtrl.text.trim();
    final dni = _regDniCtrl.text.trim();
    final password = _regPassCtrl.text.trim();

    if (name.isEmpty || email.isEmpty || phone.isEmpty || password.isEmpty) {
      _showMessage('Completa todos los campos obligatorios.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('https://operia.pe/api.php?action=register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'email': email,
          'phone': phone,
          'dni': dni,
          'role': _regRole,
          'password': password,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        _showMessage('Cuenta creada con éxito. Inicia sesión ahora.');
        setState(() {
          _isLoginTab = true;
          _loginEmailCtrl.text = email;
        });
      } else {
        _showMessage(data['message'] ?? 'No se pudo crear la cuenta.');
      }
    } catch (e) {
      _showMessage('Error de red al registrar.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('operia_user_session');

    setState(() {
      _isLoggedIn = false;
      _userData = null;
      _loginEmailCtrl.clear();
      _loginPassCtrl.clear();
    });

    _showMessage('Has cerrado sesión correctamente.');
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: azulOperia,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: grisFondo,
        body: Center(
          child: CircularProgressIndicator(color: azulOperia),
        ),
      );
    }

    return Scaffold(
      backgroundColor: grisFondo,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Text(
          _isLoggedIn ? 'Mi Perfil Corporativo' : 'Acceso Operia B2B',
          style: const TextStyle(
            color: azulOperia,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoggedIn ? _buildUserProfile() : _buildAuthForm(),
      ),
    );
  }

  Widget _buildUserProfile() {
    final name = _userData?['name'] ?? 'Usuario Operia';
    final email = _userData?['email'] ?? '-';
    final role = (_userData?['role'] ?? 'Broker').toString().toUpperCase();
    final phone = _userData?['phone'] ?? _userData?['whatsapp'] ?? 'No registrado';
    final dni = _userData?['dni'] ?? 'No registrado';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: azulOperia.withOpacity(0.1),
                  child: const Icon(Icons.business_center, size: 36, color: azulOperia),
                ),
                const SizedBox(height: 14),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: azulOperia,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: const TextStyle(fontSize: 14, color: grisTexto),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F6F4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'ROL: $role',
                    style: const TextStyle(
                      color: tealOperia,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _buildInfoRow(Icons.phone, 'Teléfono / WhatsApp', phone),
                const Divider(height: 24),
                _buildInfoRow(Icons.badge_outlined, 'DNI / RUC', dni),
                const Divider(height: 24),
                _buildInfoRow(Icons.verified_user_outlined, 'Verificación', 'Nivel 1 • Verificado'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout, color: Colors.white),
            label: const Text(
              'Cerrar Sesión',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: azulOperia, size: 22),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: grisTexto, fontSize: 12)),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: azulOperia,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAuthForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _isLoginTab = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: _isLoginTab ? azulOperia : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Iniciar Sesión',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _isLoginTab ? Colors.white : grisTexto,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _isLoginTab = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: !_isLoginTab ? azulOperia : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Crear Cuenta',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: !_isLoginTab ? Colors.white : grisTexto,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _isLoginTab ? _buildLoginFields() : _buildRegisterFields(),
        ],
      ),
    );
  }

  Widget _buildLoginFields() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _loginEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Correo Electrónico',
              prefixIcon: Icon(Icons.email_outlined, color: azulOperia),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _loginPassCtrl,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Contraseña',
              prefixIcon: const Icon(Icons.lock_outline, color: azulOperia),
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _executeLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: azulOperia,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text(
              'Ingresar a Operia',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterFields() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _regNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Nombre Completo o Empresa',
              prefixIcon: Icon(Icons.person_outline, color: azulOperia),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _regEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Correo Electrónico',
              prefixIcon: Icon(Icons.email_outlined, color: azulOperia),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _regPhoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'WhatsApp / Teléfono',
              prefixIcon: Icon(Icons.phone_outlined, color: azulOperia),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _regDniCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'DNI o RUC',
              prefixIcon: Icon(Icons.badge_outlined, color: azulOperia),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _regRole,
            decoration: const InputDecoration(
              labelText: 'Tipo de Perfil',
              prefixIcon: Icon(Icons.domain, color: azulOperia),
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'broker', child: Text('Agente / Broker Inmobiliario')),
              DropdownMenuItem(value: 'empresa', child: Text('Empresa / Corporación')),
              DropdownMenuItem(value: 'persona', child: Text('Propietario Independiente')),
            ],
            onChanged: (val) => setState(() => _regRole = val ?? 'broker'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _regPassCtrl,
            obscureText: _obscurePassword,
            decoration: const InputDecoration(
              labelText: 'Crear Contraseña',
              prefixIcon: Icon(Icons.lock_outline, color: azulOperia),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _executeRegister,
            style: ElevatedButton.styleFrom(
              backgroundColor: tealOperia,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text(
              'Registrarme en Operia',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}