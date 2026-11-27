import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fundylist/loginScreen.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class ProfessionalSignupPage extends StatefulWidget {
  const ProfessionalSignupPage({super.key});

  @override
  State<ProfessionalSignupPage> createState() =>
      _ProfessionalSignupPageState();
}

class _ProfessionalSignupPageState extends State<ProfessionalSignupPage> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  // LOCAL NOTIFICATIONS
  final FlutterLocalNotificationsPlugin _notifications =
  FlutterLocalNotificationsPlugin();

  bool _notificationsInitialized = false;

  static const String baseUrl = 'https://hirabe.com/fundylist/';
  static const String registerUrl =
      '${baseUrl}professionalRegister.php';

  // TERMS AND CONDITIONS
  static const String policyUrl =
      'https://hirabe.com/fundylist/policy.html';

  final _nameController = TextEditingController();
  final _idController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _priceController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String countryCode = '+254';
  String? selectedGender;
  DateTime? selectedBirthday;

  File? idFrontImage;
  File? profileImage;

  bool _isLoading = false;
  bool _isDetectingLocation = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _acceptedTerms = false;

  String? _locationMessage;

  final List<Map<String, String>> countryCodes = const [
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

    _initializeNotifications();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        detectCurrentLocation();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _idController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _priceController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // ---------------------------------------------------------
  // TERMS AND CONDITIONS
  // ---------------------------------------------------------

  Future<void> _openPolicyPage() async {
    final uri = Uri.parse(policyUrl);

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && mounted) {
        _showMessage(
          'Could not open the Terms and Conditions page.',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        _showMessage(
          'Could not open the Terms and Conditions page.',
          isError: true,
        );
      }

      debugPrint('POLICY LINK ERROR: $e');
    }
  }

  Widget buildTermsCheckbox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8F8),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: _acceptedTerms
              ? Colors.green.shade300
              : const Color(0xFFFFE0E0),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: _acceptedTerms,
            activeColor: fundyRed,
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
                      fontSize: 12,
                      height: 1.6,
                      color: Colors.black87,
                    ),
                  ),
                  InkWell(
                    onTap: _isLoading ? null : _openPolicyPage,
                    child: const Text(
                      'Terms and Conditions',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: fundyRed,
                        fontWeight: FontWeight.w900,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  const Text(
                    ' and Privacy Policy of FundyList.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.6,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // LOCAL NOTIFICATION INITIALIZATION
  // ---------------------------------------------------------

  Future<void> _initializeNotifications() async {
    if (_notificationsInitialized) return;

    try {
      const AndroidInitializationSettings androidSettings =
      AndroidInitializationSettings('@mipmap/ic_launcher');

      const DarwinInitializationSettings iosSettings =
      DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const InitializationSettings settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _notifications.initialize(settings);

      final androidPlugin = _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      await androidPlugin?.requestNotificationsPermission();

      final iosPlugin = _notifications.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

      await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      _notificationsInitialized = true;

      debugPrint('LOCAL NOTIFICATIONS INITIALIZED');
    } catch (e) {
      debugPrint('NOTIFICATION INITIALIZATION ERROR: $e');
    }
  }

  // ---------------------------------------------------------
  // SHOW REGISTRATION SUCCESS NOTIFICATION
  // ---------------------------------------------------------

  Future<void> _showRegistrationNotification() async {
    try {
      await _initializeNotifications();

      const AndroidNotificationDetails androidDetails =
      AndroidNotificationDetails(
        'fundylist_professional_registration',
        'Professional Registration',
        channelDescription:
        'Notifications about successful FundyList professional registration.',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        icon: '@mipmap/ic_launcher',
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
        2001,
        'FundyList Registration Successful',
        'Your professional account has been created successfully. You can now log in.',
        notificationDetails,
        payload: _emailController.text.trim(),
      );

      debugPrint('REGISTRATION NOTIFICATION DISPLAYED');
    } catch (e) {
      debugPrint('REGISTRATION NOTIFICATION ERROR: $e');
    }
  }

  // ---------------------------------------------------------
  // FORMATTED VALUES
  // ---------------------------------------------------------

  String get formattedPhoneNumber {
    String number = _phoneController.text.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );

    if (number.startsWith('0')) {
      number = number.substring(1);
    }

    final code = countryCode.replaceAll('+', '');

    if (number.startsWith(code)) {
      return '+$number';
    }

    return '$countryCode$number';
  }

  String get formattedBirthday {
    if (selectedBirthday == null) return '';

    final date = selectedBirthday!;

    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  // ---------------------------------------------------------
  // LOCATION DETECTION
  // ---------------------------------------------------------

  Future<void> detectCurrentLocation() async {
    if (_isLoading || _isDetectingLocation) return;

    setState(() {
      _isDetectingLocation = true;
      _locationMessage = 'Detecting your location...';
    });

    try {
      final serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw Exception('Please enable GPS/location services.');
      }

      var permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw Exception('Location permission was denied.');
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Enable location permission in your phone settings.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );

      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isEmpty) {
        throw Exception('Could not identify your location.');
      }

      final place = placemarks.first;

      final parts = <String>[
        if ((place.subLocality ?? '').trim().isNotEmpty)
          place.subLocality!.trim(),
        if ((place.locality ?? '').trim().isNotEmpty)
          place.locality!.trim(),
        if ((place.subAdministrativeArea ?? '').trim().isNotEmpty)
          place.subAdministrativeArea!.trim(),
        if ((place.administrativeArea ?? '').trim().isNotEmpty)
          place.administrativeArea!.trim(),
        if ((place.country ?? '').trim().isNotEmpty)
          place.country!.trim(),
      ];

      final address = parts.toSet().join(', ');

      if (address.isEmpty) {
        throw Exception('Could not identify your location.');
      }

      if (!mounted) return;

      setState(() {
        _locationController.text = address;
        _locationMessage = 'Location detected successfully.';
      });
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        _locationMessage =
        'Location detection timed out. Enter your location manually.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _locationMessage =
            e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isDetectingLocation = false);
      }
    }
  }

  // ---------------------------------------------------------
  // IMAGE SOURCE SELECTION
  // ---------------------------------------------------------

  Future<ImageSource?> _selectImageSource() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 45,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Choose image source',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: fundyBlack,
                  ),
                ),
                const SizedBox(height: 15),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFFEBEE),
                    child: Icon(
                      Icons.camera_alt,
                      color: fundyRed,
                    ),
                  ),
                  title: const Text('Take a photo'),
                  subtitle: const Text('Use your camera'),
                  onTap: () {
                    Navigator.pop(sheetContext, ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFFEBEE),
                    child: Icon(
                      Icons.photo_library,
                      color: fundyRed,
                    ),
                  ),
                  title: const Text('Choose from gallery'),
                  subtitle: const Text('Upload an existing photo'),
                  onTap: () {
                    Navigator.pop(sheetContext, ImageSource.gallery);
                  },
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> pickImage({required bool isProfile}) async {
    if (_isLoading) return;

    final source = await _selectImageSource();

    if (source == null || !mounted) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1800,
        maxHeight: 1800,
      );

      if (picked == null || !mounted) return;

      final file = File(picked.path);

      if (!await file.exists()) {
        throw Exception('The selected image could not be read.');
      }

      final size = await file.length();

      if (size > 5 * 1024 * 1024) {
        throw Exception('Image must not exceed 5 MB.');
      }

      setState(() {
        if (isProfile) {
          profileImage = file;
        } else {
          idFrontImage = file;
        }
      });
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Image selection failed: $e',
        isError: true,
      );
    }
  }

  void removeImage({required bool isProfile}) {
    if (_isLoading) return;

    setState(() {
      if (isProfile) {
        profileImage = null;
      } else {
        idFrontImage = null;
      }
    });
  }

  void previewImage(File image, String title) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              InteractiveViewer(
                child: Image.file(
                  image,
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: 500,
                ),
              ),
              Positioned(
                top: 5,
                right: 5,
                child: IconButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(
                    Icons.close,
                    color: Colors.white,
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 10,
                right: 10,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------
  // DATE OF BIRTH
  // ---------------------------------------------------------

  Future<void> pickBirthday() async {
    if (_isLoading) return;

    final now = DateTime.now();
    final maxDate = DateTime(
      now.year - 18,
      now.month,
      now.day,
    );

    final selected = await showDatePicker(
      context: context,
      initialDate: selectedBirthday ?? maxDate,
      firstDate: DateTime(1920),
      lastDate: maxDate,
      helpText: 'Select your date of birth',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: fundyRed,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selected != null && mounted) {
      setState(() => selectedBirthday = selected);
    }
  }

  // ---------------------------------------------------------
  // MESSAGES
  // ---------------------------------------------------------

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? fundyRed : Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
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
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 37,
                backgroundColor: success
                    ? Colors.green.withOpacity(0.1)
                    : fundyRed.withOpacity(0.1),
                child: Icon(
                  success
                      ? Icons.check_circle
                      : Icons.error_outline,
                  color: success ? Colors.green : fundyRed,
                  size: 45,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: fundyBlack,
                ),
              ),
              const SizedBox(height: 10),
              SelectableText(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 5, 20, 20),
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
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  success ? 'CONTINUE TO LOGIN' : 'CLOSE',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------
  // REGISTRATION
  // ---------------------------------------------------------

  Future<void> registerProfessional() async {
    if (_isLoading) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (idFrontImage == null) {
      _showMessage(
        'Please upload the front side of your ID.',
        isError: true,
      );
      return;
    }

    // TERMS ACCEPTANCE IS REQUIRED
    if (!_acceptedTerms) {
      _showMessage(
        'Please read and accept the Terms and Conditions before registering.',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(registerUrl),
      );

      request.headers['Accept'] = 'application/json';

      request.fields.addAll({
        'fullname': _nameController.text.trim(),
        'idNumber': _idController.text.trim(),
        'email': _emailController.text.trim().toLowerCase(),
        'phoneNumber': formattedPhoneNumber,
        'gender': selectedGender ?? '',
        'birthday': formattedBirthday,
        'location': _locationController.text.trim(),
        'price': _priceController.text.trim().isEmpty
            ? '0.00'
            : _priceController.text.trim(),
        'password': _passwordController.text,

        // TERMS AND CONDITIONS ACCEPTANCE
        'termsAccepted': 'true',
        'termsUrl': policyUrl,
      });

      // Required ID front image.
      request.files.add(
        await http.MultipartFile.fromPath(
          'idfront',
          idFrontImage!.path,
        ),
      );

      // Optional profile picture.
      if (profileImage != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'profilePicture',
            profileImage!.path,
          ),
        );
      }

      debugPrint('PROFESSIONAL REGISTER URL: $registerUrl');
      debugPrint('REGISTRATION FIELDS: ${request.fields}');
      debugPrint('REGISTRATION FILES: ${request.files.length}');

      final streamedResponse = await request
          .send()
          .timeout(const Duration(seconds: 120));

      final response = await http.Response.fromStream(
        streamedResponse,
      );

      debugPrint('HTTP STATUS: ${response.statusCode}');
      debugPrint('SERVER RESPONSE: ${response.body}');

      if (!mounted) return;

      dynamic decoded;

      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        final preview = response.body.length > 1000
            ? response.body.substring(0, 1000)
            : response.body;

        await showResultDialog(
          title: 'Invalid Server Response',
          message:
          'HTTP ${response.statusCode}\n\n'
              'The server did not return valid JSON:\n\n$preview',
          success: false,
        );
        return;
      }

      if (decoded is! Map) {
        await showResultDialog(
          title: 'Server Error',
          message:
          'Unexpected response from the registration server.',
          success: false,
        );
        return;
      }

      final result = Map<String, dynamic>.from(decoded);

      if ((response.statusCode == 200 ||
          response.statusCode == 201) &&
          result['success'] == true) {
        final registeredEmail = _emailController.text.trim();
        final registeredPassword = _passwordController.text;

        await _showRegistrationNotification();

        if (!mounted) return;

        await showResultDialog(
          title: 'Registration Successful!',
          message:
          'Your FundyList professional account has been created successfully. You can now log in.',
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
        final message = result['message']?.toString() ??
            result['error']?.toString() ??
            'Unable to create your account.';

        await showResultDialog(
          title: 'Registration Failed',
          message: 'HTTP ${response.statusCode}\n\n$message',
          success: false,
        );
      }
    } on TimeoutException {
      if (!mounted) return;

      await showResultDialog(
        title: 'Connection Timeout',
        message:
        'The upload took too long. Check your internet connection and try again.',
        success: false,
      );
    } on SocketException catch (e) {
      if (!mounted) return;

      await showResultDialog(
        title: 'Network Error',
        message: 'Could not connect to the server.\n\n$e',
        success: false,
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint('REGISTRATION ERROR: $e');

      await showResultDialog(
        title: 'Registration Error',
        message: e.toString(),
        success: false,
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // ---------------------------------------------------------
  // REUSABLE FORM COMPONENTS
  // ---------------------------------------------------------

  Widget sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 17, top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: fundyBlack,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget fieldLabel(
      String label, {
        bool required = true,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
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

  InputDecoration inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontSize: 13,
        color: Colors.black38,
      ),
      prefixIcon: Icon(
        icon,
        color: fundyRed,
        size: 20,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF8F8F9),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(
          color: Color(0xFFEEEEEE),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(
          color: fundyRed,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: fundyRed),
      ),
    );
  }

  Widget textField({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    String? Function(String?)? validator,
    int maxLines = 1,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel(label),
        TextFormField(
          controller: controller,
          enabled: !_isLoading,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          textInputAction: TextInputAction.next,
          maxLines: maxLines,
          inputFormatters: inputFormatters,
          decoration: inputDecoration(
            hint: hint,
            icon: icon,
          ),
          validator: validator,
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // PROFILE PICTURE
  // ---------------------------------------------------------

  Widget buildProfilePicture() {
    return Center(
      child: Column(
        children: [
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              GestureDetector(
                onTap: profileImage == null
                    ? () => pickImage(isProfile: true)
                    : () => previewImage(
                  profileImage!,
                  'Profile Picture',
                ),
                child: Container(
                  width: 132,
                  height: 132,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: fundyRed,
                      width: 2.5,
                    ),
                  ),
                  child: CircleAvatar(
                    backgroundColor: const Color(0xFFFFEBEE),
                    backgroundImage: profileImage != null
                        ? FileImage(profileImage!)
                        : null,
                    child: profileImage == null
                        ? const Icon(
                      Icons.person_rounded,
                      color: fundyRed,
                      size: 75,
                    )
                        : null,
                  ),
                ),
              ),
              Material(
                color: fundyRed,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: _isLoading
                      ? null
                      : () => pickImage(isProfile: true),
                  customBorder: const CircleBorder(),
                  child: const Padding(
                    padding: EdgeInsets.all(11),
                    child: Icon(
                      Icons.camera_alt,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Profile Picture',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: fundyBlack,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Add a clear photo so clients can recognize you.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black54,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _isLoading
                    ? null
                    : () => pickImage(isProfile: true),
                icon: const Icon(
                  Icons.camera_alt_outlined,
                  size: 17,
                ),
                label: const Text('Camera / Gallery'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: fundyRed,
                  side: const BorderSide(color: fundyRed),
                ),
              ),
              if (profileImage != null)
                TextButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => removeImage(isProfile: true),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 17,
                  ),
                  label: const Text('Remove'),
                  style: TextButton.styleFrom(
                    foregroundColor: fundyRed,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Optional · Maximum 5 MB',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // NATIONAL ID IMAGE
  // ---------------------------------------------------------

  Widget buildIdImagePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel('Front of National ID'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: fundyGrey,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: idFrontImage == null
                  ? const Color(0xFFE5E5E5)
                  : fundyRed,
            ),
          ),
          child: Column(
            children: [
              if (idFrontImage != null) ...[
                GestureDetector(
                  onTap: () => previewImage(
                    idFrontImage!,
                    'Front of National ID',
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      idFrontImage!,
                      width: double.infinity,
                      height: 160,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 18,
                    ),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'ID image selected',
                        style: TextStyle(
                          color: Colors.green,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _isLoading
                          ? null
                          : () => removeImage(isProfile: false),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: fundyRed,
                      ),
                    ),
                  ],
                ),
              ] else
                Container(
                  height: 115,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        color: fundyRed,
                        size: 42,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'No ID image selected',
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => pickImage(isProfile: false),
                  icon: const Icon(
                    Icons.add_a_photo_outlined,
                    color: fundyRed,
                  ),
                  label: Text(
                    idFrontImage == null
                        ? 'Take photo or upload ID'
                        : 'Replace ID image',
                    style: const TextStyle(
                      color: fundyRed,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: fundyRed),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const Text(
                'Required · JPG, PNG or WebP · Maximum 5 MB',
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // PHONE NUMBER
  // ---------------------------------------------------------

  Widget buildPhoneField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel('Phone Number'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 55,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F8F9),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: const Color(0xFFEEEEEE),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: countryCode,
                  items: countryCodes.map((country) {
                    return DropdownMenuItem<String>(
                      value: country['code'],
                      child: Text(
                        country['code']!,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: _isLoading
                      ? null
                      : (value) {
                    if (value != null) {
                      setState(() => countryCode = value);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(width: 9),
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
                  final digits = (value ?? '').replaceAll(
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

  // ---------------------------------------------------------
  // GENDER
  // ---------------------------------------------------------

  Widget buildGenderDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel('Gender', required: false),
        DropdownButtonFormField<String>(
          value: selectedGender,
          isExpanded: true,
          decoration: inputDecoration(
            hint: 'Select your gender',
            icon: Icons.wc_outlined,
          ),
          items: const [
            DropdownMenuItem(value: 'Male', child: Text('Male')),
            DropdownMenuItem(value: 'Female', child: Text('Female')),
            DropdownMenuItem(value: 'Other', child: Text('Other')),
          ],
          onChanged: _isLoading
              ? null
              : (value) {
            setState(() => selectedGender = value);
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // BIRTHDAY
  // ---------------------------------------------------------

  Widget buildBirthdayPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel('Date of Birth', required: false),
        InkWell(
          onTap: _isLoading ? null : pickBirthday,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            height: 55,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F8F9),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: const Color(0xFFEEEEEE),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  color: fundyRed,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    selectedBirthday == null
                        ? 'Select your date of birth'
                        : formattedBirthday,
                    style: TextStyle(
                      fontSize: 13,
                      color: selectedBirthday == null
                          ? Colors.black38
                          : fundyBlack,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_drop_down,
                  color: Colors.grey,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // LOCATION
  // ---------------------------------------------------------

  Widget buildLocationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel('Work Location'),
        TextFormField(
          controller: _locationController,
          enabled: !_isLoading,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: inputDecoration(
            hint: 'Enter your town, county or area',
            icon: Icons.location_on_outlined,
            suffix: IconButton(
              onPressed: (_isLoading || _isDetectingLocation)
                  ? null
                  : detectCurrentLocation,
              icon: _isDetectingLocation
                  ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: fundyRed,
                ),
              )
                  : const Icon(
                Icons.my_location,
                color: fundyRed,
              ),
            ),
          ),
          validator: (value) {
            if ((value ?? '').trim().isEmpty) {
              return 'Please enter your work location';
            }

            if (value!.trim().length > 255) {
              return 'Location must not exceed 255 characters';
            }

            return null;
          },
        ),
        if (_locationMessage != null) ...[
          const SizedBox(height: 7),
          Text(
            _locationMessage!,
            style: TextStyle(
              fontSize: 11,
              color: _locationMessage!.startsWith(
                'Location detected',
              )
                  ? Colors.green
                  : Colors.black54,
            ),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------
  // PASSWORD
  // ---------------------------------------------------------

  Widget buildPasswordField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool visible,
    required VoidCallback toggle,
    bool confirm = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fieldLabel(label),
        TextFormField(
          controller: controller,
          enabled: !_isLoading,
          obscureText: !visible,
          autocorrect: false,
          enableSuggestions: false,
          decoration: inputDecoration(
            hint: hint,
            icon: Icons.lock_outline,
            suffix: IconButton(
              onPressed: _isLoading ? null : toggle,
              icon: Icon(
                visible ? Icons.visibility_off : Icons.visibility,
                color: Colors.grey,
              ),
            ),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'This field is required';
            }

            if (!confirm && value.length < 8) {
              return 'Password must be at least 8 characters';
            }

            if (confirm && value != _passwordController.text) {
              return 'Passwords do not match';
            }

            return null;
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // REGISTER BUTTON
  // ---------------------------------------------------------

  Widget buildRegisterButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        onPressed: _isLoading ? null : registerProfessional,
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
            ? const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 21,
              height: 21,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            ),
            SizedBox(width: 12),
            Text(
              'CREATING ACCOUNT...',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ],
        )
            : const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'CREATE PROFESSIONAL ACCOUNT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.3,
              ),
            ),
            SizedBox(width: 9),
            Icon(Icons.arrow_forward_rounded),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // MAIN SCREEN
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: fundyRed,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            Image.asset(
              'assets/logo.png',
              height: 38,
              width: 38,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) {
                return const Icon(
                  Icons.handyman_rounded,
                  color: Colors.white,
                  size: 32,
                );
              },
            ),
            const SizedBox(width: 10),
            const Text(
              'FundyList',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 21,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior:
          ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 35),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Join as a Professional',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: fundyBlack,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Create your professional account and connect with clients looking for your services.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 25),

                    // PROFILE PICTURE
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: 20,
                        horizontal: 15,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8F8),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFFFE0E0),
                        ),
                      ),
                      child: buildProfilePicture(),
                    ),

                    const SizedBox(height: 30),

                    // PERSONAL DETAILS
                    sectionTitle(
                      'Personal Information',
                      'Enter your personal and contact details.',
                    ),

                    textField(
                      label: 'Full Name',
                      hint: 'Enter your full name',
                      icon: Icons.person_outline,
                      controller: _nameController,
                      capitalization: TextCapitalization.words,
                      validator: (value) {
                        final name = value?.trim() ?? '';

                        if (name.length < 3 || name.length > 150) {
                          return 'Enter a valid name (3–150 characters)';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 17),

                    textField(
                      label: 'National ID / Identification Number',
                      hint: 'Enter your ID number',
                      icon: Icons.badge_outlined,
                      controller: _idController,
                      validator: (value) {
                        final id = value?.trim() ?? '';

                        if (id.isEmpty || id.length > 50) {
                          return 'Enter a valid ID number';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 17),

                    textField(
                      label: 'Email Address',
                      hint: 'Enter your email address',
                      icon: Icons.email_outlined,
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        final email = value?.trim() ?? '';

                        if (!RegExp(
                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                        ).hasMatch(email) ||
                            email.length > 150) {
                          return 'Enter a valid email address';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 17),
                    buildPhoneField(),
                    const SizedBox(height: 17),
                    buildGenderDropdown(),
                    const SizedBox(height: 17),
                    buildBirthdayPicker(),
                    const SizedBox(height: 17),
                    buildLocationField(),

                    const SizedBox(height: 30),

                    // ID VERIFICATION
                    sectionTitle(
                      'Identity Verification',
                      'Upload a clear image of the front of your national identification document.',
                    ),

                    buildIdImagePicker(),

                    const SizedBox(height: 30),

                    // PROFESSIONAL DETAILS
                    sectionTitle(
                      'Professional Details',
                      'Set your starting price for the services you provide.',
                    ),

                    textField(
                      label: 'Starting Price',
                      hint: 'e.g. 1500.00',
                      icon: Icons.payments_outlined,
                      controller: _priceController,
                      keyboardType:
                      const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,2}'),
                        ),
                      ],
                      validator: (value) {
                        final price = value?.trim() ?? '';

                        if (price.isEmpty) return null;

                        final parsed = double.tryParse(price);

                        if (parsed == null ||
                            parsed < 0 ||
                            parsed > 99999999.99) {
                          return 'Enter a valid price';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 30),

                    // ACCOUNT SECURITY
                    sectionTitle(
                      'Account Security',
                      'Create a secure password for your account.',
                    ),

                    buildPasswordField(
                      label: 'Password',
                      hint: 'Create a strong password',
                      controller: _passwordController,
                      visible: _showPassword,
                      toggle: () {
                        setState(() {
                          _showPassword = !_showPassword;
                        });
                      },
                    ),

                    const SizedBox(height: 17),

                    buildPasswordField(
                      label: 'Confirm Password',
                      hint: 'Enter your password again',
                      controller: _confirmPasswordController,
                      visible: _showConfirmPassword,
                      confirm: true,
                      toggle: () {
                        setState(() {
                          _showConfirmPassword =
                          !_showConfirmPassword;
                        });
                      },
                    ),

                    const SizedBox(height: 20),

                    // TERMS AND CONDITIONS
                    sectionTitle(
                      'Terms and Conditions',
                      'Please read the FundyList policy before creating your professional account.',
                    ),

                    buildTermsCheckbox(),

                    const SizedBox(height: 22),

                    // SUBMIT
                    buildRegisterButton(),

                    const SizedBox(height: 25),

                    // LOGIN LINK
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          const Text(
                            'Already have an account? ',
                            style: TextStyle(
                              color: Colors.black54,
                              fontSize: 13,
                            ),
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
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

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
