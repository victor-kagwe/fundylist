import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'professionalsDetail.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

const String fundyBaseUrl =
    'https://hirabe.com/fundylist/';

class ServicePage extends StatefulWidget {
  final String serviceId;
  final String serviceName;
  final String clientLocation;

  const ServicePage({
    super.key,
    required this.serviceId,
    required this.serviceName,
    required this.clientLocation,
  });

  @override
  State<ServicePage> createState() => _ServicePageState();
}

class _ServicePageState extends State<ServicePage> {
  final TextEditingController searchController =
  TextEditingController();

  List<dynamic> professionals = [];
  List<dynamic> filteredProfessionals = [];

  bool isLoading = true;
  String errorMessage = '';
  bool fallback = false;

  @override
  void initState() {
    super.initState();
    fetchProfessionals();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> fetchProfessionals() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await http
          .post(
        Uri.parse(
          '${fundyBaseUrl}getProfessionalsByService.php',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'service_id': widget.serviceId,
          'client_location': widget.clientLocation,
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned ${response.statusCode}. Please try again.',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid server response.');
      }

      if (decoded['success'] != true) {
        throw Exception(
          decoded['message']?.toString() ??
              'Unable to load professionals.',
        );
      }

      final results = decoded['professionals'] is List
          ? decoded['professionals'] as List
          : <dynamic>[];

      if (!mounted) return;

      setState(() {
        professionals = results;
        fallback = decoded['fallback'] == true;
        isLoading = false;
      });

      applySearch(searchController.text);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage =
            e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void applySearch(String query) {
    final search = query.trim().toLowerCase();

    final results = professionals.where((item) {
      if (item is! Map) return false;

      final name =
      (item['fullname'] ?? '').toString().toLowerCase();

      final skills =
      (item['skills'] ?? '').toString().toLowerCase();

      final location =
      (item['location'] ?? '').toString().toLowerCase();

      final phone =
      (item['phoneNumber'] ?? '').toString().toLowerCase();

      return search.isEmpty ||
          name.contains(search) ||
          skills.contains(search) ||
          location.contains(search) ||
          phone.contains(search);
    }).toList();

    if (!mounted) return;

    setState(() {
      filteredProfessionals = results;
    });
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

  String formatPrice(dynamic value) {
    final price =
        double.tryParse((value ?? '0').toString()) ?? 0;

    return 'KSh ${price.toStringAsFixed(0)}';
  }

  void openProfessionalDetails(
      Map<String, dynamic> professional,
      ) {
    final id = professional['id']?.toString() ??
        professional['professional_id']?.toString() ??
        '';

    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Professional ID is missing.'),
          backgroundColor: fundyRed,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfessionalsDetail(
          professionalId: id,
          serviceId: widget.serviceId,
          serviceName: widget.serviceName,
        ),
      ),
    );
  }

  Widget buildProfessionalCard(
      Map<String, dynamic> professional,
      ) {
    final name =
        professional['fullname']?.toString() ?? 'Professional';

    final skills =
        professional['skills']?.toString() ?? 'Skills not specified';

    final location =
        professional['location']?.toString() ?? 'Location not provided';

    final phone =
        professional['phoneNumber']?.toString() ?? '';

    final imageUrl =
    getImageUrl(professional['profilePicture']);

    return InkWell(
      onTap: () => openProfessionalDetails(professional),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 9,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: fundyGrey,
                  backgroundImage: imageUrl.isNotEmpty
                      ? NetworkImage(imageUrl)
                      : null,
                  child: imageUrl.isEmpty
                      ? const Icon(
                    Icons.person,
                    size: 35,
                    color: fundyRed,
                  )
                      : null,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: fundyBlack,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        widget.serviceName,
                        style: const TextStyle(
                          color: fundyRed,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: Colors.grey,
                            size: 15,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatPrice(professional['price']),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: fundyDarkRed,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: fundyGrey,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.handyman_outlined,
                    color: fundyRed,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      skills,
                      style: const TextStyle(
                        fontSize: 12,
                        color: fundyBlack,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (phone.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.phone_outlined,
                    color: Colors.grey,
                    size: 17,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    phone,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const Spacer(),
                  const Text(
                    'View details',
                    style: TextStyle(
                      color: fundyRed,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.arrow_forward_ios,
                    color: fundyRed,
                    size: 12,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget buildBody() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: fundyRed),
      );
    }

    if (errorMessage.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off,
                size: 55,
                color: fundyRed,
              ),
              const SizedBox(height: 15),
              Text(
                errorMessage,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: fetchProfessionals,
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
      );
    }

    if (filteredProfessionals.isEmpty) {
      return RefreshIndicator(
        color: fundyRed,
        onRefresh: fetchProfessionals,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 100),
            Icon(
              Icons.person_search,
              size: 70,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 15),
            const Center(
              child: Text(
                'No professionals found',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Try another search or check again later.',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: fundyRed,
      onRefresh: fetchProfessionals,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 25),
        itemCount: filteredProfessionals.length,
        itemBuilder: (context, index) {
          final item = filteredProfessionals[index];

          if (item is Map<String, dynamic>) {
            return buildProfessionalCard(item);
          }

          if (item is Map) {
            return buildProfessionalCard(
              Map<String, dynamic>.from(item),
            );
          }

          return const SizedBox.shrink();
        },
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
        title: Text(
          widget.serviceName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: fetchProfessionals,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 17, 16, 18),
            decoration: const BoxDecoration(
              color: fundyRed,
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Find the right professional',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on,
                      color: Colors.white70,
                      size: 15,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        widget.clientLocation.isEmpty
                            ? 'Location not available'
                            : widget.clientLocation,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: searchController,
                  onChanged: applySearch,
                  decoration: InputDecoration(
                    hintText: 'Search name, skill, phone or location',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: fundyRed,
                    ),
                    suffixIcon: searchController.text.isNotEmpty
                        ? IconButton(
                      onPressed: () {
                        searchController.clear();
                        applySearch('');
                      },
                      icon: const Icon(Icons.close),
                    )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 13,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!isLoading && errorMessage.isEmpty) ...[
            if (fallback)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.orange.shade200,
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.deepOrange,
                      size: 19,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No professionals matched your area. Showing all professionals registered for this service.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 13, 17, 5),
              child: Row(
                children: [
                  const Text(
                    'Available professionals',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${filteredProfessionals.length} found',
                    style: const TextStyle(
                      color: fundyRed,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
          Expanded(child: buildBody()),
        ],
      ),
    );
  }
}
