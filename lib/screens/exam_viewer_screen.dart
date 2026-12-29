import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';

import '../models/models.dart';
import '../services/supabase_service.dart';

class UploadExamDialog extends StatefulWidget {
  final String familyId;
  final List<Patient> patients;
  final List<Appointment> appointments;
  final String? initialPatientId;
  final String? initialAppointmentId;

  const UploadExamDialog({
    super.key,
    required this.familyId,
    required this.patients,
    required this.appointments,
    this.initialPatientId,
    this.initialAppointmentId,
  });

  @override
  State<UploadExamDialog> createState() => _UploadExamDialogState();
}

class _UploadExamDialogState extends State<UploadExamDialog> {
  final _titleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late String _patientId;
  String? _appointmentId;
  DateTime _examDate = DateTime.now();

  Uint8List? _bytes;
  String? _fileName;
  String? _fileType; // 'jpg' | 'pdf'
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _patientId = widget.initialPatientId ?? widget.patients.first.id;
    _appointmentId = widget.initialAppointmentId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (xfile == null) return;
      final bytes = await xfile.readAsBytes();
      setState(() {
        _bytes = bytes;
        _fileName = xfile.name.toLowerCase().endsWith('.jpg') ||
                xfile.name.toLowerCase().endsWith('.jpeg')
            ? xfile.name
            : '${xfile.name}.jpg';
        _fileType = 'jpg';
        _error = null;
        if (_titleCtrl.text.trim().isEmpty) {
          _titleCtrl.text = 'Resultado de examen';
        }
      });
    } catch (e) {
      setState(() => _error = 'No se pudo obtener la imagen: $e');
    }
  }

  Future<void> _pickFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg'],
      );
      if (files.isEmpty) return;
      final picked = files.first;
      final data = await picked.xFile.readAsBytes();
      if (data.isEmpty) {
        setState(() => _error = 'El archivo seleccionado está vacío.');
        return;
      }
      final ext = (picked.extension ?? '').toLowerCase();
      setState(() {
        _bytes = data;
        _fileName = picked.name;
        _fileType = ext == 'pdf' ? 'pdf' : 'jpg';
        _error = null;
        if (_titleCtrl.text.trim().isEmpty) {
          _titleCtrl.text = picked.name.replaceAll(RegExp(r'\.[^.]+$'), '');
        }
      });
    } catch (e) {
      setState(() => _error = 'Error al elegir archivo: $e');
    }
  }

  static const int _maxFileSizeBytes = 15 * 1024 * 1024; // 15 MB

  Future<void> _upload() async {
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Escribe un título para el examen o laboratorio.');
      return;
    }
    if (_bytes == null || _fileName == null || _fileType == null) {
      setState(() => _error = 'Selecciona una foto JPG o un archivo PDF.');
      return;
    }
    if (_bytes!.length > _maxFileSizeBytes) {
      setState(() => _error = 'El archivo supera el límite máximo de 15 MB.');
      return;
    }

    setState(() {
      _uploading = true;
      _error = null;
    });

    try {
      await SupabaseService.instance.uploadExamDocument(
        familyId: widget.familyId,
        patientId: _patientId,
        appointmentId: _appointmentId,
        title: _titleCtrl.text,
        fileName: _fileName!,
        bytes: _bytes!,
        fileType: _fileType!,
        examDate: _examDate,
        notes: _notesCtrl.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = 'Error al subir archivo: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd/MM/yyyy');
    final patientAppointments = widget.appointments
        .where((a) => a.patientId == _patientId)
        .toList();

    if (_appointmentId != null &&
        !patientAppointments.any((a) => a.id == _appointmentId)) {
      _appointmentId = null;
    }

    return AlertDialog(
      title: const Text('Subir examen o laboratorio'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _patientId,
                decoration: const InputDecoration(
                  labelText: 'Paciente',
                  border: OutlineInputBorder(),
                ),
                items: widget.patients
                    .map(
                      (p) => DropdownMenuItem(
                        value: p.id,
                        child: Text(p.fullName),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _patientId = v;
                      _appointmentId = null;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Título del resultado *',
                  hintText: 'Ej. Hemograma completo, Radiografía',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              if (patientAppointments.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: _appointmentId,
                  decoration: const InputDecoration(
                    labelText: 'Vincular a una cita (opcional)',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sin cita específica'),
                    ),
                    ...patientAppointments.map(
                      (a) => DropdownMenuItem<String?>(
                        value: a.id,
                        child: Text(
                          '${a.specialty} (${dateFmt.format(a.appointmentAt)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _appointmentId = v),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _examDate,
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now().add(const Duration(days: 30)),
                  );
                  if (picked != null) setState(() => _examDate = picked);
                },
                icon: const Icon(Icons.calendar_month),
                label: Text('Fecha del examen: ${dateFmt.format(_examDate)}'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _uploading
                        ? null
                        : () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Foto'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _uploading
                        ? null
                        : () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galería'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _uploading ? null : _pickFile,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('PDF / JPG'),
                  ),
                ],
              ),
              if (_fileName != null) ...[
                const SizedBox(height: 10),
                Chip(
                  avatar: Icon(
                    _fileType == 'pdf'
                        ? Icons.picture_as_pdf
                        : Icons.image_outlined,
                    size: 18,
                  ),
                  label: Text(
                    '$_fileName (${(_bytes!.length / 1024).toStringAsFixed(0)} KB)',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Observaciones (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _uploading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _uploading ? null : _upload,
          child: Text(_uploading ? 'Subiendo...' : 'Guardar'),
        ),
      ],
    );
  }
}

class ExamImageViewerScreen extends StatefulWidget {
  final ExamDocument doc;

  const ExamImageViewerScreen({super.key, required this.doc});

  @override
  State<ExamImageViewerScreen> createState() => _ExamImageViewerScreenState();
}

class _ExamImageViewerScreenState extends State<ExamImageViewerScreen> {
  Uint8List? _bytes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await SupabaseService.instance
          .downloadExamBytes(widget.doc.storagePath);
      if (mounted) setState(() => _bytes = data);
    } catch (e) {
      if (mounted) setState(() => _error = 'Error al cargar imagen: $e');
    }
  }

  Future<void> _openExternal() async {
    try {
      final file =
          await SupabaseService.instance.downloadExamToTempFile(widget.doc);
      await OpenFilex.open(file.path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir externamente: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.doc.title),
        actions: [
          IconButton(
            tooltip: 'Abrir en visor externo',
            onPressed: _openExternal,
            icon: const Icon(Icons.open_in_new),
          ),
        ],
      ),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!),
              )
            : _bytes == null
                ? const CircularProgressIndicator()
                : InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 5.0,
                    child: Image.memory(_bytes!),
                  ),
      ),
    );
  }
}

Future<void> openExamDocument(BuildContext context, ExamDocument doc) async {
  if (!doc.isPdf) {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ExamImageViewerScreen(doc: doc)),
    );
    return;
  }

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Descargando PDF...'),
      duration: Duration(seconds: 2),
    ),
  );
  try {
    final file = await SupabaseService.instance.downloadExamToTempFile(doc);
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se encontró visor de PDF: ${result.message}')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al abrir PDF: $e')),
      );
    }
  }
}
