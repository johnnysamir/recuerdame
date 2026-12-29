# Recuérdame — Agenda Médica Familiar

Aplicación móvil en **Flutter (Android APK)** sincronizada en tiempo real con **Supabase** para gestionar las citas médicas y resultados de exámenes de todos los integrantes de la familia.

## Funcionalidades principales
- **Cuentas individuales por familiar** (correo y contraseña) unidas a un **grupo familiar** mediante código de invitación de 6 caracteres.
- **Integrantes / Pacientes**: registro de cada miembro de la familia (papá, mamá, hijos, abuelos, etc.) con color identificativo.
- **Agenda de citas médicas**: paciente, especialidad, médico, clínica, dirección (con acceso directo a Google Maps), fecha, hora, notas y estado.
- **Recordatorios automáticos 24 horas antes**: notificaciones locales programadas en cada teléfono al sincronizar, funcionando incluso si el dispositivo pierde conexión a internet.
- **Exámenes y laboratorios (JPG / PDF)**: captura desde cámara, galería o selector de archivos; visor integrado con zoom para imágenes y apertura nativa para PDFs.

## Configuración de Supabase
1. Crea un proyecto gratuito en [Supabase](https://supabase.com).
2. Ve a **SQL Editor**, pega el contenido de [`supabase/schema.sql`](supabase/schema.sql) y ejecútalo.
3. En **Project Settings → API**, copia tu **Project URL** y tu **Anon / Publishable Key**.
4. Al abrir la app por primera vez, pega esas credenciales (o compila el APK con ellas embebidas usando `--dart-define`).

## Compilar APK para distribuir a la familia
```powershell
flutter build apk --release
```

O con las credenciales de Supabase embebidas para que tus familiares no tengan que escribirlas:
```powershell
flutter build apk --release `
  --dart-define=SUPABASE_URL=https://tu-proyecto.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=tu-anon-key
```

El APK se genera en:
`build/app/outputs/flutter-apk/app-release.apk`
