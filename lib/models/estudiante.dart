// lib/models/estudiante.dart

class Estudiante {
  final int id;
  final String uid;
  final String nombre;
  final String? primerApellido;
  final String? segundoApellido;
  final String? ci;
  final String? correo;
  final String? carrera;
  final String? celular;
  final String? fechaNacimiento;
  final String? sexo;
  // --- ¡CORREGIDO! De int? a String? ---
  final String? anio;
  // --- FIN CORRECCIÓN ---

  Estudiante({
    required this.id,
    required this.uid,
    required this.nombre,
    this.primerApellido,
    this.segundoApellido,
    this.ci,
    this.correo,
    this.carrera,
    this.celular,
    this.fechaNacimiento,
    this.sexo,
    this.anio,
  });

  // Constructor factory para crear una instancia desde el JSON de la API
  factory Estudiante.fromJson(Map<String, dynamic> json) {
    // Función helper para convertir a String de forma segura
    String? asString(dynamic value) {
      return value?.toString();
    }

    // Función helper para convertir a int de forma segura
    int? asInt(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      return int.tryParse(value.toString());
    }

    return Estudiante(
      id: asInt(json['id']) ?? 0,
      uid: asString(json['uid']) ?? '',
      nombre: asString(json['nombre']) ?? 'Sin Nombre',
      primerApellido: asString(json['primer_apellido']),
      segundoApellido: asString(json['segundo_apellido']),
      ci: asString(json['ci']),
      correo: asString(json['correo']),
      carrera: asString(json['carrera']),
      celular: asString(json['celular']),
      fechaNacimiento: asString(json['fecha_nacimiento']),
      sexo: asString(json['sexo']),
      // --- ¡CORREGIDO! Usa asString en lugar de asInt ---
      anio: asString(json['año']), // Lee el JSON 'año' como String
      // --- FIN CORRECCIÓN ---
    );
  }

  // Método helper para obtener el nombre completo (ahora maneja nulls)
  String get nombreCompleto {
    return '$nombre ${primerApellido ?? ''} ${segundoApellido ?? ''}'.trim();
  }

  // Getters seguros para mostrar en la UI (en caso de que sean nulos)
  String get ciSeguro {
    return ci ?? 'N/A';
  }

  String get correoSeguro {
    return correo ?? 'N/A';
  }
}