// lib/screens/login_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/auth_provider.dart';
import 'package:quickalert/quickalert.dart'; // Importa QuickAlert si lo usas aquí para errores

// --- NUEVO: Imports para Device ID ---
import 'dart:io'; // Para saber si es Android o iOS
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart'; // Para PlatformException
// --- FIN NUEVO ---


class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correoController = TextEditingController();
  final _ciController = TextEditingController();
  String? _errorMessage;
  // --- NUEVO: Estado para isLoading, manejado localmente ---
  bool _isLoading = false;
  // --- FIN NUEVO ---


  @override
  void dispose() {
    _correoController.dispose();
    _ciController.dispose();
    super.dispose();
  }

  // --- ¡NUEVA FUNCIÓN PARA OBTENER DEVICE ID! ---
  /// Obtiene un identificador único del dispositivo.
  Future<String?> _getDeviceId() async {
    final DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();
    String? deviceId;

    try {
      if (Platform.isAndroid) {
        final AndroidDeviceInfo androidInfo = await deviceInfoPlugin.androidInfo;
        deviceId = androidInfo.id; // Usamos androidInfo.id
        print('📱 Android Device ID: $deviceId');
      } else if (Platform.isIOS) {
        final IosDeviceInfo iosInfo = await deviceInfoPlugin.iosInfo;
        deviceId = iosInfo.identifierForVendor;
        print('📱 iOS Device ID (identifierForVendor): $deviceId');
      }
    } on PlatformException catch (e) {
      print('❌ Error al obtener Device ID: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error obteniendo ID del dispositivo: ${e.message}')),
        );
      }
    }

    if (deviceId == null || deviceId.isEmpty) {
      print('❌ Device ID nulo o vacío.');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo obtener un ID único del dispositivo.')),
        );
      }
      return null;
    }
    return deviceId;
  }
  // --- FIN NUEVA FUNCIÓN ---


  // --- ¡FUNCIÓN _handleLogin MODIFICADA! ---
  Future<void> _handleLogin() async {
    // 1. Validar formulario
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // 2. Limpiar errores previos y mostrar indicador de carga
    setState(() {
      _errorMessage = null;
      _isLoading = true; // <-- Mostrar carga
    });

    // 3. Obtener el Device ID
    final String? deviceId = await _getDeviceId();

    // 4. Si no se pudo obtener el ID, detener el login
    if (deviceId == null) {
      setState(() { _isLoading = false; }); // Ocultar carga
      // Ya se mostró un SnackBar en _getDeviceId
      return;
    }

    // 5. Intentar iniciar sesión llamando al AuthProvider
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    String? error; // Variable local para capturar el error

    try {
      // Pasamos correo, ci Y el deviceId
      error = await authProvider.login(
        _correoController.text.trim(),
        _ciController.text.trim(),
        deviceId, // <-- ¡Aquí pasamos el ID!
      );
    } catch (e) {
      // Captura errores inesperados del provider (aunque login los maneja)
      print("Error inesperado capturado en _handleLogin: $e");
      error = "Error inesperado al intentar iniciar sesión.";
    }

    // Asegurarse de que el widget todavía está en el árbol
    if (!mounted) return;

    // 6. Ocultar indicador de carga
    setState(() {
      _isLoading = false;
    });

    // 7. Mostrar error si ocurrió
    if (error != null) {
      setState(() {
        _errorMessage = error; // Muestra el error devuelto por AuthProvider.login
      });
      // Opcional: Mostrar QuickAlert si prefieres
      // QuickAlert.show(
      //    context: context,
      //    type: QuickAlertType.error,
      //    title: 'Error de Inicio de Sesión',
      //    text: error,
      //  );
    }
    // Si no hay error, el AuthProvider (en su listener en main.dart/otra parte)
    // se encargará de navegar a la pantalla principal (HomeScreen).
  }
  // --- FIN FUNCIÓN MODIFICADA ---


  @override
  Widget build(BuildContext context) {
    // Escuchamos cambios para saber si estamos autenticados, pero
    // el estado de carga lo manejamos localmente con _isLoading
    // final auth = Provider.of<AuthProvider>(context);
    // final isLoading = auth.status == AuthStatus.loading; // Ya no usamos esto directamente

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo
                Image.asset(
                  'assets/logo/logo-saca.png',
                  height: 80,
                ),
                const SizedBox(height: 20),
                Text(
                  'Registro de Asistencia',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'INCOS',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 32),

                // Formulario
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _correoController,
                            decoration: const InputDecoration(
                              labelText: 'Correo Institucional',
                              prefixIcon: Icon(Icons.email_outlined),
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Por favor ingrese su correo';
                              }
                              if (!value.contains('@')) {
                                return 'Ingrese un correo válido';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          TextFormField(
                            controller: _ciController,
                            decoration: const InputDecoration(
                              labelText: 'C.I.',
                              prefixIcon: Icon(Icons.lock_outline),
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            obscureText: true,
                            textInputAction: TextInputAction.done,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Por favor ingrese su C.I.';
                              }
                              return null;
                            },
                            // Llama a _handleLogin al presionar Enter/Done
                            onFieldSubmitted: (_) => _isLoading ? null : _handleLogin(),
                          ),
                          const SizedBox(height: 24),

                          // Mensaje de error (usando el estado local _errorMessage)
                          if (_errorMessage != null)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.red[200]!),
                              ),
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),

                          if (_errorMessage != null)
                            const SizedBox(height: 16),

                          // Botón de ingresar (usando el estado local _isLoading)
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                elevation: 0,
                              ),
                              // Deshabilita si está cargando
                              onPressed: _isLoading ? null : _handleLogin,
                              child: _isLoading
                                  ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                                  : const Text(
                                'INGRESAR',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Información adicional
                const SizedBox(height: 24),
                Text(
                  'Sistema de registro de asistencia',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}