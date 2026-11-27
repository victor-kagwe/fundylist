
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'requestBooking.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

const String fundyBaseUrl =
    'https://hirabe.com/fundylist/';

class ProfessionalsDetail extends StatefulWidget {
  final String professionalId;
  final String serviceId;
  final String serviceName;

  const ProfessionalsDetail({
    super.key,
    required this.professionalId,
    required this.serviceId,
    required this.serviceName,
  });

  @override
  State<ProfessionalsDetail> createState() =>
      _ProfessionalsDetailState();
}

class _ProfessionalsDetailState
    extends State<ProfessionalsDetail> {
  bool isLoading = true;
  String errorMessage = '';
  Map<String, dynamic>? professional;

  @override
  void initState() {
    super.initState();
    fetchDetails();
  }

  String getImageUrl(dynamic value) {
    final image = (value ?? '').toString().trim();

    if (image.isEmpty) return '';

    if (image.startsWith('http://') ||
        image.startsWith('https://')) {
      return image;
    }

    return '$fundyBaseUrl${image.startsWith('/') ? image.substring(1) : image}';
  }

  double getPrice(dynamic value) {
    return double.tryParse(
      (value ?? '0').toString().replaceAll(',', ''),
    ) ??
        0;
  }

  String formatPrice(dynamic value) {
    return 'KSh ${getPrice(value).toStringAsFixed(0)}';
  }

  Future<void> fetchDetails() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await http
          .post(
        Uri.parse(
          '${fundyBaseUrl}getProfessionalDetails.php',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'professional_id': widget.professionalId,
          'service_id': widget.serviceId,
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned ${response.statusCode}.',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        throw Exception('Invalid server response.');
      }

      if (decoded['success'] != true) {
        throw Exception(
          decoded['message']?.toString() ??
              'Unable to load professional details.',
        );
      }

      final data = decoded['professional'];

      if (data is! Map) {
        throw Exception(
          'Professional details were not found.',
        );
      }

      if (!mounted) return;

      setState(() {
        professional = Map<String, dynamic>.from(data);
        isLoading = false;
      });
    } on FormatException {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = 'The server returned invalid JSON.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e
            .toString()
            .replaceFirst('Exception: ', '');
      });
    }
  }

  void openBookingPage() {
    if (professional == null) return;

    final price = getPrice(professional!['price']);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RequestBookingPage(
          professionalId: int.tryParse(widget.professionalId) ?? 0,
          serviceId: int.tryParse(widget.serviceId) ?? 0,
          estimatedPrice: price,
        ),
      ),
    );
  }

  Widget detailTile(
      IconData icon,
      String title,
      String value,
      ) {
    final displayValue =
    value.trim().isEmpty ? 'Not provided' : value.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: fundyRed.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              color: fundyRed,
              size: 20,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  displayValue,
                  style: const TextStyle(
                    fontSize: 14,
                    color: fundyBlack,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget sectionTitle(
      String title, {
        IconData? icon,
      }) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 13,
        top: 5,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              color: fundyRed,
              size: 20,
            ),
            const SizedBox(width: 8),
          ],
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: fundyBlack,
            ),
          ),
        ],
      ),
    );
  }

  List<String> convertToStringList(dynamic value) {
    if (value == null) return [];

    if (value is List) {
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final text = value.toString().trim();

    if (text.isEmpty) return [];

    return text
        .split(RegExp(r'[,;\n]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Widget buildSkills() {
    final skills = convertToStringList(
      professional?['skills'],
    );

    if (skills.isEmpty) {
      return const Text(
        'No skills have been added yet.',
        style: TextStyle(color: Colors.grey),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: skills.map((skill) {
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: fundyRed.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: fundyRed.withValues(alpha: 0.18),
            ),
          ),
          child: Text(
            skill,
            style: const TextStyle(
              color: fundyDarkRed,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget buildPortfolio() {
    final items = convertToStringList(
      professional?['portfolio'],
    );

    if (items.isEmpty) {
      return const Text(
        'No portfolio information has been added.',
        style: TextStyle(color: Colors.grey),
      );
    }

    return Column(
      children: items.map((item) {
        final isUrl = item.startsWith('http://') ||
            item.startsWith('https://');

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 9),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: fundyGrey,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isUrl ? Icons.link : Icons.work_outline,
                color: fundyRed,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SelectableText(
                  item,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget buildContent() {
    final data = professional!;

    final name =
    (data['fullname'] ?? 'Professional').toString();

    // Supports both common profile image field names.
    final imageUrl = getImageUrl(
      data['profilePicture'] ?? data['profile_Image'],
    );

    final location = (data['location'] ?? '').toString();
    final phone = (data['phoneNumber'] ?? '').toString();
    final email = (data['email'] ?? '').toString();
    final gender = (data['gender'] ?? '').toString();
    final birthday = (data['birthday'] ?? '').toString();

    final price = formatPrice(data['price']);

    final service =
    (data['service_name'] ?? widget.serviceName).toString();

    return RefreshIndicator(
      color: fundyRed,
      onRefresh: fetchDetails,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          17,
          18,
          17,
          30,
        ),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 55,
                  backgroundColor: fundyGrey,
                  backgroundImage: imageUrl.isNotEmpty
                      ? NetworkImage(imageUrl)
                      : null,
                  onBackgroundImageError: imageUrl.isNotEmpty
                      ? (exception, stackTrace) {
                    debugPrint(
                      'Profile image error: $exception',
                    );
                  }
                      : null,
                  child: imageUrl.isEmpty
                      ? const Icon(
                    Icons.person,
                    color: fundyRed,
                    size: 55,
                  )
                      : null,
                ),
                const SizedBox(height: 15),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: fundyBlack,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  service,
                  style: const TextStyle(
                    color: fundyRed,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 17,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: fundyRed.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: Text(
                    price,
                    style: const TextStyle(
                      color: fundyDarkRed,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          sectionTitle(
            'Contact information',
            icon: Icons.contact_phone,
          ),

          detailTile(
            Icons.phone_outlined,
            'Phone number',
            phone,
          ),

          detailTile(
            Icons.email_outlined,
            'Email address',
            email,
          ),

          detailTile(
            Icons.location_on_outlined,
            'Location',
            location,
          ),

          const Divider(height: 25),

          sectionTitle(
            'Professional information',
            icon: Icons.person_outline,
          ),

          detailTile(
            Icons.wc_outlined,
            'Gender',
            gender,
          ),

          detailTile(
            Icons.cake_outlined,
            'Birthday',
            birthday,
          ),

          const Divider(height: 25),

          sectionTitle(
            'Skills and expertise',
            icon: Icons.handyman_outlined,
          ),

          buildSkills(),

          const SizedBox(height: 23),

          sectionTitle(
            'Portfolio',
            icon: Icons.work_outline,
          ),

          buildPortfolio(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: fundyRed,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        title: const Text(
          'Professional Details',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: isLoading ? null : fetchDetails,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(
          color: fundyRed,
        ),
      )
          : errorMessage.isNotEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off,
                color: fundyRed,
                size: 55,
              ),
              const SizedBox(height: 15),
              Text(
                errorMessage,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: fetchDetails,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      )
          : professional == null
          ? const Center(
        child: Text('Professional not found.'),
      )
          : buildContent(),
      bottomNavigationBar: professional != null
          ? SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            17,
            12,
            17,
            12,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.07),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: SizedBox(
            width: double.infinity,
            height: 53,
            child: ElevatedButton.icon(
              onPressed: openBookingPage,
              icon: const Icon(Icons.calendar_month),
              label: const Text(
                'Book Professional',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade600,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ),
      )
          : null,
    );
  }
}
