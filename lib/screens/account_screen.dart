import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class AccountScreen extends StatefulWidget {
  final VoidCallback? onSessionChanged;
  const AccountScreen({super.key, this.onSessionChanged});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const Color azulOperia = Color(0xFF0B2D4A);
  static const Color tealOperia = Color(0xFF0F9D8E);
  static const Color tealClaro = Color(0xFFE6F6F4);
  static const Color grisFondo = Color(0xFFF1F5F9);
  static const Color grisTexto = Color(0xFF6B7280);

  bool _isLoading = true;
  Map<String, dynamic>? _user;
  bool _biometricAvailable = false;
  bool _faceIdEnabled = false;
  bool _canLoginWithFaceId = false;

  bool _isLoginTab = true;
  bool _submitting = false;
  bool _obscurePass = true;
  final _formKey = GlobalKey<FormState>();

  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _dniCtrl = TextEditingController();
  String _selectedRole = 'broker';

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    setState(() => _isLoading = true);
    final user = await AuthService.getCurrentUser();
    final bioAvail = await AuthService.isBiometricAvailable();
    final bioEnabled = await AuthService.isFaceIdEnabled();
    final canQuickBio = await AuthService.hasSavedBiometricCredentials();

    if (mounted) {
      setState(() {
        _user = user;
        _biometricAvailable = bioAvail;
        _faceIdEnabled = bioEnabled;
        _canLoginWithFaceId = canQuickBio;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    Map<String, dynamic> res;
    if (_isLoginTab) {
      res = await AuthService.login(_emailCtrl.text, _passCtrl.text);
    } else {
      res = await AuthService.register(
        name: _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passCtrl.text,
        phone: _phoneCtrl.text,
        role: _selectedRole,
        dni: _dniCtrl.text,
      );
    }

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      await _checkSession();
      widget.onSessionChanged?.call();
      _showSnack(_isLoginTab ? 'Bienvenido a OPERIA' : 'Cuenta B2B creada con éxito');
    } else {
      _showSnack(res['message'] ?? 'No se pudo completar la operación', isError: true);
    }
  }

  Future<void> _handleFaceIdLogin() async {
    setState(() => _submitting = true);
    final res = await AuthService.loginWithFaceId();
    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      await _checkSession();
      widget.onSessionChanged?.call();
      _showSnack('Sesión desbloqueada con Face ID');
    } else {
      _showSnack(res['message'] ?? 'No se pudo autenticar', isError: true);
    }
  }

  Future<void> _toggleFaceId(bool value) async {
    await AuthService.setFaceIdEnabled(value);
    setState(() => _faceIdEnabled = value);
    _showSnack(value ? 'Face ID activado para futuros ingresos' : 'Face ID desactivado');
  }

  Future<void> _handleLogout() async {
    await AuthService.logout();
    _passCtrl.clear();
    await _checkSession();
    widget.onSessionChanged?.call();
    _showSnack('Sesión cerrada');
  }

  void _showRecoverPasswordDialog() {
    final recEmailCtrl = TextEditingController(text: _emailCtrl.text);
    bool sending = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Recuperar Contraseña', style: TextStyle(fontWeight: FontWeight.w800, color: azulOperia)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Ingresa tu correo registrado y enviaremos una contraseña temporal a tu bandeja.',
                style: TextStyle(fontSize: 13, color: grisTexto),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: recEmailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: sending
                  ? null
                  : () async {
                      if (!recEmailCtrl.text.contains('@')) return;
                      setDlgState(() => sending = true);
                      final res = await AuthService.recoverPassword(recEmailCtrl.text);
                      if (ctx.mounted) Navigator.pop(ctx);
                      _showSnack(res['message'] ?? 'Solicitud procesada', isError: res['success'] != true);
                    },
              style: ElevatedButton.styleFrom(backgroundColor: tealOperia, foregroundColor: Colors.white),
              child: Text(sending ? 'Enviando...' : 'Enviar clave'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final currCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Cambiar Contraseña', style: TextStyle(fontWeight: FontWeight.w800, color: azulOperia)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Contraseña actual', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Nueva contraseña (mín. 6)', border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (newCtrl.text.length < 6) {
                        _showSnack('La nueva contraseña debe tener mínimo 6 caracteres', isError: true);
                        return;
                      }
                      setDlgState(() => saving = true);
                      final res = await AuthService.changePassword(
                        email: (_user?['email'] ?? '').toString(),
                        currentPassword: currCtrl.text,
                        newPassword: newCtrl.text,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      _showSnack(res['message'] ?? 'Listo', isError: res['success'] != true);
                    },
              style: ElevatedButton.styleFrom(backgroundColor: tealOperia, foregroundColor: Colors.white),
              child: Text(saving ? 'Guardando...' : 'Actualizar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: isError ? Colors.red[800] : tealOperia,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: grisFondo,
        body: Center(child: CircularProgressIndicator(color: tealOperia)),
      );
    }

    return Scaffold(
      backgroundColor: grisFondo,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _user != null ? 'Mi Perfil Corporativo' : 'Mi Cuenta B2B',
          style: const TextStyle(color: azulOperia, fontWeight: FontWeight.w900, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: _user != null ? _buildProfileView() : _buildAuthForm(),
    );
  }

  // ================= VISTA DE PERFIL LOGUEADO =================
  Widget _buildProfileView() {
    final rawName = (_user?['full_name'] ?? _user?['name'] ?? '').toString().trim();
    final displayName = rawName.isNotEmpty ? rawName : 'Usuario Operia';
    final email = (_user?['email'] ?? '').toString();
    final role = (_user?['role'] ?? 'persona').toString().toUpperCase();
    final rawPhone = (_user?['phone'] ?? _user?['whatsapp'] ?? '').toString().trim();
    final phone = rawPhone.isNotEmpty ? rawPhone : 'No registrado';
    final rawDni = (_user?['dni'] ?? _user?['ruc'] ?? '').toString().trim();
    final dni = rawDni.isNotEmpty ? rawDni : 'No registrado';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 36,
                  backgroundColor: Color(0xFFE8EDF1),
                  child: Icon(Icons.work, size: 32, color: azulOperia),
                ),
                const SizedBox(height: 14),
                Text(displayName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: azulOperia), textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text(email, style: const TextStyle(fontSize: 14, color: grisTexto)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(color: tealClaro, borderRadius: BorderRadius.circular(30)),
                  child: Text('ROL: $role', style: const TextStyle(color: tealOperia, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                _infoRow(Icons.phone_outlined, 'Teléfono / WhatsApp', phone),
                const Divider(),
                _infoRow(Icons.badge_outlined, 'DNI / RUC', dni),
                const Divider(),
                _infoRow(Icons.verified_user_outlined, 'Verificación', 'Nivel 1 · Verificado'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Seguridad: Face ID + Cambio de contraseña
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                if (_biometricAvailable) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.face, color: azulOperia),
                    title: const Text('Ingresar con Face ID', style: TextStyle(fontWeight: FontWeight.w700, color: azulOperia, fontSize: 15)),
                    subtitle: const Text('Desbloqueo biométrico rápido', style: TextStyle(fontSize: 12, color: grisTexto)),
                    activeColor: tealOperia,
                    value: _faceIdEnabled,
                    onChanged: _toggleFaceId,
                  ),
                  const Divider(height: 1),
                ],
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.lock_reset, color: azulOperia),
                  title: const Text('Cambiar mi contraseña', style: TextStyle(fontWeight: FontWeight.w700, color: azulOperia, fontSize: 15)),
                  trailing: const Icon(Icons.chevron_right, color: grisTexto),
                  onTap: _showChangePasswordDialog,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          ElevatedButton.icon(
            onPressed: _handleLogout,
            icon: const Icon(Icons.logout, color: Colors.white),
            label: const Text('Cerrar Sesión', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: azulOperia, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12, color: grisTexto)),
                Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: azulOperia)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================= FORMULARIO LOGIN / REGISTRO + FACE ID =================
  Widget _buildAuthForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _isLoginTab = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _isLoginTab ? azulOperia : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'INICIAR SESIÓN',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _isLoginTab ? Colors.white : grisTexto, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _isLoginTab = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: !_isLoginTab ? azulOperia : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'REGISTRARSE',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: !_isLoginTab ? Colors.white : grisTexto, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_isLoginTab) ...[
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: _inputDeco('Nombre completo o Empresa', Icons.person_outline),
                      validator: (v) => v!.trim().isEmpty ? 'Ingresa tu nombre' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: _inputDeco('WhatsApp / Teléfono', Icons.phone_outlined),
                      validator: (v) => v!.trim().isEmpty ? 'Ingresa tu WhatsApp' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _dniCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _inputDeco('DNI o RUC (opcional)', Icons.badge_outlined),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: _selectedRole,
                      decoration: _inputDeco('Tipo de Perfil', Icons.domain),
                      items: const [
                        DropdownMenuItem(value: 'broker', child: Text('Agente / Broker Inmobiliario')),
                        DropdownMenuItem(value: 'empresa', child: Text('Empresa / Corporación')),
                        DropdownMenuItem(value: 'persona', child: Text('Propietario Independiente')),
                      ],
                      onChanged: (val) => setState(() => _selectedRole = val ?? 'broker'),
                    ),
                    const SizedBox(height: 14),
                  ],

                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _inputDeco('Correo Electrónico', Icons.email_outlined),
                    validator: (v) => (v == null || !v.contains('@')) ? 'Ingresa un correo válido' : null,
                  ),
                  const SizedBox(height: 14),

                  TextFormField(
                    controller: _passCtrl,
                    obscureText: _obscurePass,
                    decoration: _inputDeco('Contraseña', Icons.lock_outline).copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePass ? Icons.visibility_off : Icons.visibility, color: grisTexto),
                        onPressed: () => setState(() => _obscurePass = !_obscurePass),
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 6) ? 'Mínimo 6 caracteres' : null,
                  ),

                  if (_isLoginTab) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _showRecoverPasswordDialog,
                        child: const Text('¿Olvidaste tu contraseña?', style: TextStyle(color: tealOperia, fontWeight: FontWeight.w700, fontSize: 13)),
                      ),
                    ),
                  ] else
                    const SizedBox(height: 20),

                  ElevatedButton(
                    onPressed: _submitting ? null : _handleSubmit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tealOperia,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _submitting
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text(
                            _isLoginTab ? 'INGRESAR A OPERIA' : 'REGISTRARME EN OPERIA',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                  ),

                  // Botón de Face ID en la pantalla de Login si ya está activado
                  if (_isLoginTab && _biometricAvailable && _canLoginWithFaceId) ...[
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _submitting ? null : _handleFaceIdLogin,
                      icon: const Icon(Icons.face, color: azulOperia),
                      label: const Text('INGRESAR CON FACE ID', style: TextStyle(fontWeight: FontWeight.w800, color: azulOperia)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: azulOperia, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDeco(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: azulOperia),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }
}