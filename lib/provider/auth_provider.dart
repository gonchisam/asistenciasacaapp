// lib/provider/auth_provider.dart
import 'package:flutter/material.dart';
// Asegúrate de importar los modelos necesarios
import '../models/estudiante.dart';
import '../models/asistencia.dart';
// Importa los servicios
import '../services/api_service.dart';
import '../services/storage_service.dart';

// Enum para definir los estados de autenticación
enum AuthStatus {
  uninitialized, // Estado inicial, antes de verificar si hay token
  authenticated, // Usuario autenticado y datos cargados
  unauthenticated, // No hay usuario autenticado
  loading // Proceso en curso (login, logout, auto-login)
}

class AuthProvider with ChangeNotifier {
  // Servicios que usará el Provider
  final ApiService _apiService;
  final StorageService _storageService;

  // Estado interno del Provider
  AuthStatus _status = AuthStatus.uninitialized;
  Estudiante? _estudiante; // Datos del estudiante si está logueado
  String? _token; // Token de autenticación si está logueado

  // Getters públicos para que la UI pueda leer el estado actual
  AuthStatus get status => _status;
  Estudiante? get estudiante => _estudiante;
  bool get isLoggedIn => _status == AuthStatus.authenticated;

  // Constructor: recibe los servicios e intenta hacer auto-login
  AuthProvider(this._apiService, this._storageService) {
    // Al iniciar, intenta cargar sesión automáticamente
    tryAutoLogin();
  }

  /// Intenta cargar un token desde el almacenamiento seguro y validar la sesión.
  Future<void> tryAutoLogin() async {
    _status = AuthStatus.loading; // Muestra indicador de carga global
    notifyListeners(); // Notifica a los oyentes (UI)

    final token = await _storageService.getToken(); // Lee token guardado

    if (token == null) {
      // No hay token guardado, el usuario no está logueado
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    // Si hay token, lo validamos pidiendo el perfil del usuario a la API
    try {
      _token = token;
      _apiService.setToken(token); // Configura el token en el ApiService

      final studentData = await _apiService.getPerfil(); // Pide datos del perfil
      _estudiante = Estudiante.fromJson(studentData); // Guarda los datos del estudiante

      _status = AuthStatus.authenticated; // Marca como autenticado
      print("✅ Auto-Login exitoso para: ${_estudiante?.nombreCompleto}");
      notifyListeners();
    } catch (e) {
      // Si getPerfil falla (token inválido, expirado, error de red), consideramos no autenticado
      print('⚠️ Error en auto-login: $e');
      _status = AuthStatus.unauthenticated;
      _token = null;
      _apiService.setToken(null); // Limpia token en ApiService
      await _storageService.deleteToken(); // Borra el token inválido guardado
      notifyListeners();
    }
  }

  /// Inicia sesión con correo, CI y Device ID.
  /// Devuelve null si es exitoso, o el mensaje de error si falla.
  Future<String?> login(String correo, String ci, String deviceId) async {
    _status = AuthStatus.loading;
    notifyListeners();

    try {
      // Llama al ApiService pasando todos los datos necesarios
      final responseData = await _apiService.login(correo, ci, deviceId);
      // Si login() tuvo éxito, ApiService devuelve los datos
      _token = responseData['token'];
      _estudiante = Estudiante.fromJson(responseData['estudiante']);
      // Guarda el token para futuras sesiones
      await _storageService.saveToken(_token!);
      // Configura el token en ApiService para futuras llamadas
      _apiService.setToken(_token);

      _status = AuthStatus.authenticated; // Marca como autenticado
      print("✅ Login manual exitoso para: ${_estudiante?.nombreCompleto}");
      notifyListeners();
      return null; // Indica éxito a la pantalla de login

    } catch (e) {
      // Si ApiService.login lanza una excepción (error de credenciales, antifraude, red, etc.)
      print('============================================');
      print('Error capturado en AuthProvider.login: ${e.toString()}');
      print('============================================');

      _status = AuthStatus.unauthenticated; // Marca como no autenticado
      notifyListeners();

      // Devuelve directamente el mensaje de la excepción.
      String errorMsg = e.toString();
      // Quita el prefijo "Exception: " si está presente
      if (errorMsg.startsWith('Exception: ')) {
        errorMsg = errorMsg.substring('Exception: '.length);
      }
      return errorMsg; // Devuelve el mensaje limpio a la pantalla de login
    }
  }

  /// Cierra la sesión del usuario.
  Future<void> logout() async {
    _status = AuthStatus.loading;
    notifyListeners();

    try {
      // Llama a la API para invalidar el token en el servidor (opcional pero recomendado)
      await _apiService.logout();
    } catch (e) {
      // Ignoramos errores del servidor al hacer logout, limpiaremos localmente igual
      print('⚠️ Error al hacer logout en API (ignorado): $e');
    } finally {
      // Siempre limpia los datos locales
      _token = null;
      _estudiante = null;
      _apiService.setToken(null);
      await _storageService.deleteToken(); // Borra el token guardado

      _status = AuthStatus.unauthenticated; // Marca como no autenticado
      print("🚪 Sesión cerrada.");
      notifyListeners();
    }
  }

  /// Llama al servicio de API para registrar la asistencia.
  Future<Map<String, dynamic>> registrarAsistencia(
      String accion, double latitud, double longitud) async {

    // Comprobamos si está autenticado antes de intentar registrar
    if (!isLoggedIn || _token == null) {
      print("❌ Intento de registrar asistencia sin estar autenticado.");
      throw Exception('Usuario no autenticado. Inicia sesión de nuevo.');
    }

    try {
      // Llama al método del ApiService (que ya tiene el token)
      final response = await _apiService.registrarAsistencia(accion, latitud, longitud);
      print("✅ Asistencia registrada vía AuthProvider.");
      return response; // Devuelve la respuesta del API a la pantalla (HomeScreen)
    } catch (e) {
      // Si ApiService.registrarAsistencia lanza error (fuera de rango, red, etc.)
      print("❌ Error en AuthProvider.registrarAsistencia: $e");
      // Re-lanza la excepción para que la UI (la pantalla) la atrape y muestre
      throw e;
    }
  }

  /// Obtiene el historial de asistencias desde la API.
  Future<List<Asistencia>> getHistorial(String periodo, String? fechaInicio, String? fechaFin) async {
    if (!isLoggedIn || _token == null) {
      print("❌ Intento de obtener historial sin estar autenticado.");
      throw Exception('Usuario no autenticado. Inicia sesión de nuevo.');
    }

    try {
      // Llama al método del ApiService pasando los filtros
      return await _apiService.getHistorial(periodo, fechaInicio, fechaFin);
    } catch (e) {
      print("❌ Error en AuthProvider.getHistorial: $e");
      // Re-lanza la excepción para que el FutureBuilder en HistorialScreen la atrape
      throw e;
    }
  }

  // --- ¡NUEVO! MÉTODO PARA VERIFICAR ESTADO ---

  /// Verifica con la API si el estudiante puede marcar asistencia ahora.
  Future<Map<String, dynamic>> checkEstadoAsistencia() async {
    if (!isLoggedIn || _token == null) {
      print("❌ Intento de verificar estado sin estar autenticado.");
      throw Exception('Usuario no autenticado.');
    }

    try {
      // Llama al método del ApiService
      return await _apiService.getEstadoAsistencia();
    } catch (e) {
      print("❌ Error en AuthProvider.checkEstadoAsistencia: $e");
      // Re-lanza la excepción para que el FutureBuilder en HomeScreen la atrape
      throw e;
    }
  }

} // Fin de la clase AuthProvider
