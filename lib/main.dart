import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'models.dart';
import 'database_helper.dart';
import 'screens/generate_qr_screen.dart';
import 'screens/supervisor_scan_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/register_screen.dart';
import 'screens/forgot_password_screen.dart';

void main() {
  runApp(const CleanVisorApp());
}

class CleanVisorApp extends StatelessWidget {
  const CleanVisorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionState()),
      ],
      child: MaterialApp(
        title: 'CleanVisor',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
          useMaterial3: true,
        ),
        home: const RoleSelectScreen(),
        routes: {
          GenerateQrScreen.route: (_) => const GenerateQrScreen(),
          SupervisorScanScreen.route: (_) => const SupervisorScanScreen(),
          AdminDashboardScreen.route: (_) => const AdminDashboardScreen(),
          RegisterScreen.route: (_) => const RegisterScreen(),
          ForgotPasswordScreen.route: (_) => const ForgotPasswordScreen(),
        },
      ),
    );
  }
}

class RoleSelectScreen extends StatefulWidget {
  const RoleSelectScreen({super.key});

  @override
  State<RoleSelectScreen> createState() => _RoleSelectScreenState();
}

class _RoleSelectScreenState extends State<RoleSelectScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final db = DatabaseHelper.instance;
      final isValid = await db.verifyUser(
        _emailController.text.trim(),
        _passwordController.text,
      );

      if (!isValid) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid email or password')),
        );
        setState(() => _isLoading = false);
        return;
      }

      final user = await db.getUserByEmail(_emailController.text.trim());
      if (user == null) {
        setState(() => _isLoading = false);
        return;
      }

      final session = context.read<SessionState>();
      session.setUsername(_emailController.text.trim());
      session.setPassword(_passwordController.text);
      session.setRole(user['role'] == 'admin' ? UserRole.admin : UserRole.supervisor);

      if (!mounted) return;
      if (session.role == UserRole.supervisor) {
        Navigator.pushReplacementNamed(context, SupervisorScanScreen.route);
      } else {
        Navigator.pushReplacementNamed(context, AdminDashboardScreen.route);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('CleanVisor')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const FlutterLogo(size: 96),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.lock),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter password';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _isLoading ? null : _login,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Login'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pushNamed(context, RegisterScreen.route),
                        child: const Text('Register'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pushNamed(context, ForgotPasswordScreen.route),
                        child: const Text('Forgot Password?'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


