import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../widgets/responsive_app_bar.dart';
import '../../data/username_login_repository.dart';
import '../../data/productivity_repository.dart' show productivityUser;
import '../help/app_help.dart';

class UsernameLoginPage extends StatefulWidget {
  const UsernameLoginPage({super.key});
  @override
  State<UsernameLoginPage> createState() => _UsernameLoginPageState();
}

class _UsernameLoginPageState extends State<UsernameLoginPage> {
  final form = GlobalKey<FormState>();
  final controller = TextEditingController();
  bool loading = true, saving = false, enabled = false;
  String? error, owner, version;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final id = productivityUser();
      final row = await loadUsernameLogin();
      if (!mounted) return;
      setState(() {
        owner = id;
        version = row?['updated_at'] as String?;
        controller.text = '${row?['username'] ?? ''}';
        enabled = row?['enabled'] == true;
        loading = false;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          error =
              'No se pudo cargar. Revisa la conexión y la instalación de la función.';
          loading = false;
        });
    }
  }

  Future<void> save() async {
    if (loading || saving || owner == null || !form.currentState!.validate())
      return;
    FocusScope.of(context).unfocus();
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await saveUsernameLogin(owner!, controller.text, enabled, version);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Acceso por usuario actualizado. Tu correo sigue funcionando.',
          ),
        ),
      );
      await load();
    } catch (e) {
      if (mounted) setState(() => error = 'No se pudo guardar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'username_login',
    ready: !loading && !saving && owner != null,
    child: PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: responsiveAppBar(
          context,
          title: const Text('Acceso con nombre de usuario'),
          actions: const [AppHelpButton(topic: 'username_login')],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(AppSpace.lg),
                children: [
                  const Text(
                    'Elige cómo entrar a tu cuenta',
                    style: TextStyle(
                      fontSize: AppType.title,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  const Text(
                    'Puedes activar un usuario único como alternativa al correo; es distinto del nombre de tu perfil. Usarás la misma contraseña. El correo sigue disponible para entrar, confirmar la cuenta y recuperarla.',
                  ),
                  if (loading) const LinearProgressIndicator(),
                  if (error != null) ...[
                    const SizedBox(height: AppSpace.md),
                    SelectableText(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    TextButton(
                      onPressed: saving ? null : load,
                      child: const Text('Actualizar configuración'),
                    ),
                  ],
                  if (!loading && owner != null)
                    Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: AppSpace.lg),
                          GuideAnchor(
                            id: 'username',
                            child: TextFormField(
                              controller: controller,
                              enabled: !saving,
                              maxLength: 30,
                              autocorrect: false,
                              enableSuggestions: false,
                              textCapitalization: TextCapitalization.none,
                              decoration: const InputDecoration(
                                labelText: 'Nombre de usuario',
                                prefixIcon: Icon(Icons.alternate_email),
                                helperText:
                                    '3–30 caracteres: letras a-z sin tildes, números y _. Empieza con letra.',
                                helperMaxLines: 3,
                              ),
                              validator: usernameError,
                            ),
                          ),
                          GuideAnchor(
                            id: 'enabled',
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Permitir iniciar sesión con este usuario',
                              ),
                              subtitle: const Text(
                                'No distingue mayúsculas de minúsculas.',
                              ),
                              value: enabled,
                              onChanged: saving
                                  ? null
                                  : (v) => setState(() => enabled = v),
                            ),
                          ),
                          const Text(
                            'Si cambias el nombre, el anterior deja de servir para tu cuenta. Desactivar conserva tu nombre reservado y no cierra las sesiones abiertas.',
                          ),
                          const SizedBox(height: AppSpace.lg),
                          GuideAnchor(
                            id: 'save',
                            child: FilledButton.icon(
                              onPressed: saving ? null : save,
                              icon: const Icon(Icons.save_outlined),
                              label: Text(
                                saving ? 'Guardando…' : 'Guardar acceso',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
