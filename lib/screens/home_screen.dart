// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart'; // Para GPS
import 'package:quickalert/quickalert.dart'; // Para Alertas

import '../provider/auth_provider.dart';
import '../models/estudiante.dart';
import './historial_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isEntradaLoading = false;
  late Future<Map<String, dynamic>> _estadoAsistenciaFuture;

  @override
  void initState() {
    super.initState();
    _iniciarVerificacionEstado();
  }

  /// Función para (re)iniciar la verificación de estado
  void _iniciarVerificacionEstado() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    setState(() {
      _estadoAsistenciaFuture = authProvider.checkEstadoAsistencia();
    });
  }


  /// Método principal para manejar el registro de asistencia
  Future<void> _handleMarcarAsistencia(
      String accion, AuthProvider authProvider) async {

    setState(() {
      _isEntradaLoading = true;
    });

    try {
      final position = await _determinarPosicion();
      final response = await authProvider.registrarAsistencia(
        accion,
        position.latitude,
        position.longitude,
      );

      if (mounted) {
        QuickAlert.show(
          context: context,
          type: QuickAlertType.success,
          title: '¡Éxito!',
          text: response['message'] ?? 'Asistencia registrada correctamente.',
        );
      }

      _iniciarVerificacionEstado();

    } catch (e) {
      if (mounted) {
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: 'Error al Registrar',
          text: e.toString().replaceFirst("Exception: ", ""),
        );
      }
    } finally {
      setState(() {
        _isEntradaLoading = false;
      });
    }
  }

  /// Lógica de Geolocalización (Geolocator)
  Future<Position> _determinarPosicion() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Los servicios de localización están desactivados.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Los permisos de localización fueron denegados.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error(
          'Los permisos de localización están denegados permanentemente. Actívalos en la configuración.');
    }

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }


  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, child) {

        final Estudiante? estudiante = auth.estudiante;

        if (estudiante == null) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        return Scaffold(
          backgroundColor: Colors.grey[100],

          appBar: AppBar(
            title: const Text('Mi Perfil de Asistencia'),
            actions: [

              // --- Botón de Refresco ELIMINADO de aquí ---

              // --- Botón de Historial (Existente) ---
              IconButton(
                icon: const Icon(Icons.history_rounded),
                tooltip: 'Ver Historial',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const HistorialScreen(),
                    ),
                  );
                },
              ),

              // Botón de Cerrar Sesión (Existente)
              IconButton(
                icon: const Icon(Icons.logout),
                tooltip: 'Cerrar Sesión',
                onPressed: () {
                  QuickAlert.show(
                    context: context,
                    type: QuickAlertType.confirm,
                    title: '¿Cerrar Sesión?',
                    text: '¿Estás seguro de que deseas salir?',
                    confirmBtnText: 'Sí, Salir',
                    cancelBtnText: 'Cancelar',
                    onConfirmBtnTap: () {
                      Navigator.of(context).pop();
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
                _buildInfoCard(context, estudiante),

                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 24),

                // --- ÁREA DE BOTÓN INTELIGENTE ---
                FutureBuilder<Map<String, dynamic>>(
                  future: _estadoAsistenciaFuture,
                  builder: (context, snapshot) {

                    // --- Caso 1: Cargando el estado ---
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20.0),
                          child: Column(
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 16),
                              Text("Verificando horario..."),
                            ],
                          ),
                        ),
                      );
                    }

                    // --- Caso 2: Error al cargar el estado ---
                    if (snapshot.hasError) {
                      return _buildBotonDeshabilitado(
                        context: context,
                        texto: 'Error al verificar. Toca refrescar.',
                        color: Colors.grey,
                        icon: Icons.wifi_off_rounded,
                      );
                    }

                    // --- Caso 3: Datos recibidos ---
                    if (snapshot.hasData) {
                      final bool puedeMarcar = snapshot.data?['puede_marcar'] ?? false;
                      final String mensajeApi = snapshot.data?['mensaje'] ?? 'Error';

                      if (puedeMarcar) {
                        return _buildAsistenciaButton(
                          context: context,
                          accion: 'ENTRADA',
                          icon: Icons.login,
                          color: Colors.green,
                          isLoading: _isEntradaLoading,
                          onPressed: () => _handleMarcarAsistencia('ENTRADA', auth),
                        );
                      }

                      // Si NO puede marcar...
                      String mensajeUI;
                      IconData iconoUI;

                      switch (mensajeApi) {
                        case 'FUERA_DE_TOLERANCIA':
                          mensajeUI = 'Fuera del horario de marcación';
                          iconoUI = Icons.timer_off_outlined;
                          break;
                        case 'SIN_CLASE':
                          mensajeUI = 'No tienes clases ahora';
                          iconoUI = Icons.calendar_today_outlined;
                          break;
                        case 'ASISTENCIA_YA_REGISTRADA':
                          mensajeUI = 'Asistencia ya registrada';
                          iconoUI = Icons.check_circle_outline_rounded;
                          break;
                        case 'SIN_CLASE_EN_AULA':
                          mensajeUI = 'Aula incorrecta';
                          iconoUI = Icons.wrong_location_outlined;
                          break;
                        case 'CUENTA_INACTIVA':
                          mensajeUI = 'Tu cuenta está inactiva';
                          iconoUI = Icons.no_accounts_outlined;
                          break;
                        default:
                          mensajeUI = mensajeApi;
                          iconoUI = Icons.block_rounded;
                      }

                      return _buildBotonDeshabilitado(
                        context: context,
                        texto: mensajeUI,
                        color: Colors.blueGrey.shade700,
                        icon: iconoUI,
                      );
                    }

                    // Fallback
                    return _buildBotonDeshabilitado(
                      context: context,
                      texto: 'Verificando...',
                      color: Colors.grey,
                      icon: Icons.help_outline_rounded,
                    );
                  },
                ),

                // --- ¡NUEVO! BOTÓN DE REFRESH UBICADO AQUÍ ---
                const SizedBox(height: 20), // Espacio
                _buildRefreshButton(),
                // --- FIN NUEVO BOTÓN ---

              ],
            ),
          ),
        );
      },
    );
  }

  // --- Widgets Helper ---

  Widget _buildInfoCard(BuildContext context, Estudiante estudiante) {
    // ... (Este widget no cambia)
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

  Widget _buildInfoRow(IconData icon, String label, String value) {
    // ... (Este widget no cambia)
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

  Widget _buildAsistenciaButton({
    required BuildContext context,
    required String accion,
    required IconData icon,
    required Color color,
    required bool isLoading,
    required VoidCallback onPressed,
  }) {
    // ... (Este widget no cambia)
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 70),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 4,
      ),
      onPressed: isLoading ? null : onPressed,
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
        isLoading ? 'OBTENIENDO GPS...' : 'MARCAR ASISTENCIA',
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildBotonDeshabilitado({
    required BuildContext context,
    required String texto,
    required Color color,
    required IconData icon,
  }) {
    // ... (Este widget no cambia)
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white70,
        minimumSize: const Size(double.infinity, 70),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 1,
      ),
      onPressed: null,
      icon: Icon(icon, size: 30),
      label: Text(
        texto,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  // --- ¡NUEVO WIDGET HELPER PARA EL BOTÓN DE REFRESCAR! ---
  Widget _buildRefreshButton() {
    return TextButton.icon(
      style: TextButton.styleFrom(
        // Color "juvenil" - usamos un tono acentuado
        foregroundColor: Colors.deepPurpleAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      // Llama a la misma función que el initState
      onPressed: _iniciarVerificacionEstado,
      icon: const Icon(Icons.sync_rounded, size: 20),
      label: const Text(
        'Refrescar estado',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
      ),
    );
  }
}