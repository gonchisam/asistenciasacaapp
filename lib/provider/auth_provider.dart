// lib/provider/auth_provider.dart
import 'package:flutter/material.dart';
import '../models/estudiante.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

// Enum para definir los estados de autenticación
enum AuthStatus {
  uninitialized,
  authenticated,
  unauthenticated,
  loading
}

class AuthProvider with ChangeNotifier {
  // Servicios
  final ApiService _apiService;
  final StorageService _storageService;

  // Estado
  AuthStatus _status = AuthStatus.uninitialized;
  Estudiante? _estudiante;
  String? _token;

  // Getters públicos para que la UI pueda leer el estado
  AuthStatus get status => _status;
  Estudiante? get estudiante => _estudiante;
  bool get isLoggedIn => _status == AuthStatus.authenticated;

  AuthProvider(this._apiService, this._storageService) {
    // Al iniciar el provider, intenta cargar el token guardado
    tryAutoLogin();
  }

  /// Intenta cargar un token desde el almacenamiento seguro
  Future<void> tryAutoLogin() async {
    _status = AuthStatus.loading;
    notifyListeners();

    final token = await _storageService.getToken();

    if (token == null) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    // Si hay token, lo validamos pidiendo el perfil
    try {
      _token = token;
      _apiService.setToken(token);

      final studentData = await _apiService.getPerfil();
      _estudiante = Estudiante.fromJson(studentData);

      _status = AuthStatus.authenticated;
      notifyListeners();
    } catch (e) {
      // El token era inválido o expiró
      print('Error en auto-login: $e');
      _status = AuthStatus.unauthenticated;
      _token = null;
      await _storageService.deleteToken(); // Limpiamos el token malo
      notifyListeners();
    }
  }

  /// Inicia sesión con correo y CI
  Future<String?> login(String correo, String ci) async {
    _status = AuthStatus.loading;
    notifyListeners();

    try {
      final responseData = await _apiService.login(correo, ci);

      // Guardamos los datos
      _token = responseData['token'];
      _estudiante = Estudiante.fromJson(responseData['estudiante']);

      // Persistimos el token
      await _storageService.saveToken(_token!);
      _apiService.setToken(_token);

      _status = AuthStatus.authenticated;
      notifyListeners();
      return null; // Éxito, no hay mensaje de error

    } catch (e) {
      // --- ¡¡ESTA ES LA PARTE IMPORTANTE PARA DEPURAR!! ---
      print('============================================');
      print('¡¡ERROR REAL DETECTADO DURANTE EL LOGIN!!');
      print('Tipo de Error: ${e.runtimeType}');
      print('Mensaje de Error: ${e.toString()}');
      print('============================================');
      // --- Fin de las líneas de depuración ---

      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return e.toString(); // Devuelve el mensaje de error a la UI
    }
  }

  /// Cierra la sesión
  Future<void> logout() async {
    _status = AuthStatus.loading;
    notifyListeners();

    try {
      await _apiService.logout(); // Llama a la API para invalidar el token
    } catch (e) {
      print('Error al hacer logout en API: $e');
    } finally {
      // Siempre limpiamos localmente
      _token = null;
      _estudiante = null;
      _apiService.setToken(null);
      await _storageService.deleteToken();

      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  /// Llama al servicio de API para registrar la asistencia.
  Future<Map<String, dynamic>> registrarAsistencia(
      String accion, double latitud, double longitud) async {

    // Comprobamos si está autenticado
    if (_status != AuthStatus.authenticated) {
      throw Exception('Usuario no autenticado.');
    }

    try {
      // Llama al método del servicio de API que ya tiene el token guardado
      final response = await _apiService.registrarAsistencia(accion, latitud, longitud);
      return response;
    } catch (e) {
      // Re-lanza la excepción para que la UI (la pantalla) la atrape y muestre
      throw e;
    }
  }
}
