import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'screens/account_screen.dart';
import 'services/auth_service.dart';

void main() {
  runApp(const OperiaApp());
}

const Color kOperiaBlue = Color(0xFF0B2D4A);
const Color kOperiaDark = Color(0xFF071D30);
const Color kOperiaTeal = Color(0xFF0F9D8E);
const Color kOperiaTealLight = Color(0xFFE6F6F4);
const Color kOperiaBg = Color(0xFFF1F5F9);
const Color kOperiaGray = Color(0xFF6B7280);

// Caché en memoria para imágenes Base64 (evita decodificar en cada scroll)
final Map<String, Uint8List> _base64ImageCache = {};

class OperiaApp extends StatelessWidget {
  const OperiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OPERIA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: kOperiaBg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kOperiaBlue,
          primary: kOperiaBlue,
          secondary: kOperiaTeal,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: kOperiaBlue,
          elevation: 0,
          centerTitle: true,
        ),
      ),
      home: const BiometricGate(child: MainShell()),
    );
  }
}

// ============================================================================
// PANTALLA DE BLOQUEO AUTOMÁTICO CON FACE ID AL ABRIR EL APP (ESTILO BANCA)
// ============================================================================

class BiometricGate extends StatefulWidget {
  final Widget child;
  const BiometricGate({super.key, required this.child});

  @override
  State<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends State<BiometricGate> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _checking = true;
  bool _locked = false;
  String _statusText = 'Verificando seguridad...';

  @override
  void initState() {
    super.initState();
    _checkBiometricLock();
  }

  Future<void> _checkBiometricLock() async {
    try {
      final user = await AuthService.getCurrentUser();
      final faceEnabled = await AuthService.isFaceIdEnabled();

      if (user != null && faceEnabled) {
        if (mounted) {
          setState(() {
            _checking = false;
            _locked = true;
            _statusText = 'Escanea tu rostro para desbloquear OPERIA';
          });
        }
        await _authenticateNow();
      } else {
        if (mounted) {
          setState(() {
            _checking = false;
            _locked = false;
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _checking = false;
          _locked = false;
        });
      }
    }
  }

  Future<void> _authenticateNow() async {
    try {
      final ok = await _localAuth.authenticate(
        localizedReason: 'Usa Face ID para acceder a tu cuenta corporativa de OPERIA',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (ok && mounted) {
        setState(() => _locked = false);
      } else if (mounted) {
        setState(() => _statusText = 'Autenticación requerida para continuar');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _statusText = 'Toca el botón para intentar nuevamente con Face ID');
      }
    }
  }

  Future<void> _exitToGuest() async {
    await AuthService.logout();
    if (mounted) {
      setState(() => _locked = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        backgroundColor: kOperiaDark,
        body: Center(child: CircularProgressIndicator(color: kOperiaTeal)),
      );
    }

    if (!_locked) return widget.child;

    return Scaffold(
      backgroundColor: kOperiaDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(
                    'https://operia.pe/img/logo.jpg',
                    height: 64,
                    errorBuilder: (_, __, ___) => const Text(
                      'OPERIA',
                      style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 36),
              const Icon(Icons.face, size: 72, color: kOperiaTeal),
              const SizedBox(height: 18),
              const Text(
                'SESIÓN PROTEGIDA',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1.2),
              ),
              const SizedBox(height: 8),
              Text(
                _statusText,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _authenticateNow,
                icon: const Icon(Icons.face),
                label: const Text('DESBLOQUEAR CON FACE ID', style: TextStyle(fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kOperiaTeal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: _exitToGuest,
                child: const Text(
                  'Cerrar sesión e ingresar con correo y clave',
                  style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// UTILIDADES GLOBALES: IMÁGENES CON CACHÉ, WHATSAPP Y MAPAS
// ============================================================================

String extractBestPhoto(Map<String, dynamic> item) {
  final candidates = [
    item['cover_image'],
    item['image'],
    item['photo'],
    item['thumbnail'],
  ];

  for (final c in candidates) {
    if (c != null && c.toString().trim().isNotEmpty && c.toString() != 'null') {
      return c.toString().trim();
    }
  }

  final imgs = item['images'];
  if (imgs is List && imgs.isNotEmpty) {
    return imgs.first.toString().trim();
  }
  if (imgs is String && imgs.trim().startsWith('[')) {
    try {
      final list = json.decode(imgs);
      if (list is List && list.isNotEmpty) {
        return list.first.toString().trim();
      }
    } catch (_) {}
  }
  return '';
}

Widget buildSmartPropertyImage(String rawPhoto, {double height = 190, String? cacheKey}) {
  final photo = rawPhoto.trim();

  Widget fallback() => Container(
        height: height,
        width: double.infinity,
        color: const Color(0xFFE8EDF1),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.warehouse_outlined, size: 42, color: kOperiaGray),
            SizedBox(height: 6),
            Text(
              'OPERIA Industrial & Comercial',
              style: TextStyle(color: kOperiaGray, fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ],
        ),
      );

  if (photo.isEmpty) return fallback();

  // Caso 1: Base64 con caché en RAM (60fps sin trabarse)
  if (photo.startsWith('data:image')) {
    try {
      final key = cacheKey ?? '${photo.length}_${photo.substring(0, 40)}';
      Uint8List? bytes = _base64ImageCache[key];
      if (bytes == null) {
        final parts = photo.split(',');
        if (parts.length > 1) {
          final cleanBase64 = parts.last.replaceAll(RegExp(r'\s+'), '');
          bytes = base64Decode(cleanBase64);
          _base64ImageCache[key] = bytes;
        }
      }
      if (bytes != null) {
        return Image.memory(
          bytes,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => fallback(),
        );
      }
    } catch (_) {
      return fallback();
    }
  }

  // Caso 2: URL externa o ruta relativa de operia.pe
  String finalUrl = photo;
  if (!photo.startsWith('http')) {
    final cleaned = photo.startsWith('/') ? photo.substring(1) : photo;
    finalUrl = 'https://operia.pe/$cleaned';
  }

  return Image.network(
    finalUrl,
    height: height,
    width: double.infinity,
    fit: BoxFit.cover,
    loadingBuilder: (context, child, progress) {
      if (progress == null) return child;
      return Container(
        height: height,
        width: double.infinity,
        color: const Color(0xFFE8EDF1),
        child: const Center(child: CircularProgressIndicator(color: kOperiaTeal, strokeWidth: 2)),
      );
    },
    errorBuilder: (_, __, ___) => fallback(),
  );
}

Future<void> openWhatsApp(BuildContext context, String rawPhone, String message) async {
  String digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) digits = '51973703298';
  if (digits.length == 9) digits = '51$digits';

  final uri = Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(message)}');
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } else if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo abrir WhatsApp en este dispositivo.')),
    );
  }
}

Future<void> openMapsNavigation(BuildContext context, Map<String, dynamic> item) async {
  final lat = item['latitude'] ?? item['lat'];
  final lng = item['longitude'] ?? item['lng'];
  final district = (item['district'] ?? 'Lima').toString();

  final query = (lat != null && lng != null && lat.toString().isNotEmpty && lat.toString() != '0')
      ? '$lat,$lng'
      : '$district, Lima, Peru';

  final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}');
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } else if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo abrir Mapas.')),
    );
  }
}

// ============================================================================
// CONTENEDOR PRINCIPAL (4 PESTAÑAS + SINCRONIZACIÓN DE SESIÓN EN VIVO)
// ============================================================================

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  int _authVersion = 0;

  void _refreshAuthEverywhere() {
    setState(() => _authVersion++);
  }

  void _goToAccountTab() {
    setState(() => _currentIndex = 3);
  }

  void _openPublishSheet() async {
    final user = await AuthService.getCurrentUser();
    if (!mounted) return;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Inicia sesión en Mi Cuenta para publicar activos o requerimientos.'),
          backgroundColor: kOperiaBlue,
        ),
      );
      _goToAccountTab();
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => PublishActionSheet(user: user),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          ExploreScreen(authVersion: _authVersion, onRequestLogin: _goToAccountTab),
          BuscoScreen(onRequestLogin: _goToAccountTab),
          const PropAIScreen(),
          AccountScreen(onSessionChanged: _refreshAuthEverywhere),
        ],
      ),
      floatingActionButton: _currentIndex == 3
          ? null
          : FloatingActionButton.extended(
              onPressed: _openPublishSheet,
              backgroundColor: kOperiaBlue,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Publicar', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (idx) {
          setState(() => _currentIndex = idx);
          if (idx == 0) _refreshAuthEverywhere();
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: kOperiaTeal,
        unselectedItemColor: kOperiaGray,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.domain), label: 'Explorar'),
          BottomNavigationBarItem(icon: Icon(Icons.handshake_outlined), label: 'BUSCO 50/50'),
          BottomNavigationBarItem(icon: Icon(Icons.auto_awesome_outlined), label: 'PropAI'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Mi Cuenta'),
        ],
      ),
    );
  }
}

// ============================================================================
// PESTAÑA 1: EXPLORAR (BUSCADOR + FILTROS + FAVORITOS + TIMEOUT + DETALLE)
// ============================================================================

class ExploreScreen extends StatefulWidget {
  final int authVersion;
  final VoidCallback onRequestLogin;
  const ExploreScreen({super.key, required this.authVersion, required this.onRequestLogin});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  List<dynamic> _properties = [];
  Set<String> _favoriteIds = {};
  bool _isLoading = true;
  String? _errorMsg;
  bool _isLoggedIn = false;

  String _selectedDistrict = 'Todos';
  String _selectedOp = 'all'; // all, rent, sale, fav
  final _searchCtrl = TextEditingController();

  final List<String> _poles = [
    'Todos',
    'Lurín',
    'Callao',
    'Ventanilla',
    'Ate',
    'Chancay',
    'Chilca',
  ];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authVersion != widget.authVersion) {
      _refreshSessionOnly();
    }
  }

  Future<void> _refreshSessionOnly() async {
    final user = await AuthService.getCurrentUser();
    if (mounted) {
      setState(() => _isLoggedIn = user != null);
    }
  }

  Future<void> _loadAll() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMsg = null;
      });
    }

    final user = await AuthService.getCurrentUser();
    final prefs = await SharedPreferences.getInstance();
    final savedFavs = prefs.getStringList('operia_favorites') ?? [];
    _isLoggedIn = user != null;
    _favoriteIds = savedFavs.toSet();

    try {
      final response = await http
          .get(Uri.parse('https://operia.pe/api.php?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 22));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map && decoded['success'] == true && decoded['data'] is List) {
          _properties = decoded['data'];
        } else if (decoded is List) {
          _properties = decoded;
        } else {
          _errorMsg = 'No se recibieron activos válidos del servidor.';
        }
      } else {
        _errorMsg = 'Servidor respondió código ${response.statusCode}.';
      }
    } on TimeoutException {
      _errorMsg = 'La conexión demoró demasiado. Revisa tu señal e intenta nuevamente.';
    } catch (e) {
      _errorMsg = 'No se pudo conectar con operia.pe. Toca Reintentar.';
      debugPrint('Error cargando propiedades: $e');
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (_favoriteIds.contains(id)) {
        _favoriteIds.remove(id);
      } else {
        _favoriteIds.add(id);
      }
    });
    await prefs.setStringList('operia_favorites', _favoriteIds.toList());
  }

  List<dynamic> get _filteredProperties {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _properties.where((item) {
      final id = (item['id'] ?? '').toString();
      final op = (item['listing_type'] ?? '').toString().toLowerCase();
      final d = (item['district'] ?? '').toString().toLowerCase();
      final t = (item['title'] ?? '').toString().toLowerCase();
      final z = (item['zoning'] ?? '').toString().toLowerCase();

      if (_selectedOp == 'rent' && op != 'rent') return false;
      if (_selectedOp == 'sale' && op != 'sale') return false;
      if (_selectedOp == 'fav' && !_favoriteIds.contains(id)) return false;

      if (_selectedDistrict != 'Todos') {
        final target = _selectedDistrict.toLowerCase();
        if (!d.contains(target) && !t.contains(target)) return false;
      }

      if (q.isNotEmpty) {
        if (!t.contains(q) && !d.contains(q) && !z.contains(q)) return false;
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredProperties;

    return Scaffold(
      appBar: AppBar(
        title: Image.network(
          'https://operia.pe/img/logo.jpg',
          height: 36,
          errorBuilder: (_, __, ___) => const Text(
            'OPERIA',
            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: kOperiaBlue),
            onPressed: _loadAll,
          ),
        ],
      ),
      body: Column(
        children: [
          // Buscador + filtros de operación
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Buscar almacén, distrito, zonificación...',
                    hintStyle: const TextStyle(fontSize: 13, color: kOperiaGray),
                    prefixIcon: const Icon(Icons.search, color: kOperiaBlue, size: 20),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: kOperiaBg,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _opTab('Todos', 'all'),
                    const SizedBox(width: 6),
                    _opTab('Alquiler', 'rent'),
                    const SizedBox(width: 6),
                    _opTab('Venta', 'sale'),
                    const SizedBox(width: 6),
                    _opTab('Favoritos (${_favoriteIds.length})', 'fav'),
                  ],
                ),
              ],
            ),
          ),

          // Polos industriales
          Container(
            color: Colors.white,
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              itemCount: _poles.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final pole = _poles[index];
                final active = _selectedDistrict == pole;
                return ChoiceChip(
                  label: Text(pole),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedDistrict = pole),
                  selectedColor: kOperiaBlue,
                  backgroundColor: kOperiaBg,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : kOperiaBlue,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),

          // Contenido principal
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadAll,
              color: kOperiaTeal,
              child: _isLoading
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: kOperiaTeal),
                          SizedBox(height: 12),
                          Text('Cargando activos B2B...', style: TextStyle(color: kOperiaGray, fontSize: 13)),
                        ],
                      ),
                    )
                  : _errorMsg != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.wifi_off, size: 48, color: kOperiaGray),
                                const SizedBox(height: 12),
                                Text(_errorMsg!, textAlign: TextAlign.center, style: const TextStyle(color: kOperiaBlue, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: _loadAll,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('REINTENTAR'),
                                  style: ElevatedButton.styleFrom(backgroundColor: kOperiaTeal, foregroundColor: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        )
                      : list.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 100),
                                Center(
                                  child: Text(
                                    'No se encontraron activos con estos filtros.',
                                    style: TextStyle(color: kOperiaGray, fontSize: 14),
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 95),
                              itemCount: list.length,
                              itemBuilder: (context, index) {
                                final item = Map<String, dynamic>.from(list[index]);
                                return _buildPropertyCard(item);
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _opTab(String label, String key) {
    final active = _selectedOp == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedOp = key),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: active ? kOperiaTeal : kOperiaBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : kOperiaBlue,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPropertyCard(Map<String, dynamic> item) {
    final id = (item['id'] ?? '').toString();
    final isFav = _favoriteIds.contains(id);
    final isRent = (item['listing_type'] ?? '').toString().toLowerCase() == 'rent';
    final price = double.tryParse((item['price_usd'] ?? '0').toString()) ?? 0;
    final photo = extractBestPhoto(item);
    final area = (item['total_area_m2'] ?? '-').toString();
    final height = (item['clear_height_m'] ?? '-').toString();
    final zoning = (item['zoning'] ?? 'I-2').toString();

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: Colors.white,
      elevation: 1.5,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PropertyDetailScreen(
                item: item,
                isLoggedIn: _isLoggedIn,
                onRequestLogin: () {
                  Navigator.pop(context);
                  widget.onRequestLogin();
                },
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                buildSmartPropertyImage(photo, height: 190, cacheKey: 'prop_$id'),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isRent ? kOperiaBlue : kOperiaTeal,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isRent ? 'ALQUILER' : 'VENTA',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: CircleAvatar(
                    backgroundColor: Colors.white.withOpacity(0.92),
                    radius: 18,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        isFav ? Icons.favorite : Icons.favorite_border,
                        color: isFav ? Colors.redAccent : kOperiaBlue,
                        size: 20,
                      ),
                      onPressed: () => _toggleFavorite(id),
                    ),
                  ),
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 15, color: kOperiaTeal),
                          const SizedBox(width: 4),
                          Text(
                            (item['district'] ?? 'Lima').toString(),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kOperiaGray),
                          ),
                        ],
                      ),
                      _isLoggedIn
                          ? Text(
                              '\$ ${price.toStringAsFixed(0)} USD${isRent ? '/mes' : ''}',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: kOperiaBlue),
                            )
                          : GestureDetector(
                              onTap: widget.onRequestLogin,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: kOperiaTealLight, borderRadius: BorderRadius.circular(6)),
                                child: const Row(
                                  children: [
                                    Icon(Icons.lock_outline, size: 13, color: kOperiaBlue),
                                    SizedBox(width: 4),
                                    Text('Inicia sesión para ver precio', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: kOperiaBlue)),
                                  ],
                                ),
                              ),
                            ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    (item['title'] ?? 'Activo Industrial B2B').toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: kOperiaBlue),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _specPill('Área: $area m²', kOperiaBlue),
                      _specPill('Altura: ${height}m', kOperiaBlue),
                      _specPill('Zonif: $zoning', kOperiaTeal),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _specPill(String text, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(color: kOperiaBg, borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textColor)),
    );
  }
}

// ============================================================================
// FICHA TÉCNICA NATIVA + CÓMO LLEGAR (MAPS) + COMPARTIR + WHATSAPP
// ============================================================================

class PropertyDetailScreen extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool isLoggedIn;
  final VoidCallback onRequestLogin;

  const PropertyDetailScreen({
    super.key,
    required this.item,
    required this.isLoggedIn,
    required this.onRequestLogin,
  });

  @override
  Widget build(BuildContext context) {
    final id = (item['id'] ?? '').toString();
    final isRent = (item['listing_type'] ?? '').toString().toLowerCase() == 'rent';
    final price = double.tryParse((item['price_usd'] ?? '0').toString()) ?? 0;
    final photo = extractBestPhoto(item);
    final title = (item['title'] ?? 'Activo Industrial OPERIA').toString();
    final district = (item['district'] ?? 'Lima').toString();
    final desc = (item['description_es'] ?? item['description'] ?? 'Activo verificado disponible para operación industrial o comercial.').toString();
    final phone = (item['phone'] ?? item['contact_phone'] ?? item['owner_phone'] ?? '51973703298').toString();

    return Scaffold(
      appBar: AppBar(
        title: const Text('FICHA TÉCNICA B2B', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Compartir por WhatsApp',
            icon: const Icon(Icons.share_outlined, color: kOperiaBlue),
            onPressed: () {
              final shareMsg = 'Mira este activo B2B en OPERIA:\n'
                  '$title\n'
                  'Distrito: $district | Área: ${item['total_area_m2'] ?? '-'} m²\n'
                  'Ver ficha oficial: https://operia.pe/property.html?id=$id';
              openWhatsApp(context, '', shareMsg);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildSmartPropertyImage(photo, height: 250, cacheKey: 'prop_$id'),

            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: isRent ? kOperiaBlue : kOperiaTeal,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isRent ? 'ALQUILER B2B' : 'VENTA B2B',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11),
                        ),
                      ),
                      Text(district.toUpperCase(), style: const TextStyle(color: kOperiaGray, fontWeight: FontWeight.w700, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: kOperiaBlue)),
                  const SizedBox(height: 14),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: isLoggedIn
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('TARIFA OFICIAL', style: TextStyle(color: kOperiaGray, fontWeight: FontWeight.w700, fontSize: 12)),
                              Text(
                                '\$ ${price.toStringAsFixed(0)} USD${isRent ? ' / mes' : ''}',
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: kOperiaTeal),
                              ),
                            ],
                          )
                        : InkWell(
                            onTap: onRequestLogin,
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.lock, color: kOperiaBlue, size: 18),
                                SizedBox(width: 8),
                                Text('Inicia sesión para desbloquear precio y contacto', style: TextStyle(color: kOperiaBlue, fontWeight: FontWeight.w800, fontSize: 13)),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),

                  // Botón Cómo Llegar (Google Maps / Waze)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => openMapsNavigation(context, item),
                      icon: const Icon(Icons.directions_outlined, color: kOperiaBlue),
                      label: const Text('VER UBICACIÓN / CÓMO LLEGAR (MAPAS)', style: TextStyle(fontWeight: FontWeight.w800, color: kOperiaBlue, fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        side: const BorderSide(color: kOperiaBlue),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  const Text('ESPECIFICACIONES TÉCNICAS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kOperiaGray, letterSpacing: 0.8)),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 2.3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    children: [
                      _techTile('Área Total', '${item['total_area_m2'] ?? '-'} m²'),
                      _techTile('Altura Libre', '${item['clear_height_m'] ?? '-'} m'),
                      _techTile('Zonificación', '${item['zoning'] ?? 'I-2'}'),
                      _techTile('Tipo / Universo', '${item['property_type'] ?? item['universe'] ?? 'Industrial'}'),
                    ],
                  ),
                  const SizedBox(height: 20),

                  const Text('MEMORIA DESCRIPTIVA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kOperiaGray, letterSpacing: 0.8)),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Text(desc, style: const TextStyle(fontSize: 14, color: Color(0xFF334155), height: 1.5)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              if (!isLoggedIn) {
                onRequestLogin();
                return;
              }
              openWhatsApp(
                context,
                phone,
                'Hola, vi en el App de OPERIA el activo "$title" en $district y deseo coordinar visita o ficha técnica.',
              );
            },
            icon: Icon(isLoggedIn ? Icons.chat : Icons.lock_outline),
            label: Text(
              isLoggedIn ? 'CONTACTAR POR WHATSAPP' : 'INICIAR SESIÓN PARA CONTACTAR',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: isLoggedIn ? const Color(0xFF16A34A) : kOperiaBlue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _techTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: kOperiaGray, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: kOperiaBlue)),
        ],
      ),
    );
  }
}

// ============================================================================
// PESTAÑA 2: MÓDULO BUSCO 50/50
// ============================================================================

class BuscoScreen extends StatefulWidget {
  final VoidCallback onRequestLogin;
  const BuscoScreen({super.key, required this.onRequestLogin});

  @override
  State<BuscoScreen> createState() => _BuscoScreenState();
}

class _BuscoScreenState extends State<BuscoScreen> {
  List<dynamic> _requirements = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchRequirements();
  }

  Future<void> _fetchRequirements() async {
    setState(() => _loading = true);
    try {
      final res = await http
          .get(Uri.parse('https://operia.pe/api.php?action=get_requirements&t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final decoded = json.decode(res.body);
        if (decoded is Map && decoded['data'] is List) {
          _requirements = decoded['data'];
        } else if (decoded is List) {
          _requirements = decoded;
        }
      }
    } catch (e) {
      debugPrint('Error cargando BUSCO: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Módulo BUSCO (50/50)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchRequirements)],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchRequirements,
        color: kOperiaTeal,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: kOperiaTeal))
            : _requirements.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(32),
                    children: const [
                      SizedBox(height: 80),
                      Icon(Icons.handshake_outlined, size: 54, color: kOperiaTeal),
                      SizedBox(height: 16),
                      Text('Muro de Co-Brokerage 50/50', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: kOperiaBlue)),
                      SizedBox(height: 8),
                      Text('Toca "+ Publicar" para registrar un requerimiento corporativo.', textAlign: TextAlign.center, style: TextStyle(color: kOperiaGray, fontSize: 14)),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 95),
                    itemCount: _requirements.length,
                    itemBuilder: (context, index) {
                      final req = Map<String, dynamic>.from(_requirements[index]);
                      final district = (req['district'] ?? 'Lima').toString();
                      final area = (req['area_m2'] ?? req['min_area'] ?? '-').toString();
                      final op = (req['operation'] ?? req['listing_type'] ?? 'Alquiler').toString();
                      final type = (req['property_type'] ?? req['category'] ?? 'Almacén / Local').toString();
                      final desc = (req['description'] ?? req['details'] ?? 'Requerimiento corporativo verificado.').toString();

                      return Card(
                        margin: const EdgeInsets.only(bottom: 14),
                        color: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(color: kOperiaTealLight, borderRadius: BorderRadius.circular(6)),
                                    child: Text('CO-BROKERAGE 50/50 · ${op.toUpperCase()}', style: const TextStyle(color: kOperiaTeal, fontWeight: FontWeight.w800, fontSize: 11)),
                                  ),
                                  const Row(
                                    children: [
                                      Icon(Icons.verified_user, size: 14, color: kOperiaBlue),
                                      SizedBox(width: 4),
                                      Text('Broker Verificado', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kOperiaBlue)),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text('Busco $type en $district ($area m²)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: kOperiaBlue)),
                              const SizedBox(height: 6),
                              Text(desc, style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => openWhatsApp(
                                    context,
                                    '51973703298',
                                    'Hola Operia, tengo un activo compatible para el requerimiento BUSCO 50/50: $type en $district ($area m²).',
                                  ),
                                  icon: const Icon(Icons.handshake, size: 18),
                                  label: const Text('TENGO EL INMUEBLE (50/50)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                  style: OutlinedButton.styleFrom(foregroundColor: kOperiaBlue, side: const BorderSide(color: kOperiaBlue)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

// ============================================================================
// PESTAÑA 3: OPERIA PROPAI ESTIMATE™
// ============================================================================

class PropAIScreen extends StatefulWidget {
  const PropAIScreen({super.key});

  @override
  State<PropAIScreen> createState() => _PropAIScreenState();
}

class _PropAIScreenState extends State<PropAIScreen> {
  String _district = 'Lurín';
  String _universe = 'Almacén Industrial';
  String _operation = 'Alquiler';
  final _areaCtrl = TextEditingController(text: '1500');
  Map<String, dynamic>? _result;

  final Map<String, double> _baseRentPerM2 = {
    'Lurín': 5.8,
    'Callao': 6.9,
    'Ventanilla': 4.8,
    'Ate': 6.5,
    'Chilca': 4.4,
    'Chancay': 5.2,
    'Huachipa': 5.5,
    'Cercado de Lima': 7.4,
    'San Isidro': 16.5,
    'Surco': 13.5,
    'San Miguel': 11.0,
    'Los Olivos': 7.2,
  };

  void _calculate() {
    final area = double.tryParse(_areaCtrl.text.trim()) ?? 1000;
    double rate = _baseRentPerM2[_district] ?? 6.0;

    if (_universe == 'Terreno Industrial') rate *= 0.45;
    if (_universe == 'Local Comercial') rate *= 1.45;
    if (_universe == 'Oficina Corporativa') rate *= 1.6;

    double lowPerM2 = rate * 0.90;
    double highPerM2 = rate * 1.12;

    if (_operation == 'Venta') {
      lowPerM2 = lowPerM2 * 135;
      highPerM2 = highPerM2 * 155;
    }

    setState(() {
      _result = {
        'lowM2': lowPerM2,
        'highM2': highPerM2,
        'lowTotal': lowPerM2 * area,
        'highTotal': highPerM2 * area,
        'confidence': (area >= 300 && area <= 15000) ? 'ALTA (91%)' : 'MEDIA (79%)',
        'absorption': _operation == 'Alquiler' ? '45 - 75 días' : '90 - 150 días',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Operia PropAI Estimate™', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: kOperiaBlue, borderRadius: BorderRadius.circular(14)),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('INTELIGENCIA DE MERCADO B2B', style: TextStyle(color: kOperiaTeal, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1)),
                  SizedBox(height: 6),
                  Text('Estima la tarifa por m² y rango comercial de cualquier activo industrial o corporativo.', style: TextStyle(color: Colors.white, fontSize: 14, height: 1.4)),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    value: _district,
                    decoration: const InputDecoration(labelText: 'Distrito / Polo Logístico', border: OutlineInputBorder()),
                    items: _baseRentPerM2.keys.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                    onChanged: (v) => setState(() => _district = v!),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _universe,
                    decoration: const InputDecoration(labelText: 'Tipo de Activo', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'Almacén Industrial', child: Text('Almacén / Nave Industrial')),
                      DropdownMenuItem(value: 'Terreno Industrial', child: Text('Terreno Industrial / Logístico')),
                      DropdownMenuItem(value: 'Local Comercial', child: Text('Local Comercial Puerta a Calle')),
                      DropdownMenuItem(value: 'Oficina Corporativa', child: Text('Oficina Corporativa')),
                    ],
                    onChanged: (v) => setState(() => _universe = v!),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _operation,
                    decoration: const InputDecoration(labelText: 'Operación', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'Alquiler', child: Text('Alquiler Mensual (USD)')),
                      DropdownMenuItem(value: 'Venta', child: Text('Venta Total (USD)')),
                    ],
                    onChanged: (v) => setState(() => _operation = v!),
                  ),
                  const SizedBox(height: 14),
                  TextField(controller: _areaCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Área Total (m²)', border: OutlineInputBorder())),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _calculate,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('GENERAR DICTAMEN PROPAI', style: TextStyle(fontWeight: FontWeight.w800)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kOperiaTeal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_result != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kOperiaTeal, width: 1.5)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('DICTAMEN: $_universe EN ${_district.toUpperCase()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kOperiaTeal)),
                    const SizedBox(height: 10),
                    Text('\$${_result!['lowTotal'].toStringAsFixed(0)} — \$${_result!['highTotal'].toStringAsFixed(0)} USD', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: kOperiaBlue)),
                    Text('Tarifa estimada: \$${_result!['lowM2'].toStringAsFixed(2)} a \$${_result!['highM2'].toStringAsFixed(2)} USD / m²', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: kOperiaGray)),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Confianza: ${_result!['confidence']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kOperiaBlue)),
                        Text('Absorción: ${_result!['absorption']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kOperiaTeal)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// MODAL "+ PUBLICAR" CON CÁMARA Y GALERÍA NATIVA (ACTIVO O BUSCO 50/50)
// ============================================================================

class PublishActionSheet extends StatefulWidget {
  final Map<String, dynamic> user;
  const PublishActionSheet({super.key, required this.user});

  @override
  State<PublishActionSheet> createState() => _PublishActionSheetState();
}

class _PublishActionSheetState extends State<PublishActionSheet> {
  final ImagePicker _picker = ImagePicker();
  bool _isRequirement = false;

  final _titleCtrl = TextEditingController();
  final _districtCtrl = TextEditingController(text: 'Lurín');
  final _areaCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _heightCtrl = TextEditingController(text: '9');
  final _descCtrl = TextEditingController();
  String _op = 'rent';

  Uint8List? _selectedPhotoBytes;
  String? _selectedPhotoBase64;
  bool _sending = false;

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 65,
        maxWidth: 1200,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _selectedPhotoBytes = bytes;
          _selectedPhotoBase64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo cargar la imagen: $e')),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (_areaCtrl.text.trim().isEmpty || (!_isRequirement && _titleCtrl.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Completa los campos principales antes de publicar.')),
      );
      return;
    }

    setState(() => _sending = true);
    try {
      http.Response res;
      if (_isRequirement) {
        res = await http.post(
          Uri.parse('https://operia.pe/api.php?action=save_requirement'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'user_id': widget.user['id'] ?? 1,
            'property_type': _titleCtrl.text.trim().isEmpty ? 'Almacén Industrial' : _titleCtrl.text.trim(),
            'operation': _op == 'rent' ? 'Alquiler' : 'Venta',
            'district': _districtCtrl.text.trim(),
            'area_m2': double.tryParse(_areaCtrl.text.trim()) ?? 0,
            'description': _descCtrl.text.trim(),
          }),
        );
      } else {
        res = await http.post(
          Uri.parse('https://operia.pe/api.php?action=create_property'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'user_id': widget.user['id'] ?? 1,
            'title': _titleCtrl.text.trim(),
            'district': _districtCtrl.text.trim(),
            'listing_type': _op,
            'total_area_m2': double.tryParse(_areaCtrl.text.trim()) ?? 0,
            'price_usd': double.tryParse(_priceCtrl.text.trim()) ?? 0,
            'clear_height_m': double.tryParse(_heightCtrl.text.trim()) ?? 9,
            'zoning': 'I-2',
            'description_es': _descCtrl.text.trim(),
            'description': _descCtrl.text.trim(),
            'cover_image': _selectedPhotoBase64 ?? '',
          }),
        );
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: kOperiaTeal,
            content: Text(
              res.statusCode == 200
                  ? 'Publicado en OPERIA. Un agente especializado se pondrá en contacto contigo.'
                  : 'Error del servidor (${res.statusCode}).',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error de red: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Selector: Inmueble o BUSCO 50/50
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Publicar Inmueble')),
                    selected: !_isRequirement,
                    onSelected: (_) => setState(() => _isRequirement = false),
                    selectedColor: kOperiaBlue,
                    labelStyle: TextStyle(color: !_isRequirement ? Colors.white : kOperiaBlue, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('BUSCO (50/50)')),
                    selected: _isRequirement,
                    onSelected: (_) => setState(() => _isRequirement = true),
                    selectedColor: kOperiaTeal,
                    labelStyle: TextStyle(color: _isRequirement ? Colors.white : kOperiaBlue, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (!_isRequirement) ...[
              // Selector de Cámara o Galería
              if (_selectedPhotoBytes != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(_selectedPhotoBytes!, height: 140, width: double.infinity, fit: BoxFit.cover),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text('Cámara', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Galería', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],

            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: _isRequirement ? 'Tipo de inmueble que buscas' : 'Título del inmueble (Ej. Almacén en Lurín)',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: _districtCtrl, decoration: const InputDecoration(labelText: 'Distrito', border: OutlineInputBorder()))),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _op,
                    decoration: const InputDecoration(labelText: 'Operación', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'rent', child: Text('Alquiler')),
                      DropdownMenuItem(value: 'sale', child: Text('Venta')),
                    ],
                    onChanged: (v) => setState(() => _op = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: _areaCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Área (m²)', border: OutlineInputBorder()))),
                if (!_isRequirement) ...[
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: _priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Precio USD', border: OutlineInputBorder()))),
                ],
              ],
            ),
            const SizedBox(height: 10),
            TextField(controller: _descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Descripción técnica / Detalles', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _sending ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: kOperiaTeal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: _sending
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(_isRequirement ? 'PUBLICAR REQUERIMIENTO 50/50' : 'PUBLICAR ACTIVO EN OPERIA', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}