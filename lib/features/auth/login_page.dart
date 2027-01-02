import '../../data/username_login_repository.dart';
import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import '../../widgets/app_version_footer.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final formKey = GlobalKey<FormState>();
  final identifierController = TextEditingController();
  final passwordController = TextEditingController();

  bool isRegister = false;
  bool loading = false;
  bool obscurePassword = true;

  @override
  void dispose() {
    identifierController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (loading || !formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() => loading = true);

    try {
      final identifier = identifierController.text.trim();
      final password = passwordController.text;

      if (isRegister) {
        final response = await supabase.auth.signUp(
          email: identifier,
          password: password,
        );

        if (!mounted) return;

        if (response.session == null) {
          showMessage(
            'Registro enviado. Revisa tu correo para confirmar la cuenta.',
          );
        } else {
          showMessage('¡Cuenta creada correctamente!');
        }
      } else {
        await signInWithLoginIdentifier(identifier, password);
      }
    } on FunctionException catch (e) {
      if (!mounted) return;
      showMessage(
        e.status == 429
            ? 'Demasiados intentos. Espera 15 minutos o entra con tu correo.'
            : e.status == 400 || e.status == 401
            ? 'Usuario o contraseña incorrectos, o acceso por usuario desactivado.'
            : 'No se pudo acceder por usuario. Intenta de nuevo o entra con tu correo.',
      );
    } on AuthException catch (e) {
      if (mounted) showMessage(e.message);
    } catch (e) {
      if (mounted) showMessage('Ocurrió un error: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final loginForm = Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(
                    'assets/branding/mi_billete.png',
                    width: 80,
                    height: 80,
                    fit: BoxFit.contain,
                    semanticLabel: 'Mi Billete',
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              const Text(
                'Mi Billete',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.heading,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                isRegister
                    ? 'Crea tu cuenta personal'
                    : 'Ingresa con tu correo o usuario habilitado',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.xl),
              TextFormField(
                controller: identifierController,
                keyboardType: isRegister
                    ? TextInputType.emailAddress
                    : TextInputType.text,
                autocorrect: false,
                enableSuggestions: false,
                enabled: !loading,
                autofillHints: isRegister
                    ? const [AutofillHints.email]
                    : const [AutofillHints.username],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: isRegister
                      ? 'Correo electrónico'
                      : 'Correo o nombre de usuario',
                  hintText: isRegister
                      ? 'nombre@ejemplo.com'
                      : 'correo@ejemplo.com o tu_usuario',
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (value) =>
                    loginIdentifierError(value, registering: isRegister),
              ),
              const SizedBox(height: AppSpace.md),
              TextFormField(
                controller: passwordController,
                enabled: !loading,
                obscureText: obscurePassword,
                autofillHints: [
                  isRegister
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: obscurePassword
                        ? 'Mostrar contraseña'
                        : 'Ocultar contraseña',
                    onPressed: () {
                      setState(() {
                        obscurePassword = !obscurePassword;
                      });
                    },
                    icon: Icon(
                      obscurePassword ? Icons.visibility : Icons.visibility_off,
                    ),
                  ),
                ),
                validator: (value) =>
                    (value ?? '').isEmpty ? 'Ingresa tu contraseña' : null,
              ),
              const SizedBox(height: AppSpace.lg),
              FilledButton(
                onPressed: loading ? null : submit,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Text(
                    loading
                        ? 'Procesando...'
                        : isRegister
                        ? 'Crear cuenta'
                        : 'Iniciar sesión',
                  ),
                ),
              ),
              TextButton(
                onPressed: loading
                    ? null
                    : () {
                        setState(() {
                          isRegister = !isRegister;
                        });
                      },
                child: Text(
                  isRegister
                      ? 'Ya tengo una cuenta. Iniciar sesión'
                      : 'No tengo cuenta. Registrarme',
                ),
              ),

              const AppVersionFooter(),
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 820) {
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: loginForm,
                  );
                }
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(AppSpace.xl),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: DefaultTextStyle.merge(
                            style: TextStyle(color: colors.onPrimary),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.account_balance_wallet_outlined,
                                  size: 36,
                                  color: colors.onPrimary,
                                ),
                                const SizedBox(height: AppSpace.md),
                                Text(
                                  'Tu dinero en un solo lugar',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(color: colors.onPrimary),
                                ),
                                const SizedBox(height: AppSpace.md),
                                const Text(
                                  'Consulta tus saldos, organiza tus movimientos y ten a mano tus próximos pagos.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.lg),
                      Expanded(child: loginForm),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
