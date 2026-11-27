import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'clients/clientSignup.dart';
import 'professionals/professionalSignup.dart';
import 'loginScreen.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyGreen = Color(0xFF16A34A);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);
const Color fundyBackground = Color(0xFFF8F9FC);

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const String servicesUrl =
      'https://hirabe.com/fundylist/getServices.php';

  final TextEditingController _searchController =
  TextEditingController();

  List<Map<String, dynamic>> services = [];

  bool isLoadingServices = true;
  String? servicesError;

  String searchQuery = '';
  int? selectedServiceId;

  final List<Map<String, dynamic>> serviceStyles = [
    {
      'icon': Icons.plumbing_rounded,
      'color': Color(0xFF168AAD),
      'light': Color(0xFFE0F5FA),
    },
    {
      'icon': Icons.electrical_services_rounded,
      'color': Color(0xFFFF9800),
      'light': Color(0xFFFFF0D9),
    },
    {
      'icon': Icons.cleaning_services_rounded,
      'color': Color(0xFF16A085),
      'light': Color(0xFFDDF7EF),
    },
    {
      'icon': Icons.format_paint_rounded,
      'color': Color(0xFF8E44AD),
      'light': Color(0xFFF0E2F7),
    },
    {
      'icon': Icons.handyman_rounded,
      'color': Color(0xFFE53935),
      'light': Color(0xFFFFE3E3),
    },
    {
      'icon': Icons.face_rounded,
      'color': Color(0xFFE84393),
      'light': Color(0xFFFFE4F0),
    },
    {
      'icon': Icons.home_repair_service_rounded,
      'color': Color(0xFF3978D4),
      'light': Color(0xFFE2EDFF),
    },
    {
      'icon': Icons.local_laundry_service_rounded,
      'color': Color(0xFF009688),
      'light': Color(0xFFDDF5F1),
    },
    {
      'icon': Icons.pest_control_rounded,
      'color': Color(0xFF795548),
      'light': Color(0xFFEFEBE9),
    },
    {
      'icon': Icons.more_horiz_rounded,
      'color': Color(0xFF607D8B),
      'light': Color(0xFFECEFF1),
    },
  ];

  @override
  void initState() {
    super.initState();
    fetchServices();
  }

  Future<void> fetchServices() async {
    if (!mounted) return;

    setState(() {
      isLoadingServices = true;
      servicesError = null;
    });

    try {
      final response = await http.get(
        Uri.parse(servicesUrl),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}');
      }

      final dynamic data = jsonDecode(response.body);

      if (data is! Map || data['success'] != true) {
        throw Exception(
          data is Map
              ? data['message'] ?? 'Unable to fetch services.'
              : 'Invalid server response.',
        );
      }

      final List<dynamic> result = data['services'] ?? [];

      final fetchedServices = result.map((item) {
        return Map<String, dynamic>.from(item);
      }).toList();

      if (!mounted) return;

      setState(() {
        services = fetchedServices;
        isLoadingServices = false;
        servicesError = null;

        if (selectedServiceId != null &&
            !services.any((service) =>
            int.tryParse(service['id'].toString()) ==
                selectedServiceId)) {
          selectedServiceId = null;
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingServices = false;
        servicesError = 'Unable to load services. Please try again.';
      });

      debugPrint('Services API Error: $e');
    }
  }

  List<Map<String, dynamic>> get filteredServices {
    return services.where((service) {
      final name = (service['name'] ?? '').toString().toLowerCase();

      final matchesSearch = name.contains(searchQuery.toLowerCase());

      final int? serviceId =
      int.tryParse(service['id'].toString());

      final matchesSelection =
          selectedServiceId == null ||
              serviceId == selectedServiceId;

      return matchesSearch && matchesSelection;
    }).toList();
  }

  Map<String, dynamic> getServiceStyle(int index) {
    return serviceStyles[index % serviceStyles.length];
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void openPage(Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }

  void openClientSignup() {
    openPage(const ClientSignupPage());
  }

  void openProfessionalSignup() {
    openPage(const ProfessionalSignupPage());
  }

  void openLogin() {
    openPage(const LoginPage());
  }

  Widget buildSectionHeading(
      String title,
      String subtitle, {
        Widget? trailing,
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: fundyBlack,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            searchQuery = value.trim();
          });
        },
        decoration: InputDecoration(
          hintText: 'What service are you looking for?',
          hintStyle: const TextStyle(
            fontSize: 13,
            color: Colors.grey,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: fundyRed,
            size: 23,
          ),
          suffixIcon: searchQuery.isNotEmpty
              ? IconButton(
            onPressed: () {
              _searchController.clear();
              setState(() => searchQuery = '');
            },
            icon: const Icon(Icons.close_rounded),
          )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 17),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: fundyRed,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget buildServiceDropdown() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          isExpanded: true,
          value: selectedServiceId,
          hint: const Row(
            children: [
              Icon(Icons.category_rounded, color: fundyRed),
              SizedBox(width: 10),
              Text(
                'Choose a service category',
                style: TextStyle(fontSize: 13),
              ),
            ],
          ),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: fundyRed,
          ),
          items: [
            const DropdownMenuItem<int?>(
              value: null,
              child: Text(
                'All Services',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            ...services.map((service) {
              final id = int.tryParse(service['id'].toString());

              return DropdownMenuItem<int?>(
                value: id,
                child: Text(
                  service['name'].toString(),
                  style: const TextStyle(fontSize: 14),
                ),
              );
            }),
          ],
          onChanged: (value) {
            setState(() => selectedServiceId = value);
          },
        ),
      ),
    );
  }

  Widget buildServiceCard(
      Map<String, dynamic> service,
      int index,
      ) {
    final style = getServiceStyle(index);

    final Color color = style['color'];
    final Color light = style['light'];
    final IconData icon = style['icon'];

    final String name = service['name'].toString();

    return GestureDetector(
      onTap: openClientSignup,
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 13),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.15)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.035),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 52,
              width: 52,
              decoration: BoxDecoration(
                color: light,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const Spacer(),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: fundyBlack,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Text(
                  'Explore',
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 15,
                  color: color,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget buildServicesCarousel() {
    final displayedServices = filteredServices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildSectionHeading(
          'Explore Services',
          'Find the right expert for your next project.',
          trailing: Text(
            '${services.length} services',
            style: const TextStyle(
              color: fundyRed,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 18),

        if (isLoadingServices)
          const SizedBox(
            height: 180,
            child: Center(
              child: CircularProgressIndicator(color: fundyRed),
            ),
          )
        else if (servicesError != null)
          SizedBox(
            height: 150,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    color: Colors.grey,
                    size: 35,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    servicesError!,
                    style: const TextStyle(color: Colors.grey),
                  ),
                  TextButton.icon(
                    onPressed: fetchServices,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try Again'),
                  ),
                ],
              ),
            ),
          )
        else if (services.isEmpty)
            SizedBox(
              height: 140,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.category_outlined,
                      color: Colors.grey,
                      size: 35,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'No services available yet.',
                      style: TextStyle(color: Colors.grey),
                    ),
                    TextButton(
                      onPressed: fetchServices,
                      child: const Text('Refresh'),
                    ),
                  ],
                ),
              ),
            )
          else if (displayedServices.isEmpty)
              const SizedBox(
                height: 130,
                child: Center(
                  child: Text(
                    'No matching services found.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              SizedBox(
                height: 180,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 4,
                  ),
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: displayedServices.length,
                  itemBuilder: (context, index) {
                    return buildServiceCard(
                      displayedServices[index],
                      index,
                    );
                  },
                ),
              ),
      ],
    );
  }

  Widget buildSignupSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: fundyBlack,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 15,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Get Started with FundyList',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Join our community. Find professionals or grow your business.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: openClientSignup,
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text(
                    'Hire a Pro',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fundyRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: 15,
                      horizontal: 5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: openProfessionalSignup,
                  icon: const Icon(
                    Icons.person_add_alt_1_rounded,
                    size: 18,
                  ),
                  label: const Text(
                    'Become a Pro',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: fundyBlack,
                    padding: const EdgeInsets.symmetric(
                      vertical: 15,
                      horizontal: 5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // GREEN LOGIN BUTTON
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: openLogin,
              icon: const Icon(Icons.login_rounded, size: 19),
              label: const Text(
                'Already Have an Account? Login',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyGreen,
                foregroundColor: Colors.white,
                elevation: 2,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildProfessionalPromotion() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [fundyRed, fundyDarkRed],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.trending_up_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(height: 17),
          const Text(
            'Grow Your Business with FundyList',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 9),
          const Text(
            'Connect with more customers, showcase your skills and grow your professional business.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: openProfessionalSignup,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: fundyRed,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Join as a Professional',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildHeroSection() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [fundyRed, fundyDarkRed],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: fundyRed.withOpacity(0.20),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.verified_rounded,
                  color: Colors.white,
                  size: 15,
                ),
                SizedBox(width: 6),
                Text(
                  'YOUR TRUSTED MARKETPLACE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Find the Right Professional for Every Job.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 29,
              height: 1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Connect with skilled professionals, compare services and get your projects done with confidence.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 17,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'Your Marketplace. Your Professionals.',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 5),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: fundyRed.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                'assets/logo1.png',
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) {
                  return const Icon(
                    Icons.home_repair_service_rounded,
                    color: fundyRed,
                    size: 28,
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Text(
              'FundyList',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: fundyBlack,
                letterSpacing: 0.3,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.circle,
                  size: 7,
                  color: fundyGreen,
                ),
                SizedBox(width: 6),
                Text(
                  'WELCOME',
                  style: TextStyle(
                    color: fundyGreen,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyBackground,
      body: SafeArea(
        child: RefreshIndicator(
          color: fundyRed,
          onRefresh: fetchServices,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildHeader(),

                buildHeroSection(),

                buildSearchBar(),

                const SizedBox(height: 13),

                if (isLoadingServices)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: LinearProgressIndicator(
                      color: fundyRed,
                      backgroundColor: fundyGrey,
                    ),
                  )
                else if (servicesError == null && services.isNotEmpty)
                  buildServiceDropdown(),

                const SizedBox(height: 25),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: buildSignupSection(),
                ),

                const SizedBox(height: 30),

                buildServicesCarousel(),

                const SizedBox(height: 30),

                buildProfessionalPromotion(),

                const SizedBox(height: 25),

                const Center(
                  child: Column(
                    children: [
                      Text(
                        'FundyList',
                        style: TextStyle(
                          color: fundyBlack,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Connecting people with skilled professionals.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        '© 2026 FundyList. All Rights Reserved.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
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
    );
  }
}
