import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  SupabaseClient get _client => Supabase.instance.client;
  User? get currentUser => _client.auth.currentUser;

  static const String examsBucket = 'medical-exams';

  // --- AUTENTICACIÓN ---

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    return _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim()},
    );
  }

  Future<void> signOut() async {
    await clearTempExamCache();
    await _client.auth.signOut();
  }

  // --- FAMILIA ---

  Future<FamilyGroup?> getCurrentFamily() async {
    final user = currentUser;
    if (user == null) return null;

    final rows = await _client
        .from('family_members')
        .select('families(id, name, invite_code)')
        .eq('user_id', user.id)
        .limit(1);

    if (rows.isEmpty) return null;
    final familyData = rows.first['families'] as Map<String, dynamic>?;
    if (familyData == null) return null;
    return FamilyGroup.fromMap(familyData);
  }

  Future<FamilyGroup> createFamily({
    required String familyName,
    required String displayName,
  }) async {
    final res = await _client.rpc(
      'create_family_with_admin',
      params: {
        'p_family_name': familyName.trim(),
        'p_display_name': displayName.trim(),
      },
    );
    return FamilyGroup.fromMap(Map<String, dynamic>.from(res as Map));
  }

  Future<FamilyGroup> joinFamilyByCode({
    required String inviteCode,
    required String displayName,
  }) async {
    final res = await _client.rpc(
      'join_family_by_code',
      params: {
        'p_invite_code': inviteCode.trim().toUpperCase(),
        'p_display_name': displayName.trim(),
      },
    );
    return FamilyGroup.fromMap(Map<String, dynamic>.from(res as Map));
  }

  // --- PACIENTES (INTEGRANTES DE LA FAMILIA) ---

  Future<List<Patient>> getPatients(String familyId) async {
    final rows = await _client
        .from('patients')
        .select()
        .eq('family_id', familyId)
        .order('full_name', ascending: true);
    return (rows as List)
        .map((e) => Patient.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> savePatient({
    String? id,
    required String familyId,
    required String fullName,
    required String relationship,
    required String colorHex,
    String? notes,
  }) async {
    final payload = {
      'family_id': familyId,
      'full_name': fullName.trim(),
      'relationship': relationship.trim(),
      'color_hex': colorHex,
      'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
    };
    if (id == null) {
      await _client.from('patients').insert(payload);
    } else {
      await _client.from('patients').update(payload).eq('id', id);
    }
  }

  Future<void> deletePatient(String patientId) async {
    await _client.from('patients').delete().eq('id', patientId);
  }

  // --- CITAS MÉDICAS ---

  Future<List<Appointment>> getAppointments(String familyId) async {
    final rows = await _client
        .from('appointments')
        .select('*, patients(*)')
        .eq('family_id', familyId)
        .order('appointment_at', ascending: true);
    return (rows as List)
        .map((e) => Appointment.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveAppointment({
    String? id,
    required String familyId,
    required String patientId,
    required String specialty,
    String? doctorName,
    String? clinicName,
    required String address,
    required DateTime appointmentAt,
    int reminderHoursBefore = 24,
    String status = 'scheduled',
    String? notes,
  }) async {
    final payload = {
      'family_id': familyId,
      'patient_id': patientId,
      'specialty': specialty.trim(),
      'doctor_name':
          doctorName?.trim().isEmpty == true ? null : doctorName?.trim(),
      'clinic_name':
          clinicName?.trim().isEmpty == true ? null : clinicName?.trim(),
      'address': address.trim(),
      'appointment_at': appointmentAt.toUtc().toIso8601String(),
      'reminder_hours_before': reminderHoursBefore,
      'status': status,
      'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
      if (id == null) 'created_by': currentUser?.id,
    };

    if (id == null) {
      await _client.from('appointments').insert(payload);
    } else {
      await _client.from('appointments').update(payload).eq('id', id);
    }
  }

  Future<void> updateAppointmentStatus(String id, String status) async {
    await _client.from('appointments').update({'status': status}).eq('id', id);
  }

  Future<void> deleteAppointment(String id) async {
    await _client.from('appointments').delete().eq('id', id);
  }

  // --- EXÁMENES Y LABORATORIOS (JPG / PDF) ---

  Future<List<ExamDocument>> getExamDocuments(String familyId) async {
    final rows = await _client
        .from('exam_documents')
        .select('*, patients(*)')
        .eq('family_id', familyId)
        .order('exam_date', ascending: false)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => ExamDocument.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> uploadExamDocument({
    required String familyId,
    required String patientId,
    String? appointmentId,
    required String title,
    required String fileName,
    required Uint8List bytes,
    required String fileType, // 'jpg' o 'pdf'
    required DateTime examDate,
    String? notes,
  }) async {
    final cleanType = fileType.toLowerCase() == 'pdf' ? 'pdf' : 'jpg';
    final mimeType =
        cleanType == 'pdf' ? 'application/pdf' : 'image/jpeg';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath = '$familyId/$patientId/${timestamp}_$safeName';

    await _client.storage.from(examsBucket).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: false),
        );

    try {
      await _client.from('exam_documents').insert({
        'family_id': familyId,
        'patient_id': patientId,
        'appointment_id': appointmentId,
        'title': title.trim(),
        'file_name': fileName,
        'file_type': cleanType,
        'mime_type': mimeType,
        'storage_path': storagePath,
        'file_size_bytes': bytes.length,
        'exam_date': examDate.toIso8601String().split('T').first,
        'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
        'uploaded_by': currentUser?.id,
      });
    } catch (e) {
      // Limpia el archivo en Storage si falla la inserción en DB
      await _client.storage.from(examsBucket).remove([storagePath]);
      rethrow;
    }
  }

  Future<Uint8List> downloadExamBytes(String storagePath) async {
    return _client.storage.from(examsBucket).download(storagePath);
  }

  Future<File> downloadExamToTempFile(ExamDocument doc) async {
    final bytes = await downloadExamBytes(doc.storagePath);
    final dir = await getTemporaryDirectory();
    final examsDir = Directory('${dir.path}/recuerdame_exams');
    if (!await examsDir.exists()) {
      await examsDir.create(recursive: true);
    }
    final safeName = doc.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${examsDir.path}/${doc.id}_$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> clearTempExamCache() async {
    try {
      final dir = await getTemporaryDirectory();
      final examsDir = Directory('${dir.path}/recuerdame_exams');
      if (await examsDir.exists()) {
        await examsDir.delete(recursive: true);
      }
    } catch (_) {
      // Ignora errores de limpieza de caché temporal
    }
  }

  Future<void> deleteExamDocument(ExamDocument doc) async {
    await _client.from('exam_documents').delete().eq('id', doc.id);
    await _client.storage.from(examsBucket).remove([doc.storagePath]);
  }

  // --- SINCRONIZACIÓN EN TIEMPO REAL ---

  RealtimeChannel subscribeToFamilyChanges({
    required String familyId,
    required void Function() onChanged,
  }) {
    final channel = _client.channel('family-sync-$familyId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'appointments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'family_id',
            value: familyId,
          ),
          callback: (_) => onChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'patients',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'family_id',
            value: familyId,
          ),
          callback: (_) => onChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'exam_documents',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'family_id',
            value: familyId,
          ),
          callback: (_) => onChanged(),
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribeChannel(RealtimeChannel? channel) async {
    if (channel != null) {
      await _client.removeChannel(channel);
    }
  }
}
