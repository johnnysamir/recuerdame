import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';
import 'appointment_form_screen.dart';
import 'exam_viewer_screen.dart';

class HomeShell extends StatefulWidget {
  final FamilyGroup family;
  final VoidCallback onSignOut;

  const HomeShell({
    super.key,
    required this.family,
    required this.onSignOut,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  bool _loading = true;
  bool _isSyncing = false;
  bool _pendingReload = false;
  Timer? _realtimeDebounce;
  String? _selectedPatientFilter;
  bool _showPastAppointments = false;

  List<Patient> _patients = [];
  List<Appointment> _appointments = [];
  List<ExamDocument> _exams = [];
  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _realtimeChannel = SupabaseService.instance.subscribeToFamilyChanges(
      familyId: widget.family.id,
      onChanged: _scheduleRealtimeReload,
    );
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    SupabaseService.instance.unsubscribeChannel(_realtimeChannel);
    super.dispose();
  }

  void _scheduleRealtimeReload() {
    _realtimeDebounce?.cancel();
    _realtimeDebounce = Timer(const Duration(milliseconds: 400), _loadAll);
  }

  Future<void> _loadAll() async {
    if (_isSyncing) {
      _pendingReload = true;
      return;
    }
    _isSyncing = true;
    try {
      final results = await Future.wait([
        SupabaseService.instance.getPatients(widget.family.id),
        SupabaseService.instance.getAppointments(widget.family.id),
        SupabaseService.instance.getExamDocuments(widget.family.id),
      ]);

      final patients = results[0] as List<Patient>;
      final appointments = results[1] as List<Appointment>;
      final exams = results[2] as List<ExamDocument>;

      await NotificationService.instance.syncAppointmentReminders(appointments);

      if (mounted) {
        setState(() {
          _patients = patients;
          _appointments = appointments;
          _exams = exams;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al sincronizar: $e')),
        );
      }
    } finally {
      _isSyncing = false;
      if (_pendingReload && mounted) {
        _pendingReload = false;
        unawaited(_loadAll());
      }
    }
  }

  Future<void> _openMaps(String address) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openAppointmentForm({Appointment? existing}) async {
    if (_patients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Primero agrega al menos un integrante de la familia.'),
        ),
      );
      setState(() => _tabIndex = 2);
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AppointmentFormScreen(
          familyId: widget.family.id,
          patients: _patients,
          existing: existing,
        ),
      ),
    );
    if (saved == true) await _loadAll();
  }

  Future<void> _openUploadExam({
    String? patientId,
    String? appointmentId,
  }) async {
    if (_patients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Primero agrega al menos un integrante de la familia.'),
        ),
      );
      setState(() => _tabIndex = 2);
      return;
    }

    final uploaded = await showDialog<bool>(
      context: context,
      builder: (_) => UploadExamDialog(
        familyId: widget.family.id,
        patients: _patients,
        appointments: _appointments,
        initialPatientId: patientId,
        initialAppointmentId: appointmentId,
      ),
    );
    if (uploaded == true) await _loadAll();
  }

  Future<void> _openPatientDialog({Patient? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final relCtrl =
        TextEditingController(text: existing?.relationship ?? 'Familiar');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String selectedColor = existing?.colorHex ?? '#0D9488';

    const palette = [
      '#0D9488',
      '#2563EB',
      '#7C3AED',
      '#DB2777',
      '#EA580C',
      '#16A34A',
      '#DC2626',
    ];

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null
              ? 'Nuevo integrante de la familia'
              : 'Editar integrante'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: relCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Parentesco (Papá, Mamá, Hijo, Abuela...)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alergias / seguro / notas (opcional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  children: palette.map((hex) {
                    final color = Color(
                      int.parse('FF${hex.replaceAll('#', '')}', radix: 16),
                    );
                    final isSelected = selectedColor == hex;
                    return GestureDetector(
                      onTap: () => setLocal(() => selectedColor = hex),
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: color,
                        child: isSelected
                            ? const Icon(Icons.check,
                                color: Colors.white, size: 18)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                try {
                  await SupabaseService.instance.savePatient(
                    id: existing?.id,
                    familyId: widget.family.id,
                    fullName: nameCtrl.text,
                    relationship: relCtrl.text,
                    colorHex: selectedColor,
                    notes: notesCtrl.text,
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error al guardar integrante: $e')),
                    );
                  }
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    relCtrl.dispose();
    notesCtrl.dispose();

    if (saved == true) await _loadAll();
  }

  Widget _buildPatientFilterBar() {
    if (_patients.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          FilterChip(
            label: const Text('Todos'),
            selected: _selectedPatientFilter == null,
            onSelected: (_) => setState(() => _selectedPatientFilter = null),
          ),
          const SizedBox(width: 8),
          ..._patients.map(
            (p) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: CircleAvatar(
                  backgroundColor: p.color,
                  child: Text(
                    p.initials,
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
                label: Text(p.fullName),
                selected: _selectedPatientFilter == p.id,
                onSelected: (_) => setState(
                  () => _selectedPatientFilter =
                      _selectedPatientFilter == p.id ? null : p.id,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentsTab() {
    final now = DateTime.now();
    final filtered = _appointments.where((a) {
      if (_selectedPatientFilter != null &&
          a.patientId != _selectedPatientFilter) {
        return false;
      }
      if (!_showPastAppointments &&
          (a.status != 'scheduled' || a.appointmentAt.isBefore(now))) {
        return false;
      }
      return true;
    }).toList();

    final dateFmt = DateFormat('EEE dd MMM • HH:mm', 'es');

    return Column(
      children: [
        _buildPatientFilterBar(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _showPastAppointments ? 'Todas las citas' : 'Próximas citas',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              TextButton.icon(
                onPressed: () => setState(
                  () => _showPastAppointments = !_showPastAppointments,
                ),
                icon: Icon(
                  _showPastAppointments ? Icons.upcoming : Icons.history,
                  size: 18,
                ),
                label: Text(
                  _showPastAppointments ? 'Solo próximas' : 'Ver historial',
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadAll,
            child: filtered.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 80),
                      Icon(
                        Icons.event_available,
                        size: 64,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _patients.isEmpty
                            ? 'Agrega primero los integrantes en la pestaña Familia'
                            : 'No hay citas registradas en esta vista',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final a = filtered[idx];
                      final patient = a.patient;
                      final accent = patient?.color ??
                          Theme.of(context).colorScheme.primary;
                      final linkedExams = _exams
                          .where((e) => e.appointmentId == a.id)
                          .length;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        clipBehavior: Clip.antiAlias,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: accent, width: 6),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 16,
                                      backgroundColor: accent,
                                      child: Text(
                                        patient?.initials ?? '?',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            patient?.fullName ?? 'Familiar',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          Text(
                                            a.specialty,
                                            style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (a.isWithin24Hours)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.shade100,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          'PRÓXIMA',
                                          style: TextStyle(
                                            color: Colors.orange.shade900,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    PopupMenuButton<String>(
                                      onSelected: (value) async {
                                        try {
                                          if (value == 'edit') {
                                            await _openAppointmentForm(
                                                existing: a);
                                          } else if (value == 'upload') {
                                            await _openUploadExam(
                                              patientId: a.patientId,
                                              appointmentId: a.id,
                                            );
                                          } else if (value == 'done') {
                                            await SupabaseService.instance
                                                .updateAppointmentStatus(
                                                    a.id, 'completed');
                                            await _loadAll();
                                          } else if (value == 'delete') {
                                            await SupabaseService.instance
                                                .deleteAppointment(a.id);
                                            await _loadAll();
                                          }
                                        } catch (e) {
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                    'Error en la acción: $e'),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                            value: 'edit',
                                            child: Text('Editar cita')),
                                        PopupMenuItem(
                                            value: 'upload',
                                            child: Text('Adjuntar examen JPG/PDF')),
                                        PopupMenuItem(
                                            value: 'done',
                                            child: Text('Marcar completada')),
                                        PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Eliminar')),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    const Icon(Icons.schedule, size: 16),
                                    const SizedBox(width: 6),
                                    Text(
                                      dateFmt.format(a.appointmentAt),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w500),
                                    ),
                                    const Spacer(),
                                    Icon(
                                      Icons.notifications_active_outlined,
                                      size: 15,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .secondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Avisos: ${a.reminderHoursBefore}h, 2h, 1h y 30m',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: () => _openMaps(a.address),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.location_on_outlined,
                                          size: 16),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          a.clinicName != null
                                              ? '${a.clinicName} — ${a.address}'
                                              : a.address,
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (a.doctorName != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Médico: ${a.doctorName}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ],
                                if (a.notes != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    a.notes!,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                if (linkedExams > 0) ...[
                                  const SizedBox(height: 8),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: const Icon(Icons.attach_file,
                                        size: 16),
                                    label: Text(
                                      '$linkedExams resultado(s) adjunto(s)',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildExamsTab() {
    final filtered = _exams.where((e) {
      if (_selectedPatientFilter != null &&
          e.patientId != _selectedPatientFilter) {
        return false;
      }
      return true;
    }).toList();

    final dateFmt = DateFormat('dd/MM/yyyy');

    return Column(
      children: [
        _buildPatientFilterBar(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadAll,
            child: filtered.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 80),
                      Icon(
                        Icons.folder_copy_outlined,
                        size: 64,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Todavía no hay exámenes ni laboratorios cargados.\nUsa el botón + para subir fotos JPG o archivos PDF.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 88),
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final doc = filtered[idx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: doc.isPdf
                                ? Colors.red.shade100
                                : Colors.teal.shade100,
                            child: Icon(
                              doc.isPdf
                                  ? Icons.picture_as_pdf
                                  : Icons.image_outlined,
                              color: doc.isPdf
                                  ? Colors.red.shade800
                                  : Colors.teal.shade800,
                            ),
                          ),
                          title: Text(
                            doc.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${doc.patient?.fullName ?? 'Familiar'} • ${dateFmt.format(doc.examDate)} • ${doc.fileType.toUpperCase()}',
                          ),
                          onTap: () => openExamDocument(context, doc),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Eliminar examen'),
                                  content: Text(
                                      '¿Eliminar "${doc.title}" para toda la familia?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('Cancelar'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      child: const Text('Eliminar'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                try {
                                  await SupabaseService.instance
                                      .deleteExamDocument(doc);
                                  await _loadAll();
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'Error al eliminar examen: $e'),
                                      ),
                                    );
                                  }
                                }
                              }
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildFamilyTab() {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 88),
      children: [
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.family.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Comparte este código con los demás miembros de tu familia para que sincronicen sus celulares:',
                  style: TextStyle(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: SelectableText(
                        widget.family.inviteCode,
                        style: theme.textTheme.titleLarge?.copyWith(
                          letterSpacing: 3,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: widget.family.inviteCode),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Código familiar copiado')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copiar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Integrantes / Pacientes (${_patients.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _openPatientDialog(),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Agregar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_patients.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Agrega aquí a cada integrante de la familia (papá, mamá, hijos, abuelos) para asignarles citas y exámenes.',
              ),
            ),
          )
        else
          ..._patients.map(
            (p) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: p.color,
                  child: Text(
                    p.initials,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                title: Text(p.fullName),
                subtitle: Text(
                  p.notes != null
                      ? '${p.relationship} • ${p.notes}'
                      : p.relationship,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _openPatientDialog(existing: p),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            await NotificationService.instance.sendTestNotification();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Notificación de prueba enviada')),
              );
            }
          },
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Probar notificación de recordatorio'),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: widget.onSignOut,
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Citas médicas', 'Exámenes y Labs', 'Mi Familia'];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tabIndex]),
        actions: [
          IconButton(
            tooltip: 'Sincronizar ahora',
            onPressed: _loadAll,
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tabIndex,
              children: [
                _buildAppointmentsTab(),
                _buildExamsTab(),
                _buildFamilyTab(),
              ],
            ),
      floatingActionButton: _tabIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () => _openAppointmentForm(),
              icon: const Icon(Icons.add),
              label: const Text('Nueva cita'),
            )
          : _tabIndex == 1
              ? FloatingActionButton.extended(
                  onPressed: () => _openUploadExam(),
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Subir JPG / PDF'),
                )
              : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Citas',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: 'Exámenes',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'Familia',
          ),
        ],
      ),
    );
  }
}
