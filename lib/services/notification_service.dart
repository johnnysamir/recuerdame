import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/models.dart';

class ScheduledReminder {
  final int offsetId;
  final DateTime when;
  final String label;

  const ScheduledReminder({
    required this.offsetId,
    required this.when,
    required this.label,
  });
}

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
      'Alertas con 24 h, 2 h, 1 h y 30 min de anticipación para citas médicas familiares.';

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

  int _stableHash(String input) {
    // FNV-1a 32-bit determinístico entre sesiones
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x0FFFFFFF;
  }

  int _notificationIdFor(String appointmentId, {required int offset}) {
    final base = _stableHash(appointmentId);
    return ((base << 3) + (offset & 0x07)) & 0x7FFFFFFF;
  }

  /// Construye la lista de alertas futuras para una cita:
  /// principal (por defecto 24h) + 2h + 1h + 30min antes.
  @visibleForTesting
  static List<ScheduledReminder> buildReminderSchedule(
    Appointment appt,
    DateTime now,
  ) {
    if (appt.status != 'scheduled' || !appt.appointmentAt.isAfter(now)) {
      return const [];
    }

    final candidates = <(int offsetId, Duration before, String label)>[
      (
        1,
        Duration(hours: appt.reminderHoursBefore),
        'En ${appt.reminderHoursBefore} h',
      ),
      (2, const Duration(hours: 2), 'En 2 horas'),
      (3, const Duration(hours: 1), 'En 1 hora'),
      (4, const Duration(minutes: 30), 'En 30 minutos'),
    ];

    final seenMinutes = <int>{};
    final result = <ScheduledReminder>[];

    for (final (offsetId, before, label) in candidates) {
      if (!seenMinutes.add(before.inMinutes)) continue;
      final when = appt.appointmentAt.subtract(before);
      if (when.isAfter(now)) {
        result.add(ScheduledReminder(offsetId: offsetId, when: when, label: label));
      }
    }
    return result;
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
      final reminders = buildReminderSchedule(appt, now);
      if (reminders.isEmpty) continue;

      final patientName = appt.patient?.fullName ?? 'Familiar';
      final detailsBody =
          'Fecha y hora: ${timeFmt.format(appt.appointmentAt)}\nDirección: ${appt.address}';

      for (final reminder in reminders) {
        final title = '${reminder.label}: $patientName (${appt.specialty})';
        await _scheduleOne(
          id: _notificationIdFor(appt.id, offset: reminder.offsetId),
          when: reminder.when,
          title: title,
          body: detailsBody,
          payload: appt.id,
        );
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
      body:
          'Recibirás alertas 24 h, 2 h, 1 h y 30 min antes de cada cita médica familiar.',
      notificationDetails: _details(),
    );
  }
}
