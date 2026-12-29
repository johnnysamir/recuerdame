import 'package:flutter_test/flutter_test.dart';
import 'package:recuerdame/main.dart';

void main() {
  testWidgets('Muestra pantalla de configuración si no hay credenciales',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const RecuerdameApp(initialSupabaseReady: false),
    );
    expect(find.text('Conectar con Supabase'), findsOneWidget);
  });
}
