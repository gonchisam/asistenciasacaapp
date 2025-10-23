// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart'; // Para GPS
import 'package:quickalert/quickalert.dart'; // Para Alertas

import '../provider/auth_provider.dart';
import '../models/estudiante.dart';
import './historial_screen.dart'; // <-- ¡IMPORTANTE! Importar la nueva pantalla

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Estado para saber si los botones de asistencia están cargando
  bool _isEntradaLoading = false;
  bool _isSalidaLoading = false;

  /// Método principal para manejar el registro de asistencia
  // ... (Tu método _handleMarcarAsistencia queda igual)
  Future<void> _handleMarcarAsistencia(
      String accion, AuthProvider authProvider) async {
    // 1. Mostrar indicador de carga
    setState(() {
      if (accion == 'ENTRADA') {
        _isEntradaLoading = true;
      } else {
        _isSalidaLoading = true;
      }
    });

    try {
      // 2. Obtener la ubicación
      final position = await _determinarPosicion();

      // 3. ¡CORREGIDO! Usamos el provider que nos pasaron
      final response = await authProvider.registrarAsistencia(
        accion,
        position.latitude,
        position.longitude,
      );

      // 5. Mostrar Alerta de Éxito
      if (mounted) {
        QuickAlert.show(
          context: context,
          type: QuickAlertType.success,
          title: '¡Éxito!',
          text: response['message'] ?? 'Asistencia registrada correctamente.',
        );
      }
    } catch (e) {
      // 6. Mostrar Alerta de Error (ej. "Fuera de rango")
      if (mounted) {
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: 'Error al Registrar',
          text: e.toString().replaceFirst("Exception: ", ""),
        );
      }
    } finally {
      // 7. Ocultar indicador de carga
      setState(() {
        _isEntradaLoading = false;
        _isSalidaLoading = false;
      });
    }
  }

  /// --- Lógica de Geolocalización (Geolocator) ---
  // ... (Tu método _determinarPosicion queda igual)
  Future<Position> _determinarPosicion() async {
    bool serviceEnabled;
    LocationPermission permission;

    // 1. Comprueba si los servicios de localización están activos.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Los servicios de localización están desactivados.');
    }

    // 2. Comprueba los permisos
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Los permisos de localización fueron denegados.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      // Los permisos están denegados permanentemente.
      return Future.error(
          'Los permisos de localización están denegados permanentemente. Actívalos en la configuración.');
    }

    // 3. Si todo está bien, obtiene la ubicación de alta precisión
    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }
  // --- Fin Lógica de Geolocalización ---


  @override
  Widget build(BuildContext context) {
    // ¡CORRECCIÓN! Envolvemos el Scaffold en un Consumer
    // para obtener el 'auth' de forma segura.
    return Consumer<AuthProvider>(
      builder: (context, auth, child) {

        // Obtenemos el estudiante del provider
        final Estudiante? estudiante = auth.estudiante;

        // Si el estudiante es nulo (no debería pasar si está autenticado)
        if (estudiante == null) {
          // Esto puede pasar brevemente si el estado está cambiando.
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // Si tenemos estudiante, construimos la UI
        return Scaffold(
          backgroundColor: Colors.grey[100],
          appBar: AppBar(
            title: const Text('Mi Perfil de Asistencia'),
            actions: [

              // --- ¡NUEVO BOTÓN DE HISTORIAL! ---
              IconButton(
                icon: const Icon(Icons.history_rounded), // Icono de historial
                tooltip: 'Ver Historial',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      // Navegamos a la nueva pantalla
                      builder: (context) => const HistorialScreen(),
                    ),
                  );
                },
              ),
              // --- FIN DEL NUEVO BOTÓN ---

              // Botón de Cerrar Sesión (Existente)
              IconButton(
                icon: const Icon(Icons.logout),
                tooltip: 'Cerrar Sesión',
                onPressed: () {
                  // Confirmación antes de salir
                  QuickAlert.show(
                    context: context,
                    type: QuickAlertType.confirm,
                    title: '¿Cerrar Sesión?',
                    text: '¿Estás seguro de que deseas salir?',
                    confirmBtnText: 'Sí, Salir',
                    cancelBtnText: 'Cancelar',
                    onConfirmBtnTap: () {
                      Navigator.of(context).pop(); // Cierra el diálogo
                      // ¡CORRECCIÓN! Usamos el 'auth' del Consumer
                      auth.logout();
                    },
                  );
                },
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --- Tarjeta de Información del Estudiante ---
                _buildInfoCard(context, estudiante),

                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 24),

                // --- Botón Marcar ENTRADA ---
                _buildAsistenciaButton(
                  context: context,
                  accion: 'ENTRADA',
                  icon: Icons.login,
                  color: Colors.green,
                  isLoading: _isEntradaLoading,
                  onPressed: () => _handleMarcarAsistencia('ENTRADA', auth), // ¡Pasamos 'auth'!
                ),

                const SizedBox(height: 20),

                // --- Botón Marcar SALIDA ---
                _buildAsistenciaButton(
                  context: context,
                  accion: 'SALIDA',
                  icon: Icons.logout,
                  color: Colors.red,
                  isLoading: _isSalidaLoading,
                  onPressed: () => _handleMarcarAsistencia('SALIDA', auth), // ¡Pasamos 'auth'!
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ... (Tus widgets helper _buildInfoCard, _buildInfoRow, _buildAsistenciaButton quedan igual)

  /// Widget helper para la tarjeta de info
  Widget _buildInfoCard(BuildContext context, Estudiante estudiante) {
    // ... (Tu método existente)
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: Theme.of(context).primaryColorLight,
              child: Icon(
                Icons.person,
                size: 50,
                color: Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              estudiante.nombreCompleto,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              estudiante.carrera ?? 'Carrera no definida',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            _buildInfoRow(Icons.badge, 'C.I.', estudiante.ciSeguro),
            _buildInfoRow(Icons.email, 'Correo', estudiante.correoSeguro),
          ],
        ),
      ),
    );
  }

  /// Widget helper para las filas de info
  Widget _buildInfoRow(IconData icon, String label, String value) {
    // ... (Tu método existente)
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey[600], size: 20),
          const SizedBox(width: 16),
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /// Widget helper para los botones de asistencia
  Widget _buildAsistenciaButton({
    required BuildContext context,
    required String accion,
    required IconData icon,
    required Color color,
    required bool isLoading,
    required VoidCallback onPressed,
  }) {
    // ... (Tu método existente)
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 70), // Botón grande
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 4,
      ),
      // Deshabilitamos el botón si el otro está cargando
      onPressed: (_isEntradaLoading || _isSalidaLoading) ? null : onPressed,
      icon: isLoading
          ? Container(
        width: 24,
        height: 24,
        padding: const EdgeInsets.all(2.0),
        child: const CircularProgressIndicator(
          color: Colors.white,
          strokeWidth: 3,
        ),
      )
          : Icon(icon, size: 30),
      label: Text(
        isLoading ? 'OBTENIENDO GPS...' : 'MARCAR $accion',
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}