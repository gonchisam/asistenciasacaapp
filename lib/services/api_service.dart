// lib/services/api_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:async'; // Necesario para TimeoutException

// Importa tus modelos si los necesitas aquí (aunque en este archivo solo usamos Asistencia)
import '../models/asistencia.dart';

class ApiService {
  // Asegúrate que esta IP sea accesible desde tu dispositivo/emulador
  final String _baseUrl = 'http://192.168.100.44:8000/api/movil';
  String? _token;

  // --- Método para establecer el token ---
  void setToken(String? token) {
    _token = token;
    print('🪙 Token establecido: ${token != null ? "***${token.substring(token.length - 5)}" : "null"}');
  }

  // --- Método LOGIN con manejo de errores mejorado ---
  Future<Map<String, dynamic>> login(String correo, String ci, String deviceId) async {
    print('🚀 ========= INICIANDO LOGIN =========');
    print('📧 Correo: $correo');
    print('🔑 CI: ***'); // No imprimir CI en logs
    print('📱 Device ID: $deviceId');
    print('🌐 URL: $_baseUrl/login');

    Uri uri = Uri.parse('$_baseUrl/login');
    Map<String, String> headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'User-Agent': 'FlutterApp/1.0', // Puedes ajustar esto
    };
    String body = jsonEncode({
      'correo': correo,
      'ci': ci,
      'device_id': deviceId,
    });

    try {
      // Realizamos la petición POST
      final response = await http.post(
        uri,
        headers: headers,
        body: body,
      ).timeout(const Duration(seconds: 15)); // Tiempo de espera razonable

      print('📥 Response recibido:');
      print('   Status Code: ${response.statusCode}');
      // Decodificamos el cuerpo para análisis, incluso si hay error
      Map<String, dynamic> data = {};
      String responseBody = response.body;
      print('   Body: $responseBody'); // Imprime el cuerpo completo para depuración

      try {
        // Intentamos decodificar como JSON. Puede fallar si el servidor devuelve HTML (ej. error 500)
        data = jsonDecode(responseBody);
      } catch (e) {
        print('❌ Error al decodificar JSON del body: $e');
        // Si no es JSON, lanzamos un error basado en el status code
        throw HttpException('Error del servidor (${response.statusCode}). Respuesta no válida.');
      }

      // --- MANEJO DE RESPUESTAS HTTP ---
      if (response.statusCode == 200 && data['success'] == true) {
        // Éxito: El backend confirmó el login
        print('🎉 LOGIN EXITOSO');
        // Asegúrate de que el backend siempre devuelva 'token' y 'estudiante' en caso de éxito
        if (data['token'] == null || data['estudiante'] == null) {
          print('❌ Respuesta exitosa pero faltan datos (token o estudiante).');
          throw Exception('Respuesta incompleta del servidor.');
        }
        return data; // Devuelve los datos (token, estudiante)
      } else {
        // Error: Algo falló en el backend o la validación
        String errorMessage = data['message'] ?? 'Error desconocido.'; // Mensaje por defecto

        // Priorizar mensajes específicos según el código de estado
        if (response.statusCode == 403) { // Forbidden (Antifraude: Dispositivo no coincide O Sin UID)
          errorMessage = data['message'] ?? 'Acceso denegado. Contacta a administración.';
          print('❌ Error 403 (Forbidden): $errorMessage');
        } else if (response.statusCode == 409) { // Conflict (Antifraude: Device ID ya en uso por otro)
          errorMessage = data['message'] ?? 'Dispositivo ya vinculado a otra cuenta.';
          print('❌ Error 409 (Conflict): $errorMessage');
        } else if (response.statusCode == 422) { // Unprocessable Entity (Error de Validación, ej: credenciales)
          // Busca un error más específico en la respuesta de Laravel
          if (data['errors'] != null && data['errors'] is Map) {
            var errors = data['errors'] as Map<String, dynamic>;
            // Intenta obtener el primer error encontrado
            if (errors.isNotEmpty) {
              var firstErrorList = errors.values.first as List?;
              if (firstErrorList != null && firstErrorList.isNotEmpty) {
                errorMessage = firstErrorList[0];
              } else {
                errorMessage = data['message'] ?? 'Datos inválidos.';
              }
            } else {
              errorMessage = data['message'] ?? 'Datos inválidos.';
            }
          } else {
            errorMessage = data['message'] ?? 'Datos inválidos.';
          }
          print('❌ Error 422 (Validation): $errorMessage');
        } else if (response.statusCode >= 500) { // Errores del Servidor
          errorMessage = 'Error interno del servidor (${response.statusCode}). Intenta más tarde.';
          print('❌ Error ${response.statusCode} (Server Error): $errorMessage');
        } else { // Otros errores (401, 404, etc.)
          errorMessage = data['message'] ?? 'Error ${response.statusCode}.';
          print('❌ Error ${response.statusCode}: $errorMessage');
        }

        // Lanzamos la excepción con el mensaje específico para la UI
        throw Exception(errorMessage);
      }
      // --- FIN MANEJO DE RESPUESTAS ---

    } on SocketException catch (e) {
      // Error de red (sin conexión, DNS, etc.)
      print('🔌 SOCKET EXCEPTION: $e');
      throw Exception('Error de conexión. Verifica tu red e intenta de nuevo.');
    } on http.ClientException catch (e) {
      // Otros errores del cliente HTTP
      print('🌐 CLIENT EXCEPTION: $e');
      throw Exception('Error de red al conectar con el servidor.');
    } on TimeoutException catch (_) {
      // La petición tardó demasiado
      print('⏳ TIMEOUT EXCEPTION');
      throw Exception('El servidor tardó demasiado en responder. Intenta de nuevo.');
    } on HttpException catch(e) {
      // Captura el error si el body no era JSON válido
      print('HTTP EXCEPTION (Invalid JSON or Server Error): ${e.message}');
      throw Exception(e.message); // Usa el mensaje del HttpException
    } catch (e) {
      // Captura cualquier otra excepción, incluyendo las lanzadas manualmente arriba
      print('💥 ERROR INESPERADO (login ApiService): $e');
      // Si ya es una Exception, extrae su mensaje limpio
      if (e is Exception) {
        String errorMsg = e.toString();
        if (errorMsg.startsWith('Exception: ')) {
          errorMsg = errorMsg.substring('Exception: '.length);
        }
        // Asegúrate de no devolver mensajes demasiado técnicos si no quieres
        if (errorMsg.contains('SocketException') || errorMsg.contains('ClientException')) {
          errorMsg = 'Error de conexión. Verifica tu red.';
        }
        throw Exception(errorMsg); // Relanza con el mensaje limpio
      } else {
        throw Exception('Ocurrió un error inesperado durante el inicio de sesión.'); // Error muy genérico
      }
    } finally {
      print('🏁 ========= FIN DE LOGIN =========');
    }
  }


  // --- Método GET PERFIL ---
  Future<Map<String, dynamic>> getPerfil() async {
    if (_token == null) throw Exception('No autenticado. Inicia sesión.');
    print('👤 Solicitando perfil...');
    final uri = Uri.parse('$_baseUrl/perfil');
    try {
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true && data['estudiante'] != null) {
        print('✅ Perfil obtenido.');
        return data['estudiante']; // Devuelve solo los datos del estudiante
      } else {
        String errorMessage = data['message'] ?? 'Error ${response.statusCode} al obtener perfil.';
        if (response.statusCode == 401) errorMessage = 'Sesión inválida o expirada.';
        print('❌ Error al obtener perfil: $errorMessage');
        throw Exception(errorMessage);
      }
    } on SocketException catch (_) {
      throw Exception('Error de conexión al obtener perfil.');
    } on TimeoutException catch (_) {
      throw Exception('Tiempo de espera agotado al obtener perfil.');
    } catch (e) {
      print('💥 Error inesperado (getPerfil): $e');
      throw Exception('No se pudo obtener la información del usuario.');
    }
  }


  // --- Método LOGOUT ---
  Future<void> logout() async {
    if (_token == null) return; // Si no hay token, no hay nada que hacer
    print('🚪 Realizando logout...');
    final uri = Uri.parse('$_baseUrl/logout');
    try {
      // Llama a la API para invalidar el token en el servidor
      await http.post(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
      ).timeout(const Duration(seconds: 5)); // Logout debería ser rápido
      print('✅ Logout en servidor exitoso (o ignorado).');
    } catch (e) {
      // Ignoramos errores aquí, ya que limpiaremos localmente de todos modos
      print('⚠️ Error al hacer logout en API (ignorado): $e');
    } finally {
      // Siempre limpiamos el token localmente
      _token = null;
      print('🧹 Token local limpiado.');
    }
  }


  // --- Método REGISTRAR ASISTENCIA ---
  Future<Map<String, dynamic>> registrarAsistencia(String accion, double latitud, double longitud) async {
    if (_token == null) throw Exception('No autenticado. Inicia sesión.');
    print('📍 Registrando asistencia: $accion...');
    final uri = Uri.parse('$_baseUrl/asistencia');

    final body = jsonEncode({
      'accion': accion,
      'latitud': latitud,
      'longitud': longitud,
    });
    try {
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
        body: body,
      ).timeout(const Duration(seconds: 15));
      final data = jsonDecode(response.body);

      // Código 201 (Created) es el éxito estándar para POST que crea algo
      if ((response.statusCode == 201 || response.statusCode == 200) && data['success'] == true) {
        print('✅ Asistencia registrada: ${data['message']}');
        return data; // Devuelve la respuesta completa (puede incluir 'message', 'data', etc.)
      } else {
        String errorMessage = data['message'] ?? 'Error ${response.statusCode} al registrar.';
        // Mensaje específico si estás fuera de rango (código 403 que definiste)
        if (response.statusCode == 403) {
          errorMessage = data['message'] ?? 'Acción denegada (posiblemente fuera de rango).';
        } else if (response.statusCode == 401) {
          errorMessage = 'Sesión inválida o expirada.';
        } else if (response.statusCode == 409) { // <-- ¡NUEVO! Captura de duplicados
          errorMessage = data['message'] ?? 'Asistencia duplicada.';
        }
        print('❌ Error al registrar asistencia: $errorMessage');
        throw Exception(errorMessage);
      }
    } on SocketException catch (_) {
      throw Exception('Error de conexión al registrar asistencia.');
    } on TimeoutException catch (_) {
      throw Exception('Tiempo de espera agotado al registrar asistencia.');
    } catch (e) {
      print('💥 Error inesperado (registrarAsistencia): $e');
      throw Exception(e.toString().replaceFirst('Exception: ', '')); // Limpia el mensaje
    }
  }


  // --- Método GET HISTORIAL ---
  Future<List<Asistencia>> getHistorial(String periodo, String? fechaInicio, String? fechaFin) async {
    if (_token == null) throw Exception('No autenticado. Inicia sesión.');
    print('📜 Solicitando historial (Periodo: $periodo, Rango: $fechaInicio - $fechaFin)...');

    final queryParams = {'periodo': periodo};
    if (fechaInicio != null) queryParams['fecha_inicio'] = fechaInicio;
    if (fechaFin != null) queryParams['fecha_fin'] = fechaFin;

    final uri = Uri.parse('$_baseUrl/historial').replace(queryParameters: queryParams);
    try {
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
      ).timeout(const Duration(seconds: 20)); // Historial puede tardar un poco más

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true && data['historial'] != null) {
        print('✅ Historial recibido: ${data['historial'].length} registros.');
        // Convertimos la lista de JSONs a lista de objetos Asistencia
        List<Asistencia> historial = (data['historial'] as List)
            .map((item) => Asistencia.fromJson(item as Map<String, dynamic>))
            .toList();
        return historial;
      } else {
        String errorMessage = data['message'] ?? 'Error ${response.statusCode} al obtener historial.';
        if (response.statusCode == 401) errorMessage = 'Sesión inválida o expirada.';
        print('❌ Error al obtener historial: $errorMessage');
        throw Exception(errorMessage);
      }
    } on SocketException catch (_) {
      throw Exception('Error de conexión al cargar el historial.');
    } on TimeoutException catch (_) {
      throw Exception('Tiempo de espera agotado al cargar el historial.');
    } catch (e) {
      print('💥 Error inesperado (getHistorial): $e');
      throw Exception('No se pudo cargar el historial.');
    }
  }

  // --- ¡NUEVO! MÉTODO GET ESTADO ASISTENCIA ---
  Future<Map<String, dynamic>> getEstadoAsistencia() async {
    if (_token == null) throw Exception('No autenticado. Inicia sesión.');
    print('🚦 Solicitando estado de asistencia...');
    //Endpoint de tu API de Laravel [cite: 134]
    final uri = Uri.parse('$_baseUrl/estado-asistencia');

    try {
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_token',
        },
      ).timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        print('✅ Estado recibido: ${data['puede_marcar']} - ${data['mensaje']}');
        // Devuelve el JSON completo: { "puede_marcar": bool, "periodo_id": int, "mensaje": "..." } [cite: 80]
        return data;
      } else {
        String errorMessage = data['message'] ?? 'Error ${response.statusCode}';
        if (response.statusCode == 401) errorMessage = 'Sesión inválida.';
        print('❌ Error al obtener estado: $errorMessage');
        throw Exception(errorMessage);
      }
    } on SocketException catch (_) {
      throw Exception('Error de conexión al verificar estado.');
    } on TimeoutException catch (_) {
      throw Exception('Tiempo de espera agotado al verificar estado.');
    } catch (e) {
      print('💥 Error inesperado (getEstadoAsistencia): $e');
      throw Exception('No se pudo verificar el estado de asistencia.');
    }
  }

} // Fin de la clase ApiService


// Clase auxiliar para errores HTTP específicos (opcional pero útil)
class HttpException implements Exception {
  final String message;
  HttpException(this.message);

  @override
  String toString() => message;
}