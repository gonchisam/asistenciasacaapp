import 'package:flutter/material.dart';

class Asistencia {
  final int id;
  final String uid;
  final String nombre;
  final String accion;
  final String modo;
  final DateTime fechaHora;
  final String fechaHoraFormateada; // String formateado desde Laravel

  Asistencia({
    required this.id,
    required this.uid,
    required this.nombre,
    required this.accion,
    required this.modo,
    required this.fechaHora,
    required this.fechaHoraFormateada,
  });

  factory Asistencia.fromJson(Map<String, dynamic> json) {
    return Asistencia(
      id: json['id'],
      uid: json['uid'],
      nombre: json['nombre'],
      accion: json['accion'],
      modo: json['modo'] ?? 'Desconocido', // 'modo' viene de tu modelo
      // Parsea la fecha_hora original
      fechaHora: DateTime.parse(json['fecha_hora']),
      // Usa el string formateado que viene del backend
      fechaHoraFormateada: json['fecha_hora_formateada'] ?? json['fecha_hora'],
    );
  }

  // Helper para obtener un icono según el modo
  IconData get modoIcon {
    switch (modo.toLowerCase()) {
      case 'movil':
        return Icons.phone_android;
      case 'online': // Asumiendo 'online' para web/manual
        return Icons.desktop_windows;
      case 'offline': // Asumiendo 'offline' para arduino/tarjeta
        return Icons.nfc_outlined; // O Icons.rss_feed
      default:
        return Icons.device_unknown;
    }
  }

  // Helper para obtener un color según la acción
  Color get accionColor {
    return accion.toUpperCase() == 'ENTRADA' ? Colors.green.shade700 : Colors.red.shade700;
  }
}