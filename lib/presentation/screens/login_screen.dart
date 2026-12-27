import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_constants.dart';
import '../../data/auth/auth_state.dart';
import '../providers/core_providers.dart';
import '../theme/melodrome_theme.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _serverController;
  final _userController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _probingServer = false;
  String? _probeStatus;
  bool _probeOk = false;

  @override
  void initState() {
    super.initState();
    final initialUrl = ref.read(authControllerProvider).lastServerUrl;
    _serverController = TextEditingController(text: initialUrl);
  }

  @override
  void dispose() {
    _serverController.dispose();
    _userController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _testServerConnection() async {
    final url = _serverController.text.trim();
    if (url.isEmpty) return;

    setState(() {
      _probingServer = true;
      _probeStatus = null;
    });

    try {
      final client = ref.read(subsonicApiClientProvider);
      final info = await client.probeServer(url);
      if (mounted) {
        setState(() {
          _probeOk = true;
          _probeStatus =
              'Conectado: ${info.type ?? "Subsonic"} ${info.serverVersion ?? ""} '
              '(API ${info.apiVersion})';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _probeOk = false;
          _probeStatus = 'No se pudo alcanzar el servidor: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _probingServer = false);
      }
    }
  }

  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final ok = await ref.read(authControllerProvider.notifier).login(
          serverUrl: _serverController.text,
          username: _userController.text,
          password: _passwordController.text,
        );

    if (ok && mounted) {
      _passwordController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isSubmitting = authState.status == AuthStatus.authenticating;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.75),
            radius: 1.25,
            colors: [
              Color(0xFF153822),
              MelodromeColors.shellBackground,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: MelodromeColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: MelodromeColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 28,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: MelodromeColors.accent,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.graphic_eq_rounded,
                                color: Colors.black,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              AppConstants.appName,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Conecta con tu servidor personal Navidrome',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: MelodromeColors.textSecondary,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 26),
                        TextFormField(
                          controller: _serverController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'URL del servidor',
                            hintText: 'https://navidrome.ejemplo.dev',
                            prefixIcon: const Icon(Icons.dns_rounded, size: 20),
                            suffixIcon: IconButton(
                              tooltip: 'Verificar servidor (/rest/ping.view)',
                              onPressed:
                                  _probingServer ? null : _testServerConnection,
                              icon: _probingServer
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.network_check_rounded,
                                      size: 20,
                                    ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Introduce la URL de tu Navidrome';
                            }
                            return null;
                          },
                        ),
                        if (_probeStatus != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _probeStatus!,
                            style: TextStyle(
                              fontSize: 12,
                              color: _probeOk
                                  ? MelodromeColors.accentBright
                                  : Colors.orangeAccent,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _userController,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Usuario',
                            prefixIcon: Icon(Icons.person_rounded, size: 20),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Introduce tu usuario';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submitLogin(),
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(
                                  () => _obscurePassword = !_obscurePassword,
                                );
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Introduce tu contraseña';
                            }
                            return null;
                          },
                        ),
                        if (authState.errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: MelodromeColors.danger.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: MelodromeColors.danger.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: Colors.redAccent,
                                  size: 19,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    authState.errorMessage!,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: MelodromeColors.accent,
                              foregroundColor: Colors.black,
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            onPressed: isSubmitting ? null : _submitLogin,
                            child: isSubmitting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Text('Iniciar sesión'),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 14,
                              color: MelodromeColors.textMuted,
                            ),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'OpenSubsonic 1.16.1 · Token con sal + MD5',
                                style: TextStyle(
                                  color: MelodromeColors.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
