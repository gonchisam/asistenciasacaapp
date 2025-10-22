// lib/models/estudiante.dart

class Estudiante {
  final int id;
  final String uid;
  final String nombre;
  final String? primerApellido;   // <-- Corregido: Permite null
  final String? segundoApellido;  // <-- Corregido: Permite null
  final String? ci;                 // <-- Corregido: Permite null
  final String? correo;             // <-- Corregido: Permite null
  final String? carrera;
  final String? celular;
  final String? fechaNacimiento;
  final String? sexo;
  final int? anio;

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
  // AHORA ES A PRUEBA DE NULLS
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
      id: asInt(json['id']) ?? 0, // Id no debería ser null, pero por si acaso
      uid: asString(json['uid']) ?? '', // Uid no debería ser null
      nombre: asString(json['nombre']) ?? 'Sin Nombre', // Nombre no debería ser null
      primerApellido: asString(json['primer_apellido']),
      segundoApellido: asString(json['segundo_apellido']),
      ci: asString(json['ci']),
      correo: asString(json['correo']),
      carrera: asString(json['carrera']),
      celular: asString(json['celular']),
      fechaNacimiento: asString(json['fecha_nacimiento']),
      sexo: asString(json['sexo']),
      anio: asInt(json['año']),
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
