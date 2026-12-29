import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/models.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _isSyncing = false;
  List<Appointment>? _pendingSyncAppointments;

  static const String _channelId = 'recuerdame_citas_24h';
  static const String _channelName = 'Recordatorios de citas médicas';
  static const String _channelDescription =
      'Alertas con 24 horas de anticipación para citas médicas familiares.';

  Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (e) {
      debugPrint('No se pudo obtener zona horaria local, usando UTC: $e');
      tz.setLocalLocation(tz.UTC);
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings: settings);

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.requestNotificationsPermission();
      await androidPlugin.requestExactAlarmsPermission();
    }

    _initialized = true;
  }

  NotificationDetails _details() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        styleInformation: BigTextStyleInformation(''),
      ),
    );
  }

  int _notificationIdFor(String appointmentId, {int offset = 0}) {
    // Genera un entero positivo determinístico de 31 bits por cita
    final base = appointmentId.hashCode & 0x3FFFFFFF;
    return (base + offset) & 0x7FFFFFFF;
  }

  Future<void> syncAppointmentReminders(List<Appointment> appointments) async {
    if (_isSyncing) {
      _pendingSyncAppointments = List<Appointment>.from(appointments);
      return;
    }
    _isSyncing = true;
    try {
      await _runSync(appointments);
      while (_pendingSyncAppointments != null) {
        final next = _pendingSyncAppointments!;
        _pendingSyncAppointments = null;
        await _runSync(next);
      }
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _runSync(List<Appointment> appointments) async {
    if (!_initialized) await init();

    await _plugin.cancelAll();
    final now = DateTime.now();
    final timeFmt = DateFormat('dd/MM HH:mm');

    for (final appt in appointments) {
      if (appt.status != 'scheduled') continue;
      if (!appt.appointmentAt.isAfter(now)) continue;

      final patientName = appt.patient?.fullName ?? 'Familiar';
      final reminderTime = appt.appointmentAt
          .subtract(Duration(hours: appt.reminderHoursBefore));

      final title = 'Cita próxima: $patientName (${appt.specialty})';
      final body =
          'Fecha y hora: ${timeFmt.format(appt.appointmentAt)}\nDirección: ${appt.address}';

      if (reminderTime.isAfter(now)) {
        await _scheduleOne(
          id: _notificationIdFor(appt.id, offset: 1),
          when: reminderTime,
          title: title,
          body: 'En ${appt.reminderHoursBefore} h • $body',
          payload: appt.id,
        );
      } else {
        // Si la cita se agendó con menos de 24h de antelación, avisar 2h antes si aún alcanza
        final twoHoursBefore =
            appt.appointmentAt.subtract(const Duration(hours: 2));
        if (twoHoursBefore.isAfter(now)) {
          await _scheduleOne(
            id: _notificationIdFor(appt.id, offset: 2),
            when: twoHoursBefore,
            title: 'Cita hoy: $patientName (${appt.specialty})',
            body: 'En 2 h • $body',
            payload: appt.id,
          );
        }
      }
    }
  }

  Future<void> _scheduleOne({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    required String payload,
  }) async {
    final scheduledDate = tz.TZDateTime.from(when, tz.local);
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _details(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
      );
    } catch (e) {
      // Fallback si el usuario no otorgó permiso de alarma exacta
      debugPrint('Fallback a alarma inexacta: $e');
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    }
  }

  Future<void> sendTestNotification() async {
    if (!_initialized) await init();
    await _plugin.show(
      id: 999999,
      title: 'Recuérdame está activo',
      body: 'Recibirás alertas 24 horas antes de cada cita médica familiar.',
      notificationDetails: _details(),
    );
  }
}
