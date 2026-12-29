import 'package:flutter_test/flutter_test.dart';
import 'package:recuerdame/main.dart';
import 'package:recuerdame/models/models.dart';
import 'package:recuerdame/services/notification_service.dart';

void main() {
  testWidgets('Muestra pantalla de configuración si no hay credenciales',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const RecuerdameApp(initialSupabaseReady: false),
    );
    expect(find.text('Conectar con Supabase'), findsOneWidget);
  });

  test('Programa alertas 24h, 2h, 1h y 30min antes de una cita futura', () {
    final now = DateTime(2026, 12, 29, 10, 0);
    final appt = Appointment(
      id: 'appt-1',
      familyId: 'fam-1',
      patientId: 'pat-1',
      specialty: 'Pediatría',
      address: 'Av. Santa Fe 1234',
      appointmentAt: DateTime(2026, 12, 31, 15, 0),
      reminderHoursBefore: 24,
      status: 'scheduled',
    );

    final reminders = NotificationService.buildReminderSchedule(appt, now);
    expect(reminders.length, 4);
    expect(reminders[0].when, DateTime(2026, 12, 30, 15, 0)); // 24h antes
    expect(reminders[1].when, DateTime(2026, 12, 31, 13, 0)); // 2h antes
    expect(reminders[2].when, DateTime(2026, 12, 31, 14, 0)); // 1h antes
    expect(reminders[3].when, DateTime(2026, 12, 31, 14, 30)); // 30m antes
  });

  test('Omite alertas que ya quedaron en el pasado', () {
    final now = DateTime(2026, 12, 31, 13, 30);
    final appt = Appointment(
      id: 'appt-2',
      familyId: 'fam-1',
      patientId: 'pat-1',
      specialty: 'Laboratorio',
      address: 'Av. Corrientes 500',
      appointmentAt: DateTime(2026, 12, 31, 15, 0),
      reminderHoursBefore: 24,
      status: 'scheduled',
    );

    final reminders = NotificationService.buildReminderSchedule(appt, now);
    expect(reminders.length, 2);
    expect(reminders[0].when, DateTime(2026, 12, 31, 14, 0)); // 1h antes
    expect(reminders[1].when, DateTime(2026, 12, 31, 14, 30)); // 30m antes
  });
}
