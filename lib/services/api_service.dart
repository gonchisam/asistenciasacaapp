// lib/services/api_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class ApiService {
  final String _baseUrl = 'http://192.168.100.44:8000/api/movil';
  String? _token;

  void setToken(String? token) {
    _token = token;
    print('🪙 Token establecido: ${token != null ? "***${token.substring(token.length - 5)}" : "null"}');
  }

  // --- LOGIN CON DEBUG MEJORADO ---
  Future<Map<String, dynamic>> login(String correo, String ci) async {
    print('🚀 ========= INICIANDO LOGIN =========');
    print('📧 Correo: $correo');
    print('🔑 CI: $ci');
    print('🌐 URL: $_baseUrl/login');

    try {
      // Pre-flight test
      print('🔍 Realizando prueba de conectividad...');
      try {
        final socket = await Socket.connect('192.168.100.44', 8000, timeout: Duration(seconds: 5));
        socket.destroy();
        print('✅ Socket test: CONEXIÓN EXITOSA');
      } catch (e) {
        print('❌ Socket test: FALLÓ - $e');
        throw Exception('No se puede conectar al servidor: $e');
      }

      print('📤 Enviando request POST...');
      final response = await http.post(
        Uri.parse('$_baseUrl/login'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'User-Agent': 'FlutterApp/1.0',
        },
        body: jsonEncode({
          'correo': correo,
          'ci': ci,
        }),
      ).timeout(Duration(seconds: 10));

      print('📥 Response recibido:');
      print('   Status Code: ${response.statusCode}');
      print('   Headers: ${response.headers}');
      print('   Body: ${response.body}');

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        print('🎉 LOGIN EXITOSO');
        print('   Token: ${data['token'] != null ? "***${data['token']!.substring(data['token']!.length - 5)}" : "null"}');
        print('   Estudiante: ${data['estudiante']?['nombre']}');
        return data;
      } else {
        String errorMessage = data['message'] ?? 'Error de credenciales';
        if (data['errors'] != null && data['errors']['correo'] != null) {
          errorMessage = data['errors']['correo'][0];
        }
        print('❌ Error en respuesta: $errorMessage');
        throw Exception(errorMessage);
      }
    } on SocketException catch (e) {
      print('🔌 SOCKET EXCEPTION: $e');
      throw Exception('Error de conexión: No se pudo conectar al servidor. Verifica que el servidor esté ejecutándose y la IP sea correcta.');
    } on http.ClientException catch (e) {
      print('🌐 CLIENT EXCEPTION: $e');
      throw Exception('Error del cliente HTTP: ${e.message}');
    } catch (e) {
      print('💥 ERROR INESPERADO: $e');
      print('   Tipo: ${e.runtimeType}');
      throw Exception('Error inesperado: ${e.toString()}');
    } finally {
      print('🏁 ========= FIN DE LOGIN =========');
    }
  }

  // Resto de tus métodos permanecen igual...
  Future<Map<String, dynamic>> getPerfil() async {
    if (_token == null) {
      throw Exception('Token no establecido. Inicia sesión primero.');
    }

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/perfil'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        return data['estudiante'];
      } else {
        throw Exception(data['message'] ?? 'Error al obtener el perfil');
      }
    } catch (e) {
      print('Error en ApiService.getPerfil: $e');
      throw Exception('No se pudo obtener la información del usuario.');
    }
  }

  Future<void> logout() async {
    if (_token == null) return;

    try {
      await http.post(
        Uri.parse('$_baseUrl/logout'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
      );
    } catch (e) {
      print('Error al hacer logout en el servidor: $e');
    } finally {
      _token = null;
    }
  }

  Future<Map<String, dynamic>> registrarAsistencia(
      String accion, double latitud, double longitud) async {
    if (_token == null) {
      throw Exception('Token no establecido. Inicia sesión primero.');
    }

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/asistencia'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
        body: jsonEncode({
          'accion': accion,
          'latitud': latitud,
          'longitud': longitud,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 201 && data['success'] == true) {
        return data;
      } else {
        throw Exception(data['message'] ?? 'Error al registrar la asistencia');
      }
    } catch (e) {
      print('Error en ApiService.registrarAsistencia: $e');
      throw Exception(e.toString().replaceFirst("Exception: ", ""));
    }
  }
}
