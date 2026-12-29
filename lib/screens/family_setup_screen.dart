import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/supabase_service.dart';

class FamilySetupScreen extends StatefulWidget {
  final void Function(FamilyGroup family) onFamilyReady;
  final VoidCallback onSignOut;

  const FamilySetupScreen({
    super.key,
    required this.onFamilyReady,
    required this.onSignOut,
  });

  @override
  State<FamilySetupScreen> createState() => _FamilySetupScreenState();
}

class _FamilySetupScreenState extends State<FamilySetupScreen> {
  final _familyNameCtrl = TextEditingController();
  final _inviteCodeCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  String get _displayName {
    final meta = SupabaseService.instance.currentUser?.userMetadata;
    final name = meta?['full_name'] as String?;
    if (name != null && name.trim().isNotEmpty) return name.trim();
    return SupabaseService.instance.currentUser?.email?.split('@').first ??
        'Familiar';
  }

  @override
  void dispose() {
    _familyNameCtrl.dispose();
    _inviteCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _createFamily() async {
    if (_familyNameCtrl.text.trim().length < 2) {
      setState(() => _error = 'Escribe un nombre para tu familia.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final family = await SupabaseService.instance.createFamily(
        familyName: _familyNameCtrl.text,
        displayName: _displayName,
      );
      if (mounted) widget.onFamilyReady(family);
    } catch (e) {
      setState(() => _error = 'Error al crear la familia: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _joinFamily() async {
    if (_inviteCodeCtrl.text.trim().length < 4) {
      setState(() => _error = 'Ingresa el código de invitación familiar.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final family = await SupabaseService.instance.joinFamilyByCode(
        inviteCode: _inviteCodeCtrl.text,
        displayName: _displayName,
      );
      if (mounted) widget.onFamilyReady(family);
    } catch (e) {
      setState(() => _error = 'No se pudo unir: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Configurar familia'),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Hola, $_displayName',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Crea un nuevo grupo familiar o únete al que ya creó otro integrante usando su código.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.group_add, color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Crear nueva familia',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _familyNameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nombre de la familia',
                          hintText: 'Ej. Familia Vargas',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _loading ? null : _createFamily,
                        child: const Text('Crear grupo familiar'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.vpn_key_outlined,
                              color: theme.colorScheme.secondary),
                          const SizedBox(width: 8),
                          Text(
                            'Unirme con código familiar',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _inviteCodeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Código de 6 caracteres',
                          hintText: 'Ej. A1B2C3',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _loading ? null : _joinFamily,
                        child: const Text('Unirme a la familia'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
