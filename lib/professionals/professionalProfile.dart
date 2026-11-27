import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../sessionmanager.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

const String profileUrl =
    'https://hirabe.com/fundylist/professionalProfile.php';

const String imageBaseUrl =
    'https://hirabe.com/fundylist/';

class ProfessionalProfile extends StatefulWidget {
  const ProfessionalProfile({super.key});

  @override
  State<ProfessionalProfile> createState() => _ProfessionalProfileState();
}

class _ProfessionalProfileState extends State<ProfessionalProfile> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  final fullnameController = TextEditingController();
  final idNumberController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final locationController = TextEditingController();
  final priceController = TextEditingController();

  int? userId;

  bool isLoading = true;
  bool isSaving = false;
  bool isEditing = false;

  String gender = '';
  String birthday = '';
  String createdAt = '';

  String? profilePictureUrl;
  String? idFrontUrl;

  File? newProfilePicture;
  File? newIdFront;

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  @override
  void dispose() {
    fullnameController.dispose();
    idNumberController.dispose();
    emailController.dispose();
    phoneController.dispose();
    locationController.dispose();
    priceController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------
  // API HELPERS
  // ------------------------------------------------------------

  Future<Map<String, dynamic>> postJson(
      String url,
      Map<String, dynamic> data,
      ) async {
    final response = await http
        .post(
      Uri.parse(url),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(data),
    )
        .timeout(const Duration(seconds: 30));

    final dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw const FormatException(
        'The server returned an invalid response.',
      );
    }

    if (decoded is! Map) {
      throw const FormatException('Invalid server response.');
    }

    final result = Map<String, dynamic>.from(decoded);

    if (response.statusCode >= 500) {
      throw Exception(
        result['message'] ?? 'A server error occurred.',
      );
    }

    return result;
  }

  String? _imageUrl(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return null;
    }

    final path = value.toString().trim();

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }

    return '$imageBaseUrl${path.replaceFirst(RegExp(r'^/+'), '')}';
  }

  // ------------------------------------------------------------
  // LOAD PROFILE
  // ------------------------------------------------------------

  Future<void> loadProfile() async {
    if (mounted) {
      setState(() => isLoading = true);
    }

    try {
      userId = await SessionManager.getUserId();

      if (userId == null || userId! <= 0) {
        throw Exception(
          'Your session has expired. Please log in again.',
        );
      }

      final data = await postJson(profileUrl, {
        'action': 'fetch',
        'user_id': userId,
      });

      if (data['success'] != true) {
        throw Exception(
          data['message'] ?? 'Unable to load your profile.',
        );
      }

      final professional = data['professional'];

      if (professional is! Map) {
        throw const FormatException(
          'The professional profile data is invalid.',
        );
      }

      if (!mounted) return;

      setState(() {
        fullnameController.text =
            (professional['fullname'] ?? '').toString();

        idNumberController.text =
            (professional['idNumber'] ?? '').toString();

        emailController.text =
            (professional['email'] ?? '').toString();

        phoneController.text =
            (professional['phoneNumber'] ?? '').toString();

        locationController.text =
            (professional['location'] ?? '').toString();

        priceController.text =
            (professional['price'] ?? '0.00').toString();

        gender = (professional['gender'] ?? '').toString();

        birthday = (professional['birthday'] ?? '').toString();

        createdAt = (professional['created_at'] ?? '').toString();

        profilePictureUrl =
            _imageUrl(professional['profilePicture']);

        idFrontUrl = _imageUrl(professional['idfront']);

        newProfilePicture = null;
        newIdFront = null;

        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);

      await showMessage(
        false,
        'Profile Loading Failed',
        errorMessage(e),
      );
    }
  }

  // ------------------------------------------------------------
  // IMAGE PICKING
  // ------------------------------------------------------------

  Future<void> pickImage(
      String imageType,
      ImageSource source,
      ) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
        maxHeight: 1600,
      );

      if (picked == null || !mounted) return;

      final file = File(picked.path);

      if (!await file.exists()) {
        throw Exception('The selected image could not be accessed.');
      }

      final fileSize = await file.length();

      if (fileSize > 5 * 1024 * 1024) {
        await showMessage(
          false,
          'Image Too Large',
          'Please select an image smaller than 5 MB.',
        );
        return;
      }

      setState(() {
        if (imageType == 'profile') {
          newProfilePicture = file;
        } else if (imageType == 'front') {
          newIdFront = file;
        }
      });
    } catch (e) {
      if (!mounted) return;

      await showMessage(
        false,
        'Image Selection Failed',
        errorMessage(e),
      );
    }
  }

  Future<void> showImageOptions(String imageType) async {
    if (!isEditing) {
      showImagePreview(imageType);
      return;
    }

    await showModalBottomSheet(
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
                const Text(
                  'Choose Image Source',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: fundyBlack,
                  ),
                ),
                const SizedBox(height: 18),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_rounded,
                    color: fundyRed,
                  ),
                  title: const Text('Take a Photo'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    pickImage(imageType, ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_rounded,
                    color: fundyRed,
                  ),
                  title: const Text('Choose from Gallery'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    pickImage(imageType, ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void showImagePreview(String imageType) {
    final File? newFile = imageType == 'profile'
        ? newProfilePicture
        : newIdFront;

    final String? existingUrl = imageType == 'profile'
        ? profilePictureUrl
        : idFrontUrl;

    final String title = imageType == 'profile'
        ? 'Profile Picture'
        : 'ID Front Image';

    if (newFile == null && existingUrl == null) {
      showMessage(
        false,
        'Image Not Available',
        'No image has been uploaded yet.',
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: InteractiveViewer(
                  child: newFile != null
                      ? Image.file(
                    newFile,
                    fit: BoxFit.contain,
                  )
                      : Image.network(
                    existingUrl!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) {
                      return const Padding(
                        padding: EdgeInsets.all(30),
                        child: Icon(
                          Icons.broken_image,
                          color: Colors.white,
                          size: 60,
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 15),
            ],
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------
  // IMAGE WIDGETS
  // ------------------------------------------------------------

  Widget buildProfilePicture() {
    ImageProvider? imageProvider;

    if (newProfilePicture != null) {
      imageProvider = FileImage(newProfilePicture!);
    } else if (profilePictureUrl != null) {
      imageProvider = NetworkImage(profilePictureUrl!);
    }

    return Center(
      child: GestureDetector(
        onTap: () => showImageOptions('profile'),
        child: Stack(
          children: [
            CircleAvatar(
              radius: 58,
              backgroundColor: fundyRed.withValues(alpha: 0.10),
              backgroundImage: imageProvider,
              child: imageProvider == null
                  ? const Icon(
                Icons.person,
                size: 65,
                color: fundyRed,
              )
                  : null,
            ),
            if (isEditing)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: const BoxDecoration(
                    color: fundyRed,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget buildIdFrontCard() {
    Widget image;

    if (newIdFront != null) {
      image = Image.file(
        newIdFront!,
        fit: BoxFit.cover,
      );
    } else if (idFrontUrl != null) {
      image = Image.network(
        idFrontUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) {
          return const Icon(
            Icons.broken_image_outlined,
            color: Colors.grey,
            size: 40,
          );
        },
      );
    } else {
      image = const Icon(
        Icons.add_a_photo_outlined,
        color: fundyRed,
        size: 38,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ID Front Image',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 9),
        GestureDetector(
          onTap: () => showImageOptions('front'),
          child: Container(
            height: 155,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: fundyGrey,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: Colors.grey.shade300,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(child: image),
                if (isEditing)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: fundyRed,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.edit,
                        size: 17,
                        color: Colors.white,
                      ),
                    ),
                  ),
                if (newIdFront != null)
                  Positioned(
                    left: 7,
                    top: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.shade700,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'NEW',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isEditing ? 'Tap to replace image' : 'Tap to preview',
          style: const TextStyle(
            fontSize: 11,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // FORM FIELDS
  // ------------------------------------------------------------

  Widget buildField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          readOnly: !isEditing,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: isEditing ? Colors.white : fundyGrey,
            prefixIcon: Icon(icon, color: fundyRed),
            contentPadding: const EdgeInsets.all(15),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: Colors.grey.shade200,
              ),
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
          ),
        ),
      ],
    );
  }

  Widget buildGenderDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Gender',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: gender.isEmpty ? null : gender,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: isEditing ? Colors.white : fundyGrey,
            prefixIcon: const Icon(
              Icons.people_outline,
              color: fundyRed,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          hint: const Text('Select gender'),
          items: ['Male', 'Female', 'Other']
              .map(
                (item) => DropdownMenuItem<String>(
              value: item,
              child: Text(item),
            ),
          )
              .toList(),
          onChanged: isEditing
              ? (value) {
            setState(() => gender = value ?? '');
          }
              : null,
        ),
      ],
    );
  }

  Widget buildBirthdayField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Date of Birth',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: isEditing ? selectBirthday : null,
          child: InputDecorator(
            decoration: InputDecoration(
              prefixIcon: const Icon(
                Icons.calendar_month,
                color: fundyRed,
              ),
              filled: true,
              fillColor: isEditing ? Colors.white : fundyGrey,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    birthday.isEmpty
                        ? 'Select date of birth'
                        : birthday,
                  ),
                ),
                if (isEditing)
                  const Icon(
                    Icons.edit_calendar,
                    color: fundyRed,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // DATE PICKER
  // ------------------------------------------------------------

  Future<void> selectBirthday() async {
    final parsedDate = DateTime.tryParse(birthday);

    final now = DateTime.now();

    final initialDate = parsedDate != null &&
        !parsedDate.isAfter(now)
        ? parsedDate
        : DateTime(1995);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1920),
      lastDate: now,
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

    if (picked != null && mounted) {
      setState(() {
        birthday =
        '${picked.year.toString().padLeft(4, '0')}-'
            '${picked.month.toString().padLeft(2, '0')}-'
            '${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  // ------------------------------------------------------------
  // UPDATE PROFILE
  // ------------------------------------------------------------

  Future<void> updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (userId == null) {
      await showMessage(
        false,
        'Session Expired',
        'Please log in again to update your profile.',
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => isSaving = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(profileUrl),
      );

      request.headers['Accept'] = 'application/json';

      // These are the only profile fields supported by the
      // current professionals table.
      request.fields.addAll({
        'action': 'update',
        'user_id': userId.toString(),
        'fullname': fullnameController.text.trim(),
        'idNumber': idNumberController.text.trim(),
        'email': emailController.text.trim(),
        'phoneNumber': phoneController.text.trim(),
        'gender': gender,
        'birthday': birthday,
        'location': locationController.text.trim(),
        'price': priceController.text.trim().isEmpty
            ? '0.00'
            : priceController.text.trim(),
      });

      if (newProfilePicture != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'profilePicture',
            newProfilePicture!.path,
          ),
        );
      }

      if (newIdFront != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'idfront',
            newIdFront!.path,
          ),
        );
      }

      final streamed = await request.send().timeout(
        const Duration(seconds: 60),
      );

      final response = await http.Response.fromStream(streamed);

      final dynamic decoded;

      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        throw const FormatException(
          'The server returned an invalid response.',
        );
      }

      if (decoded is! Map || decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['message'] ?? 'Unable to update profile.'
              : 'Invalid server response.',
        );
      }

      final professional = decoded['professional'];

      if (professional is! Map) {
        throw const FormatException(
          'The updated profile response is invalid.',
        );
      }

      final updatedName =
      (professional['fullname'] ?? fullnameController.text)
          .toString();

      final updatedEmail =
      (professional['email'] ?? emailController.text)
          .toString();

      final updatedPhone =
      (professional['phoneNumber'] ?? phoneController.text)
          .toString();

      await SessionManager.updateSession(
        fullName: updatedName,
        email: updatedEmail,
        phoneNumber: updatedPhone,
      );

      if (!mounted) return;

      setState(() {
        fullnameController.text = updatedName;
        emailController.text = updatedEmail;
        phoneController.text = updatedPhone;

        idNumberController.text =
            (professional['idNumber'] ?? idNumberController.text)
                .toString();

        locationController.text =
            (professional['location'] ?? '').toString();

        priceController.text =
            (professional['price'] ?? priceController.text).toString();

        gender = (professional['gender'] ?? '').toString();

        birthday = (professional['birthday'] ?? '').toString();

        profilePictureUrl =
            _imageUrl(professional['profilePicture']);

        idFrontUrl = _imageUrl(professional['idfront']);

        newProfilePicture = null;
        newIdFront = null;

        isEditing = false;
        isSaving = false;
      });

      await showMessage(
        true,
        'Profile Updated!',
        decoded['message'] ??
            'Your professional profile has been updated successfully.',
      );

      if (!mounted) return;

      await loadProfile();
    } catch (e) {
      if (!mounted) return;

      setState(() => isSaving = false);

      await showMessage(
        false,
        'Update Failed',
        errorMessage(e),
      );
    }
  }

  // ------------------------------------------------------------
  // CANCEL EDITING
  // ------------------------------------------------------------

  void cancelEditing() {
    setState(() {
      isEditing = false;
      newProfilePicture = null;
      newIdFront = null;
    });

    loadProfile();
  }

  // ------------------------------------------------------------
  // MESSAGES
  // ------------------------------------------------------------

  String errorMessage(Object error) {
    final message = error.toString().replaceFirst(
      'Exception: ',
      '',
    );

    if (message.contains('TimeoutException')) {
      return 'The request timed out. Please check your internet connection.';
    }

    if (error is FormatException) {
      return 'The server returned an invalid response.';
    }

    return message;
  }

  Future<void> showMessage(
      bool success,
      String title,
      String message,
      ) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                success
                    ? Icons.check_circle_rounded
                    : Icons.error_rounded,
                size: 65,
                color: success ? Colors.green : fundyRed,
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: fundyBlack,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  foregroundColor: Colors.white,
                ),
                child: const Text('OK'),
              ),
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------
  // MAIN UI
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        backgroundColor: fundyRed,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Professional Profile',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            onPressed: isLoading || isSaving ? null : loadProfile,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(
          color: fundyRed,
        ),
      )
          : RefreshIndicator(
        color: fundyRed,
        onRefresh: loadProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 600,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),

                    buildProfilePicture(),

                    const SizedBox(height: 12),

                    Text(
                      fullnameController.text.isEmpty
                          ? 'Professional Profile'
                          : fullnameController.text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: fundyBlack,
                      ),
                    ),

                    const SizedBox(height: 5),

                    const Text(
                      'Manage your professional information',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),

                    const SizedBox(height: 25),

                    // PROFILE IMAGES
                    _section(
                      'Profile Images',
                      Icons.photo_library_outlined,
                      buildIdFrontCard(),
                    ),

                    const SizedBox(height: 18),

                    // PERSONAL INFORMATION
                    _section(
                      'Personal Information',
                      Icons.person_outline,
                      Column(
                        children: [
                          buildField(
                            label: 'Full Name',
                            hint: 'Enter your full name',
                            controller: fullnameController,
                            icon: Icons.person_outline,
                            validator: (value) {
                              if (value == null ||
                                  value.trim().length < 3) {
                                return 'Enter your full name';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          buildField(
                            label: 'ID / Identification Number',
                            hint: 'Enter your ID number',
                            controller: idNumberController,
                            icon: Icons.badge_outlined,
                            validator: (value) {
                              if (value == null ||
                                  value.trim().isEmpty) {
                                return 'Enter your ID number';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          buildField(
                            label: 'Email Address',
                            hint: 'Enter your email',
                            controller: emailController,
                            icon: Icons.email_outlined,
                            keyboardType:
                            TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null ||
                                  !RegExp(
                                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                  ).hasMatch(value.trim())) {
                                return 'Enter a valid email';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          buildField(
                            label: 'Phone Number',
                            hint: '+254712345678',
                            controller: phoneController,
                            icon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            validator: (value) {
                              if (value == null ||
                                  !RegExp(
                                    r'^\+[0-9]{6,19}$',
                                  ).hasMatch(value.trim())) {
                                return 'Enter a valid international phone number';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          buildGenderDropdown(),

                          const SizedBox(height: 16),

                          buildBirthdayField(),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // PROFESSIONAL INFORMATION
                    _section(
                      'Professional Information',
                      Icons.work_outline,
                      Column(
                        children: [
                          buildField(
                            label: 'Work Location',
                            hint: 'Enter your work location',
                            controller: locationController,
                            icon: Icons.location_on_outlined,
                          ),

                          const SizedBox(height: 16),

                          buildField(
                            label: 'Starting Price (KSh)',
                            hint: 'Enter your starting price',
                            controller: priceController,
                            icon: Icons.payments_outlined,
                            keyboardType:
                            const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (value) {
                              final price =
                              double.tryParse(value ?? '');

                              if (price == null ||
                                  !price.isFinite ||
                                  price < 0) {
                                return 'Enter a valid price';
                              }

                              return null;
                            },
                          ),
                        ],
                      ),
                    ),

                    if (createdAt.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        'Member since: ${createdAt.split(' ').first}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],

                    const SizedBox(height: 22),

                    if (!isEditing)
                      SizedBox(
                        height: 53,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            setState(() => isEditing = true);
                          },
                          icon: const Icon(Icons.edit_rounded),
                          label: const Text('EDIT PROFILE'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: fundyRed,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      )
                    else ...[
                      SizedBox(
                        height: 53,
                        child: ElevatedButton(
                          onPressed:
                          isSaving ? null : updateProfile,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: fundyRed,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: isSaving
                              ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                              : const Text(
                            'SAVE CHANGES',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      OutlinedButton(
                        onPressed:
                        isSaving ? null : cancelEditing,
                        child: const Text('CANCEL'),
                      ),
                    ],

                    const SizedBox(height: 25),

                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: fundyRed.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: fundyRed,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Your identification image is a private '
                                  'account document. Your password is not '
                                  'displayed or changed on this page.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // SECTION CARD
  // ------------------------------------------------------------

  Widget _section(
      String title,
      IconData icon,
      Widget child,
      ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: fundyRed),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: fundyBlack,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}
