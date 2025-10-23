import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quickalert/quickalert.dart';
import 'package:intl/intl.dart';
// ¡QUITAMOS ESTA IMPORTACIÓN PORQUE layoutPdf NO LA NECESITA DIRECTAMENTE!
// import 'dart:typed_data';

// Imports para el PDF
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/asistencia.dart';
import '../provider/auth_provider.dart';

class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  // Estado para el Future
  late Future<List<Asistencia>> _historialFuture;

  // Estado para guardar la lista y usarla en el PDF
  List<Asistencia> _listaHistorial = [];

  // --- ESTADO DE FILTROS MODIFICADO ---
  String _periodoSeleccionado = 'todos';
  DateTimeRange? _rangoFechasSeleccionado;
  String _filtroActivoDisplay = 'Ver Todo';
  // --- FIN ESTADO DE FILTROS ---

  // Mapa para los valores del Dropdown
  final Map<String, String> _periodos = {
    'todos': 'Ver Todo',
    'dia': 'Hoy',
    'semana': 'Esta Semana',
    'mes': 'Este Mes',
  };


  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  // --- MODIFICADO: Ahora envía periodo Y rango de fechas ---
  void _cargarDatos() {
    setState(() {
      _listaHistorial = [];
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Formatea el rango de fechas si existe
    String? fechaISOInicio;
    String? fechaISOFin;
    if (_rangoFechasSeleccionado != null) {
      // "YYYY-MM-DD"
      fechaISOInicio = _rangoFechasSeleccionado!.start.toIso8601String().substring(0, 10);
      fechaISOFin = _rangoFechasSeleccionado!.end.toIso8601String().substring(0, 10);
    }

    setState(() {
      // Pasa ambos filtros al provider
      _historialFuture = authProvider.getHistorial(_periodoSeleccionado, fechaISOInicio, fechaISOFin);
    });
  }

  Future<void> _recargarHistorial() async {
    _cargarDatos();
    await _historialFuture;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Historial de Asistencia'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Exportar a PDF',
            onPressed: _listaHistorial.isEmpty ? null : _generarPdf,
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Fila de Filtros (Dropdown + Botón de Calendario)
          _buildFiltros(),

          // 2. Texto que muestra el filtro activo
          _buildFiltroActivoDisplay(),

          // 3. La lista (ahora dentro de un Expanded)
          Expanded(
            child: RefreshIndicator(
              onRefresh: _recargarHistorial,
              child: FutureBuilder<List<Asistencia>>(
                future: _historialFuture,
                builder: (context, snapshot) {

                  // --- 1. Estado de Carga ---
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  // --- 2. Estado de Error ---
                  if (snapshot.hasError) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) setState(() => _listaHistorial = []);
                    });
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline, color: Colors.red[700], size: 50),
                            const SizedBox(height: 16),
                            Text(
                              'Error: ${snapshot.error.toString().replaceFirst("Exception: ", "")}',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.red[700], fontSize: 16),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton(
                              onPressed: _recargarHistorial,
                              child: const Text('Intentar de nuevo'),
                            )
                          ],
                        ),
                      ),
                    );
                  }

                  // --- 3. Estado de Éxito (con datos) ---
                  if (snapshot.hasData) {
                    final historial = snapshot.data!;

                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        setState(() {
                          _listaHistorial = historial;
                        });
                      }
                    });


                    // 3.1 Si no hay registros
                    if (historial.isEmpty) {
                      return LayoutBuilder(
                          builder: (context, constraints) {
                            return SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.list_alt, color: Colors.grey, size: 60),
                                      const SizedBox(height: 16),
                                      Text(
                                        'No hay registros para "${_filtroActivoDisplay}".', // Mensaje dinámico
                                        style: TextStyle(fontSize: 17, color: Colors.grey),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Desliza hacia abajo para actualizar.',
                                        style: TextStyle(fontSize: 14, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }
                      );
                    }

                    // 3.2 Mostrar la lista de registros
                    return ListView.builder(
                      padding: const EdgeInsets.only(top: 8.0, left: 8.0, right: 8.0, bottom: 20.0),
                      itemCount: historial.length,
                      itemBuilder: (context, index) {
                        final asistencia = historial[index];
                        return _buildHistorialTile(asistencia);
                      },
                    );
                  }

                  // --- 4. Estado por defecto ---
                  return const Center(child: Text('Iniciando carga...'));
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- ¡WIDGET DE FILTROS MODIFICADO! ---
  Widget _buildFiltros() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      color: Colors.white,
      child: Row(
        children: [
          // 1. Dropdown de Periodos
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _periodoSeleccionado,
              decoration: InputDecoration(
                  labelText: 'Filtrar Periodo',
                  prefixIcon: Icon(Icons.filter_list_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0)
              ),
              items: _periodos.entries.map((entry) {
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(entry.value),
                );
              }).toList(),
              // --- ¡MODIFICADO! ---
              onChanged: (String? nuevoValor) {
                // Al seleccionar un periodo, limpiamos el rango de fechas
                if (nuevoValor != null) {
                  setState(() {
                    _periodoSeleccionado = nuevoValor;
                    _rangoFechasSeleccionado = null; // <-- Clave
                    _filtroActivoDisplay = _periodos[nuevoValor]!; // Actualiza el texto
                  });
                  _cargarDatos();
                }
              },
            ),
          ),
          const SizedBox(width: 8),
          // 2. Botón de Calendario (ahora para rango)
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Buscar por rango de fechas',
            onPressed: _seleccionarRangoFechas, // <-- ¡CAMBIADO!
            style: IconButton.styleFrom(
              backgroundColor: Colors.grey[200],
              padding: const EdgeInsets.all(12),
            ),
          ),
        ],
      ),
    );
  }

  /// Muestra el filtro que está activo actualmente
  Widget _buildFiltroActivoDisplay() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 12.0),
      child: Text(
        'Mostrando: $_filtroActivoDisplay',
        style: TextStyle(
          fontStyle: FontStyle.italic,
          color: Colors.grey[700],
        ),
      ),
    );
  }

  // --- ¡FUNCIÓN DE CALENDARIO MODIFICADA! ---
  /// Muestra el DateRangePicker y actualiza el estado
  Future<void> _seleccionarRangoFechas() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      initialDateRange: _rangoFechasSeleccionado ??
          DateTimeRange(
            start: DateTime.now().subtract(const Duration(days: 7)),
            end: DateTime.now(),
          ),
      firstDate: DateTime(2020), // Límite inferior
      lastDate: DateTime.now().add(const Duration(days: 1)), // Límite superior (mañana)
      helpText: 'Selecciona un rango de fechas',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );

    // Si el usuario selecciona un rango
    if (picked != null && picked != _rangoFechasSeleccionado) {
      setState(() {
        _rangoFechasSeleccionado = picked;
        _periodoSeleccionado = 'todos'; // <-- Clave: resetea el dropdown

        // Usamos 'd/M/y' para el formato dia/mes/año
        final f = DateFormat('d/M/y');

        _filtroActivoDisplay = 'Rango: ${f.format(picked.start)} - ${f.format(picked.end)}';
      });
      _cargarDatos();
    }
  }


  /// Widget helper para construir cada item (ListTile) del historial
  Widget _buildHistorialTile(Asistencia asistencia) {
    // ... (Este widget helper queda exactamente igual)
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5.0),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).primaryColorLight.withOpacity(0.5),
          child: Icon(
            asistencia.modoIcon,
            color: Theme.of(context).primaryColor,
            size: 26,
          ),
        ),
        title: Text(
          asistencia.accion.toUpperCase(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: asistencia.accionColor,
          ),
        ),
        subtitle: Text(
          '${asistencia.fechaHoraFormateada}\nModo: ${asistencia.modo}',
          style: TextStyle(color: Colors.grey[700], height: 1.4),
        ),
        isThreeLine: true,
        dense: true,
      ),
    );
  }

  // --- ¡FUNCIONES DE PDF MODIFICADAS! ---

  /// 1. Función principal llamada por el botón
  Future<void> _generarPdf() async {
    QuickAlert.show(
      context: context,
      type: QuickAlertType.loading,
      title: 'Generando PDF',
      text: 'Por favor, espera...',
      barrierDismissible: false,
    );

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final String nombreEstudiante = authProvider.estudiante?.nombreCompleto ?? 'Estudiante';
      final String ciEstudiante = authProvider.estudiante?.ciSeguro ?? 'N/A';
      final String carrera = authProvider.estudiante?.carrera ?? 'N/A';
      final String anioTexto = authProvider.estudiante?.anio ?? 'N/A'; // Ya es String
      final String periodoActual = _filtroActivoDisplay;

      final doc = await _crearDocumentoPdf(
        nombreEstudiante,
        ciEstudiante,
        carrera,
        anioTexto,
        periodoActual,
        _listaHistorial,
      );

      Navigator.pop(context); // Cierra el diálogo de carga

      // --- ¡CORRECCIÓN: VOLVEMOS A layoutPdf! ---
      // Esta función muestra la vista previa con opciones de guardar, imprimir Y compartir.
      await Printing.layoutPdf(
        // El 'onLayout' necesita una función que devuelva los bytes del PDF.
        // doc.save() hace exactamente eso de forma asíncrona.
        onLayout: (PdfPageFormat format) async => doc.save(),
        // Opcional: puedes darle un nombre al trabajo de impresión
        name: 'historial-asistencia-$ciEstudiante.pdf',
      );
      // --- FIN CORRECCIÓN ---

    } catch (e) {
      Navigator.pop(context);
      QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        title: 'Error al generar PDF',
        text: e.toString(),
      );
    }
  }

  /// 2. Lógica de creación del documento
  Future<pw.Document> _crearDocumentoPdf(
      String nombreEstudiante,
      String ciEstudiante,
      String carrera,
      String anio, // <-- Ya es texto
      String periodoActual,
      List<Asistencia> historial,
      ) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Header(
              level: 0,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Historial de Asistencia', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
                  pw.Text(DateFormat('d/M/y').format(DateTime.now())),
                ],
              ),
            ),
            pw.Divider(),

            _buildInfoPdfRow('Estudiante:', nombreEstudiante),
            _buildInfoPdfRow('C.I.:', ciEstudiante),
            _buildInfoPdfRow('Carrera:', carrera),
            _buildInfoPdfRow('Año:', anio), // <-- Se imprime el texto
            _buildInfoPdfRow('Filtro:', periodoActual),
            pw.SizedBox(height: 20),

            _buildTablaPdf(historial),
          ];
        },
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Página ${context.pageNumber} de ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 12),
            ),
          );
        },
      ),
    );

    return doc;
  }

  /// Ayuda a crear las filas de información del estudiante
  pw.Widget _buildInfoPdfRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.Container(
            width: 70,
            child: pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ),
          pw.Expanded(
            child: pw.Text(value),
          ),
        ],
      ),
    );
  }

  /// 3. Widget Helper para construir la tabla del PDF
  pw.Widget _buildTablaPdf(List<Asistencia> historial) {
    final headers = ['Fecha y Hora', 'Acción', 'Modo'];
    final data = historial.map((item) {
      return [
        item.fechaHoraFormateada,
        item.accion,
        item.modo,
      ];
    }).toList();

    return pw.Table.fromTextArray(
      headers: headers,
      data: data,
      border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 10),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
      cellStyle: const pw.TextStyle(fontSize: 9),
      cellHeight: 30,
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.center,
      },
      cellPadding: const pw.EdgeInsets.all(5),
    );
  }

// --- ¡FUNCIÓN _convertirAnioATexto ELIMINADA! ---

// --- FIN FUNCIONES PDF ---
}