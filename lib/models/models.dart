import 'package:material_ui/material_ui.dart';

class FamilyGroup {
  final String id;
  final String name;
  final String inviteCode;

  const FamilyGroup({
    required this.id,
    required this.name,
    required this.inviteCode,
  });

  factory FamilyGroup.fromMap(Map<String, dynamic> map) {
    return FamilyGroup(
      id: map['id'] as String,
      name: map['name'] as String,
      inviteCode: map['invite_code'] as String,
    );
  }
}

class Patient {
  final String id;
  final String familyId;
  final String fullName;
  final String relationship;
  final DateTime? birthDate;
  final String colorHex;
  final String? notes;

  const Patient({
    required this.id,
    required this.familyId,
    required this.fullName,
    required this.relationship,
    this.birthDate,
    required this.colorHex,
    this.notes,
  });

  Color get color {
    final clean = colorHex.replaceAll('#', '');
    final value = int.tryParse('FF$clean', radix: 16);
    return value != null ? Color(value) : const Color(0xFF0D9488);
  }

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  factory Patient.fromMap(Map<String, dynamic> map) {
    return Patient(
      id: map['id'] as String,
      familyId: map['family_id'] as String,
      fullName: map['full_name'] as String,
      relationship: (map['relationship'] as String?) ?? 'Familiar',
      birthDate: map['birth_date'] != null
          ? DateTime.tryParse(map['birth_date'] as String)
          : null,
      colorHex: (map['color_hex'] as String?) ?? '#0D9488',
      notes: map['notes'] as String?,
    );
  }
}

class Appointment {
  final String id;
  final String familyId;
  final String patientId;
  final String specialty;
  final String? doctorName;
  final String? clinicName;
  final String address;
  final DateTime appointmentAt;
  final int reminderHoursBefore;
  final String status; // scheduled | completed | cancelled
  final String? notes;
  final Patient? patient;

  const Appointment({
    required this.id,
    required this.familyId,
    required this.patientId,
    required this.specialty,
    this.doctorName,
    this.clinicName,
    required this.address,
    required this.appointmentAt,
    this.reminderHoursBefore = 24,
    this.status = 'scheduled',
    this.notes,
    this.patient,
  });

  bool get isUpcoming =>
      status == 'scheduled' && appointmentAt.isAfter(DateTime.now());

  bool get isWithin24Hours {
    final diff = appointmentAt.difference(DateTime.now());
    return status == 'scheduled' && !diff.isNegative && diff.inHours <= 24;
  }

  factory Appointment.fromMap(Map<String, dynamic> map) {
    final patientMap = map['patients'] as Map<String, dynamic>?;
    return Appointment(
      id: map['id'] as String,
      familyId: map['family_id'] as String,
      patientId: map['patient_id'] as String,
      specialty: map['specialty'] as String,
      doctorName: map['doctor_name'] as String?,
      clinicName: map['clinic_name'] as String?,
      address: map['address'] as String,
      appointmentAt: DateTime.parse(map['appointment_at'] as String).toLocal(),
      reminderHoursBefore: (map['reminder_hours_before'] as int?) ?? 24,
      status: (map['status'] as String?) ?? 'scheduled',
      notes: map['notes'] as String?,
      patient: patientMap != null ? Patient.fromMap(patientMap) : null,
    );
  }
}

class ExamDocument {
  final String id;
  final String familyId;
  final String patientId;
  final String? appointmentId;
  final String title;
  final String fileName;
  final String fileType; // jpg | pdf
  final String mimeType;
  final String storagePath;
  final int? fileSizeBytes;
  final DateTime examDate;
  final String? notes;
  final Patient? patient;

  const ExamDocument({
    required this.id,
    required this.familyId,
    required this.patientId,
    this.appointmentId,
    required this.title,
    required this.fileName,
    required this.fileType,
    required this.mimeType,
    required this.storagePath,
    this.fileSizeBytes,
    required this.examDate,
    this.notes,
    this.patient,
  });

  bool get isPdf => fileType.toLowerCase() == 'pdf';

  factory ExamDocument.fromMap(Map<String, dynamic> map) {
    final patientMap = map['patients'] as Map<String, dynamic>?;
    return ExamDocument(
      id: map['id'] as String,
      familyId: map['family_id'] as String,
      patientId: map['patient_id'] as String,
      appointmentId: map['appointment_id'] as String?,
      title: map['title'] as String,
      fileName: map['file_name'] as String,
      fileType: map['file_type'] as String,
      mimeType: map['mime_type'] as String,
      storagePath: map['storage_path'] as String,
      fileSizeBytes: map['file_size_bytes'] as int?,
      examDate: DateTime.parse(map['exam_date'] as String),
      notes: map['notes'] as String?,
      patient: patientMap != null ? Patient.fromMap(patientMap) : null,
    );
  }
}
