import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:fundylist/loginScreen.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class ClientSignupPage extends StatefulWidget {
  const ClientSignupPage({super.key});

  @override
  State<ClientSignupPage> createState() => _ClientSignupPageState();
}

class _ClientSignupPageState extends State<ClientSignupPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final FlutterLocalNotificationsPlugin _notifications =
  FlutterLocalNotificationsPlugin();

  late final Future<void> _notificationsReady;

  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _isLoading = false;
  bool _acceptedTerms = false;

  String countryCode = '+254';

  static const String apiUrl =
      'https://hirabe.com/fundylist/clientRegister.php';

  static const String policyUrl =
      'https://hirabe.com/fundylist/policy.html';

  final List<Map<String, String>> countryCodes = [
    {'name': 'Kenya', 'code': '+254'},
    {'name': 'South Africa', 'code': '+27'},
    {'name': 'Netherlands', 'code': '+31'},
    {'name': 'United States', 'code': '+1'},
    {'name': 'United Kingdom', 'code': '+44'},
    {'name': 'Nigeria', 'code': '+234'},
    {'name': 'Ghana', 'code': '+233'},
    {'name': 'Zimbabwe', 'code': '+263'},
    {'name': 'Botswana', 'code': '+267'},
    {'name': 'Namibia', 'code': '+264'},
    {'name': 'Australia', 'code': '+61'},
    {'name': 'India', 'code': '+91'},
  ];

  @override
  void initState() {
    super.initState();
    _notificationsReady = _initializeNotifications();
  }

  Future<void> _initializeNotifications() async {
    try {
      const androidSettings =
      AndroidInitializationSettings('@mipmap/ic_launcher');

      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const initializationSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _notifications.initialize(initializationSettings);
    } catch (e) {
      debugPrint('Notification initialization error: $e');
    }
  }

  Future<void> _requestNotificationPermission() async {
    try {
      await _notificationsReady;

      final androidImplementation = _notifications
          .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      await androidImplementation?.requestNotificationsPermission();

      final iosImplementation = _notifications
          .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

      await iosImplementation?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      debugPrint('Notification permission error: $e');
    }
  }

  Future<void> _showRegistrationNotification({
    required String fullName,
  }) async {
    try {
      await _notificationsReady;
      await _requestNotificationPermission();

      const androidDetails = AndroidNotificationDetails(
        'fundylist_registration_channel',
        'Registration Notifications',
        channelDescription:
        'Notifications for successful FundyList account registration',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@mipmap/ic_launcher',
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notifications.show(
        1002,
        'Welcome to FundyList!',
        'Congratulations $fullName! Your client account has been created successfully.',
        notificationDetails,
        payload: 'client_registration_success',
      );
    } catch (e) {
      debugPrint('Could not show registration notification: $e');
    }
  }

  Future<void> _openPolicyPage() async {
    try {
      final uri = Uri.parse(policyUrl);

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open the Terms and Conditions page.'),
            backgroundColor: fundyRed,
          ),
        );
      }
    } catch (e) {
      debugPrint('Could not open policy page: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open the policy page. Please try again.'),
          backgroundColor: fundyRed,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String get formattedPhoneNumber {
    String number = _phoneController.text.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );

    if (number.startsWith('0')) {
      number = number.substring(1);
    }

    return '$countryCode$number';
  }

  Future<void> showResultDialog({
    required String title,
    required String message,
    required bool success,
    VoidCallback? onContinue,
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 76,
                width: 76,
                decoration: BoxDecoration(
                  color: success
                      ? Colors.green.withOpacity(0.10)
                      : fundyRed.withOpacity(0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  success ? Icons.check_circle : Icons.error_outline,
                  color: success ? Colors.green : fundyRed,
                  size: 48,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  color: fundyBlack,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          actions: [
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  onContinue?.call();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  success ? 'CONTINUE TO LOGIN' : 'TRY AGAIN',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> registerClient() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    // Require the user to accept the policy before registration.
    if (!_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please read and accept the Terms and Conditions before registering.',
          ),
          backgroundColor: fundyRed,
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http
          .post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'fullName': _nameController.text.trim(),
          'email': _emailController.text.trim().toLowerCase(),
          'phoneNumber': formattedPhoneNumber,
          'password': _passwordController.text,

          // Send the user's acceptance to the registration API.
          'termsAccepted': _acceptedTerms,
          'termsUrl': policyUrl,
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (!mounted) return;

      dynamic decoded;

      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        final preview = response.body.length > 300
            ? response.body.substring(0, 300)
            : response.body;

        await showResultDialog(
          title: 'Invalid Server Response',
          message:
          'The server did not return valid JSON.\n'
              'HTTP status: ${response.statusCode}\n\n'
              'Response: $preview',
          success: false,
        );
        return;
      }

      if (decoded is! Map) {
        await showResultDialog(
          title: 'Server Error',
          message: 'The server returned an unexpected response.',
          success: false,
        );
        return;
      }

      final result = Map<String, dynamic>.from(decoded);

      if ((response.statusCode == 200 ||
          response.statusCode == 201) &&
          result['success'] == true) {
        final registeredEmail = _emailController.text.trim();
        final registeredName = _nameController.text.trim();
        final registeredPassword = _passwordController.text;

        // Show a local notification after successful registration.
        await _showRegistrationNotification(
          fullName: registeredName,
        );

        if (!mounted) return;

        await showResultDialog(
          title: 'Welcome to FundyList!',
          message:
          'Your client account has been created successfully. '
              'You can now log in and start finding trusted professionals.',
          success: true,
          onContinue: () {
            if (!mounted) return;

            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => LoginPage(
                  initialEmail: registeredEmail,
                  initialPassword: registeredPassword,
                ),
              ),
            );
          },
        );
      } else {
        final serverMessage = result['message']?.toString() ??
            'Unable to create your account. Please try again.';

        await showResultDialog(
          title: 'Registration Failed',
          message: serverMessage,
          success: false,
        );
      }
    } on TimeoutException {
      if (!mounted) return;

      await showResultDialog(
        title: 'Connection Timeout',
        message: 'The server took too long to respond. Please try again.',
        success: false,
      );
    } on http.ClientException catch (e) {
      if (!mounted) return;

      await showResultDialog(
        title: 'Connection Error',
        message: 'Could not communicate with the server.\n\n$e',
        success: false,
      );
    } catch (e) {
      if (!mounted) return;

      await showResultDialog(
        title: 'Unexpected Error',
        message: 'Something went wrong:\n$e',
        success: false,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  InputDecoration inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Colors.black38,
        fontSize: 14,
      ),
      prefixIcon: Icon(icon, color: fundyRed, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF7F7F8),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 18,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEEEEEE)),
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
        borderSide: const BorderSide(color: fundyRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: fundyRed, width: 1.5),
      ),
    );
  }

  Widget fieldLabel(String label, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: fundyBlack,
            ),
          ),
          if (required)
            const Text(
              ' *',
              style: TextStyle(
                color: fundyRed,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  Widget buildPasswordField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool isVisible,
    required VoidCallback onToggle,
    bool confirmPassword = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel(label),
        TextFormField(
          controller: controller,
          obscureText: !isVisible,
          enabled: !_isLoading,
          autocorrect: false,
          enableSuggestions: false,
          decoration: inputDecoration(
            hint: hint,
            icon: Icons.lock_outline,
            suffix: IconButton(
              onPressed: _isLoading ? null : onToggle,
              icon: Icon(
                isVisible ? Icons.visibility_off : Icons.visibility,
                color: Colors.grey,
              ),
            ),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return confirmPassword
                  ? 'Please confirm your password'
                  : 'Please create a password';
            }

            if (!confirmPassword && value.length < 8) {
              return 'Password must be at least 8 characters';
            }

            if (confirmPassword &&
                value != _passwordController.text) {
              return 'Passwords do not match';
            }

            return null;
          },
        ),
      ],
    );
  }

  Widget buildPhoneField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel('Phone Number'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F7F8),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFEEEEEE)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: countryCode,
                  borderRadius: BorderRadius.circular(12),
                  items: countryCodes.map((country) {
                    return DropdownMenuItem<String>(
                      value: country['code'],
                      child: Text(
                        country['code']!,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: _isLoading
                      ? null
                      : (value) {
                    if (value != null) {
                      setState(() {
                        countryCode = value;
                      });
                    }
                  },
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _phoneController,
                enabled: !_isLoading,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'[0-9 +()-]'),
                  ),
                ],
                decoration: inputDecoration(
                  hint: 'Phone number',
                  icon: Icons.phone_outlined,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter your phone number';
                  }

                  final digits = value.replaceAll(
                    RegExp(r'[^0-9]'),
                    '',
                  );

                  if (digits.length < 6 || digits.length > 15) {
                    return 'Enter a valid phone number';
                  }

                  return null;
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 66,
          width: 66,
          decoration: BoxDecoration(
            color: fundyRed.withOpacity(0.09),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(
            Icons.person_add_alt_1_rounded,
            color: fundyRed,
            size: 34,
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Create Your Account',
          style: TextStyle(
            fontSize: 28,
            height: 1.2,
            fontWeight: FontWeight.w900,
            color: fundyBlack,
          ),
        ),
        const SizedBox(height: 9),
        const Text(
          'Join FundyList and connect with trusted professionals '
              'for your everyday needs.',
          style: TextStyle(
            color: Colors.black54,
            fontSize: 14,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  // Terms and Conditions checkbox with a clickable policy link.
  Widget buildTermsCheckbox() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: _acceptedTerms,
          activeColor: fundyRed,
          checkColor: Colors.white,
          onChanged: _isLoading
              ? null
              : (value) {
            setState(() {
              _acceptedTerms = value ?? false;
            });
          },
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'I have read and agree to the ',
                  style: TextStyle(
                    color: Colors.black54,
                    fontSize: 13,
                    height: 1.6,
                  ),
                ),
                InkWell(
                  onTap: _isLoading ? null : _openPolicyPage,
                  child: const Text(
                    'Terms and Conditions and Privacy Policy',
                    style: TextStyle(
                      color: fundyRed,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.underline,
                      height: 1.6,
                    ),
                  ),
                ),
                const Text(
                  ' of FundyList.',
                  style: TextStyle(
                    color: Colors.black54,
                    fontSize: 13,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget buildRegisterButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isLoading ? null : registerClient,
        style: ElevatedButton.styleFrom(
          backgroundColor: fundyRed,
          foregroundColor: Colors.white,
          disabledBackgroundColor: fundyRed.withOpacity(0.5),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
          height: 24,
          width: 24,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2.5,
          ),
        )
            : const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'CREATE ACCOUNT',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            SizedBox(width: 10),
            Icon(Icons.arrow_forward_rounded, size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: fundyBlack,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 18,
        title: Row(
          children: [
            Image.asset(
              'assets/logo.png',
              height: 39,
              width: 39,
              errorBuilder: (_, __, ___) {
                return const Icon(
                  Icons.handyman_rounded,
                  color: fundyRed,
                  size: 35,
                );
              },
            ),
            const SizedBox(width: 10),
            const Text(
              'FundyList',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 22,
                color: fundyBlack,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildHeader(),
                    const SizedBox(height: 30),

                    fieldLabel('Full Name'),
                    TextFormField(
                      controller: _nameController,
                      enabled: !_isLoading,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      decoration: inputDecoration(
                        hint: 'Enter your full name',
                        icon: Icons.person_outline,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your full name';
                        }

                        if (value.trim().length < 3) {
                          return 'Please enter a valid name';
                        }

                        if (value.trim().length > 150) {
                          return 'Name is too long';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 21),

                    fieldLabel('Email Address'),
                    TextFormField(
                      controller: _emailController,
                      enabled: !_isLoading,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: inputDecoration(
                        hint: 'Enter your email address',
                        icon: Icons.email_outlined,
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';

                        if (email.isEmpty) {
                          return 'Please enter your email';
                        }

                        if (email.length > 255 ||
                            !RegExp(
                              r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                            ).hasMatch(email)) {
                          return 'Enter a valid email address';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 21),

                    buildPhoneField(),
                    const SizedBox(height: 21),

                    buildPasswordField(
                      label: 'Password',
                      hint: 'Create a strong password',
                      controller: _passwordController,
                      isVisible: _showPassword,
                      onToggle: () {
                        setState(() {
                          _showPassword = !_showPassword;
                        });
                      },
                    ),
                    const SizedBox(height: 21),

                    buildPasswordField(
                      label: 'Confirm Password',
                      hint: 'Enter your password again',
                      controller: _confirmPasswordController,
                      isVisible: _showConfirmPassword,
                      confirmPassword: true,
                      onToggle: () {
                        setState(() {
                          _showConfirmPassword =
                          !_showConfirmPassword;
                        });
                      },
                    ),
                    const SizedBox(height: 18),

                    buildTermsCheckbox(),
                    const SizedBox(height: 17),

                    buildRegisterButton(),
                    const SizedBox(height: 24),

                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          const Text(
                            'Already have an account? ',
                            style: TextStyle(color: Colors.black54),
                          ),
                          GestureDetector(
                            onTap: _isLoading
                                ? null
                                : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                  const LoginPage(),
                                ),
                              );
                            },
                            child: const Text(
                              'Login',
                              style: TextStyle(
                                color: fundyRed,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    const Center(
                      child: Text(
                        '© 2026 FundyList. All Rights Reserved.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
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
