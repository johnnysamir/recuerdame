import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/supabase_service.dart';

class AppointmentFormScreen extends StatefulWidget {
  final String familyId;
  final List<Patient> patients;
  final Appointment? existing;

  const AppointmentFormScreen({
    super.key,
    required this.familyId,
    required this.patients,
    this.existing,
  });

  @override
  State<AppointmentFormScreen> createState() => _AppointmentFormScreenState();
}

class _AppointmentFormScreenState extends State<AppointmentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _specialtyCtrl = TextEditingController();
  final _doctorCtrl = TextEditingController();
  final _clinicCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late String _patientId;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  int _reminderHours = 24;
  bool _saving = false;

  static const _commonSpecialties = [
    'Medicina General',
    'Pediatría',
    'Odontología',
    'Laboratorio',
    'Cardiología',
    'Oftalmología',
    'Dermatología',
    'Ginecología',
    'Traumatología',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _patientId = e.patientId;
      _specialtyCtrl.text = e.specialty;
      _doctorCtrl.text = e.doctorName ?? '';
      _clinicCtrl.text = e.clinicName ?? '';
      _addressCtrl.text = e.address;
      _notesCtrl.text = e.notes ?? '';
      _selectedDate = DateTime(
        e.appointmentAt.year,
        e.appointmentAt.month,
        e.appointmentAt.day,
      );
      _selectedTime = TimeOfDay(
        hour: e.appointmentAt.hour,
        minute: e.appointmentAt.minute,
      );
      _reminderHours = e.reminderHoursBefore;
    } else {
      _patientId = widget.patients.first.id;
      final tomorrow = DateTime.now().add(const Duration(days: 2));
      _selectedDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
      _selectedTime = const TimeOfDay(hour: 9, minute: 0);
    }
  }

  @override
  void dispose() {
    _specialtyCtrl.dispose();
    _doctorCtrl.dispose();
    _clinicCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final appointmentAt = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    try {
      await SupabaseService.instance.saveAppointment(
        id: widget.existing?.id,
        familyId: widget.familyId,
        patientId: _patientId,
        specialty: _specialtyCtrl.text,
        doctorName: _doctorCtrl.text,
        clinicName: _clinicCtrl.text,
        address: _addressCtrl.text,
        appointmentAt: appointmentAt,
        reminderHoursBefore: _reminderHours,
        status: widget.existing?.status ?? 'scheduled',
        notes: _notesCtrl.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar cita: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('EEE, dd MMM yyyy', 'es');
    final isEdit = widget.existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Editar cita médica' : 'Nueva cita médica'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<String>(
              initialValue: _patientId,
              decoration: const InputDecoration(
                labelText: 'Paciente (integrante de la familia)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
              items: widget.patients
                  .map(
                    (p) => DropdownMenuItem(
                      value: p.id,
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: p.color,
                          ),
                          const SizedBox(width: 10),
                          Text('${p.fullName} (${p.relationship})'),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _patientId = v);
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _specialtyCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Especialidad *',
                hintText: 'Ej. Pediatría, Laboratorio, Cardiología',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.medical_information_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Ingresa la especialidad' : null,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _commonSpecialties
                  .map(
                    (s) => ActionChip(
                      label: Text(s, style: const TextStyle(fontSize: 12)),
                      onPressed: () => setState(() => _specialtyCtrl.text = s),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today),
                    label: Text(dateFmt.format(_selectedDate)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time),
                    label: Text(_selectedTime.format(context)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _addressCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Dirección *',
                hintText: 'Calle, número, consultorio o edificio',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Ingresa la dirección' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _clinicCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Clínica / Hospital (opcional)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.local_hospital_outlined),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _doctorCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Médico (opcional)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              initialValue: _reminderHours,
              decoration: const InputDecoration(
                labelText: 'Recordatorio principal',
                helperText: 'Además te avisaremos 2 h, 1 h y 30 min antes',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.notifications_active_outlined),
              ),
              items: const [
                DropdownMenuItem(value: 24, child: Text('24 horas antes (recomendado)')),
                DropdownMenuItem(value: 48, child: Text('48 horas antes')),
                DropdownMenuItem(value: 12, child: Text('12 horas antes')),
                DropdownMenuItem(value: 4, child: Text('4 horas antes')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _reminderHours = v);
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notas / Preparación (opcional)',
                hintText: 'Ej. Ir en ayunas, llevar carnet o exámenes previos',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Guardando...' : 'Guardar cita'),
            ),
          ],
        ),
      ),
    );
  }
}
