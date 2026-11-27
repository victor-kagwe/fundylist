import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'sessionmanager.dart';
import 'clients/clientDashboard.dart';
import 'professionals/professionalDashboard.dart';
import 'resetPassword.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class LoginPage extends StatefulWidget {
  final String? initialEmail;
  final String? initialPassword;

  const LoginPage({
    super.key,
    this.initialEmail,
    this.initialPassword,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController emailController =
  TextEditingController();

  final TextEditingController passwordController =
  TextEditingController();

  static const String apiUrl =
      'https://hirabe.com/fundylist/login.php';

  static const String rememberedEmailKey =
      'fundylist_remembered_email';

  // LOCAL NOTIFICATION SERVICE
  final FlutterLocalNotificationsPlugin _notifications =
  FlutterLocalNotificationsPlugin();

  late Future<void> _notificationsReady;

  bool obscurePassword = true;
  bool isLoading = false;
  bool rememberMe = true;

  @override
  void initState() {
    super.initState();

    emailController.text = widget.initialEmail ?? '';
    passwordController.text = widget.initialPassword ?? '';

    _loadRememberedEmail();

    // Initialize local notifications.
    _notificationsReady = _initializeNotifications();
  }

  // --------------------------------------------------
  // INITIALIZE LOCAL NOTIFICATIONS
  // --------------------------------------------------

  Future<void> _initializeNotifications() async {
    const AndroidInitializationSettings androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
    DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initializationSettings =
    InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(initializationSettings);
  }

  // --------------------------------------------------
  // REQUEST NOTIFICATION PERMISSIONS
  // --------------------------------------------------

  Future<void> _requestNotificationPermission() async {
    // Android 13+
    final androidImplementation = _notifications
        .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await androidImplementation?.requestNotificationsPermission();

    // iOS
    final iosImplementation = _notifications
        .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();

    await iosImplementation?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  // --------------------------------------------------
  // SHOW SUCCESSFUL LOGIN LOCAL NOTIFICATION
  // --------------------------------------------------

  Future<void> _showLoginNotification({
    required String fullName,
    required String role,
  }) async {
    try {
      // Make sure notification initialization is complete.
      await _notificationsReady;

      // Ask the user for notification permission.
      await _requestNotificationPermission();

      final String welcomeName = fullName.isNotEmpty
          ? fullName
          : 'FundyList User';

      final String accountType = role == 'professional'
          ? 'Professional Account'
          : 'Client Account';

      const AndroidNotificationDetails androidDetails =
      AndroidNotificationDetails(
        'fundylist_login_channel',
        'Login Notifications',
        channelDescription:
        'Notifications for successful FundyList logins',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@mipmap/ic_launcher',
        styleInformation: BigTextStyleInformation(''),
      );

      const DarwinNotificationDetails iosDetails =
      DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails notificationDetails =
      NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notifications.show(
        1001,
        'FundyList - Login Successful',
        'Welcome back, $welcomeName! '
            'You have successfully logged in as a $accountType.',
        notificationDetails,
        payload: role,
      );

      debugPrint('Login notification displayed successfully.');
    } catch (e) {
      // A notification failure must not interrupt login.
      debugPrint('Notification error: $e');
    }
  }

  // --------------------------------------------------
  // LOAD REMEMBERED EMAIL
  // --------------------------------------------------

  Future<void> _loadRememberedEmail() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    if (widget.initialEmail == null) {
      emailController.text =
          prefs.getString(rememberedEmailKey) ?? '';
    }

    setState(() {
      rememberMe = prefs.containsKey(rememberedEmailKey);
    });
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // --------------------------------------------------
  // LOGIN
  // --------------------------------------------------

  Future<void> login() async {
    if (isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() {
      isLoading = true;
    });

    try {
      final response = await http
          .post(
        Uri.parse(apiUrl),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': emailController.text.trim(),
          'password': passwordController.text,
        }),
      )
          .timeout(const Duration(seconds: 30));

      debugPrint('LOGIN STATUS: ${response.statusCode}');
      debugPrint('LOGIN RESPONSE: ${response.body}');

      dynamic decoded;

      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        throw const FormatException(
          'The server returned an invalid response. Please try again.',
        );
      }

      if (decoded is! Map<String, dynamic>) {
        throw const FormatException(
          'Unexpected server response.',
        );
      }

      final data = decoded;

      if (response.statusCode == 200 &&
          data['success'] == true) {
        final int? userId =
        int.tryParse('${data['id'] ?? ''}');

        final String role = (data['role'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

        final String fullName =
        (data['fullname'] ?? data['fullName'] ?? '')
            .toString()
            .trim();

        final String email =
        (data['email'] ?? emailController.text)
            .toString()
            .trim();

        final String phoneNumber =
        (data['phoneNumber'] ?? '')
            .toString()
            .trim();

        if (userId == null ||
            userId <= 0 ||
            !['client', 'professional'].contains(role)) {
          throw const FormatException(
            'Invalid account information received from the server.',
          );
        }

        // SAVE AUTHENTICATED USER SESSION
        await SessionManager.saveSession(
          userId: userId,
          fullName: fullName,
          email: email,
          phoneNumber: phoneNumber,
          role: role,
        );

        // REMEMBER OR REMOVE EMAIL
        final prefs = await SharedPreferences.getInstance();

        if (rememberMe) {
          await prefs.setString(
            rememberedEmailKey,
            emailController.text.trim(),
          );
        } else {
          await prefs.remove(rememberedEmailKey);
        }

        if (!mounted) return;

        setState(() {
          isLoading = false;
        });

        // SHOW SYSTEM LOCAL NOTIFICATION
        // Only after the server confirms successful login.
        await _showLoginNotification(
          fullName: fullName,
          role: role,
        );

        if (!mounted) return;

        // SHOW SUCCESS DIALOG
        await _showSuccessDialog(fullName, role);
      } else {
        final message =
            data['message']?.toString() ??
                'Invalid email or password.';

        _showMessage(message);
      }
    } on FormatException catch (e) {
      if (!mounted) return;
      _showMessage(e.message);
    } catch (e) {
      debugPrint('LOGIN ERROR: $e');

      if (!mounted) return;

      _showMessage(
        'Unable to connect to the server. '
            'Please check your internet connection and try again.',
      );
    } finally {
      if (mounted && isLoading) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // ROLE-BASED DASHBOARD REDIRECTION
  // --------------------------------------------------

  void _navigateToDashboard(String role) {
    if (!mounted) return;

    if (role == 'professional') {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const ProfessionalDashboard(),
        ),
            (route) => false,
      );
    } else if (role == 'client') {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const ClientDashboard(),
        ),
            (route) => false,
      );
    } else {
      _showMessage('Unsupported account type.');
    }
  }

  // --------------------------------------------------
  // SUCCESSFUL LOGIN DIALOG
  // --------------------------------------------------

  Future<void> _showSuccessDialog(
      String fullName,
      String role,
      ) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 90,
                  width: 90,
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: Colors.green,
                    size: 65,
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'Login Successful!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: fundyBlack,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  fullName.isNotEmpty
                      ? 'Welcome back, $fullName!'
                      : 'Welcome back to FundyList!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.black87,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  role == 'professional'
                      ? 'You are signed in as a professional.'
                      : 'You are signed in as a client.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.grey,
                  ),
                ),

                const SizedBox(height: 27),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();

                      _navigateToDashboard(role);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: fundyRed,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'CONTINUE',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // ERROR / GENERAL MESSAGE
  // --------------------------------------------------

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: fundyBlack,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --------------------------------------------------
  // RESET PASSWORD
  // --------------------------------------------------

  void _openResetPassword() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ResetPasswordPage(),
      ),
    );
  }

  // --------------------------------------------------
  // TEXT FIELD
  // --------------------------------------------------

  Widget _buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    bool password = false,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: fundyBlack,
          ),
        ),

        const SizedBox(height: 9),

        TextFormField(
          controller: controller,
          obscureText: password && obscurePassword,
          keyboardType: keyboardType,
          validator: validator,
          enabled: !isLoading,
          autocorrect: false,
          enableSuggestions: !password,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: fundyRed),
            suffixIcon: password
                ? IconButton(
              onPressed: () {
                setState(() {
                  obscurePassword = !obscurePassword;
                });
              },
              icon: Icon(
                obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: Colors.grey,
              ),
            )
                : null,
            filled: true,
            fillColor: fundyGrey,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: Colors.grey.shade200,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: fundyRed,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Colors.red,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // MAIN BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 25,
              vertical: 25,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 480,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 15),

                    Center(
                      child: Image.asset(
                        'assets/logo.png',
                        height: 105,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                        const Icon(
                          Icons.handyman_rounded,
                          size: 75,
                          color: fundyRed,
                        ),
                      ),
                    ),

                    const SizedBox(height: 25),

                    const Text(
                      'Welcome Back!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 29,
                        fontWeight: FontWeight.w900,
                        color: fundyBlack,
                      ),
                    ),

                    const SizedBox(height: 9),

                    const Text(
                      'Sign in to continue to FundyList',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 15,
                      ),
                    ),

                    const SizedBox(height: 35),

                    _buildTextField(
                      label: 'Email Address',
                      hint: 'Enter your email address',
                      controller: emailController,
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value == null ||
                            value.trim().isEmpty) {
                          return 'Please enter your email address';
                        }

                        if (!RegExp(
                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                        ).hasMatch(value.trim())) {
                          return 'Enter a valid email address';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 22),

                    _buildTextField(
                      label: 'Password',
                      hint: 'Enter your password',
                      controller: passwordController,
                      icon: Icons.lock_outline,
                      password: true,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your password';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Checkbox(
                          value: rememberMe,
                          activeColor: fundyRed,
                          onChanged: isLoading
                              ? null
                              : (value) {
                            setState(() {
                              rememberMe = value ?? false;
                            });
                          },
                        ),

                        const Text(
                          'Remember me',
                          style: TextStyle(
                            color: Colors.black87,
                            fontSize: 13,
                          ),
                        ),

                        const Spacer(),

                        TextButton(
                          onPressed:
                          isLoading ? null : _openResetPassword,
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(
                              color: fundyRed,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: isLoading ? null : login,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: fundyRed,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor:
                          fundyRed.withValues(alpha: 0.6),
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: isLoading
                            ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                            : const Text(
                          'LOGIN',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 27),

                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: Colors.grey.shade300,
                          ),
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                          child: Text(
                            'NEW TO FUNDYLIST?',
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),

                        Expanded(
                          child: Divider(
                            color: Colors.grey.shade300,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    OutlinedButton(
                      onPressed: isLoading
                          ? null
                          : () {
                        Navigator.pop(context);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: fundyBlack,
                        side: const BorderSide(
                          color: fundyRed,
                          width: 1.3,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 17,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: const Text(
                        'CREATE AN ACCOUNT',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),

                    const SizedBox(height: 30),

                    const Text(
                      'FundyList — Find the right professional for every job.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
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
}
