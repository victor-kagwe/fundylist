
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';
import 'package:fundylist/loginScreen.dart';

import 'professionalProfile.dart';
import 'myServices.dart';
import 'professionalRequests.dart';
import 'ongoingJobs.dart';
import 'myJobs.dart';
import 'deleteAccount.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);
const Color fundyWhite = Colors.white;

const String servicesUrl =
    'https://hirabe.com/fundylist/getServices.php';

const String requestsUrl =
    'https://hirabe.com/fundylist/professionalRequests.php';

const String bookingsUrl =
    'https://hirabe.com/fundylist/bookings.php';

const String professionalBookingActionsUrl =
    'https://hirabe.com/fundylist/professionalBookingActions.php';

class ProfessionalDashboard extends StatefulWidget {
  const ProfessionalDashboard({super.key});

  @override
  State<ProfessionalDashboard> createState() =>
      _ProfessionalDashboardState();
}

class _ProfessionalDashboardState extends State<ProfessionalDashboard> {
  final PageController _carouselController =
  PageController(viewportFraction: 0.88);

  Timer? _carouselTimer;

  String selectedPage = 'home';

  String professionalName = 'Professional';
  String professionalEmail = '';
  String professionalPhone = '';

  int? professionalId;

  int pendingRequestsCount = 0;
  int ongoingProjectsCount = 0;
  int ongoingJobsCount = 0;
  int completedJobsCount = 0;

  List<Map<String, dynamic>> services = [];

  bool isLoadingServices = true;
  bool isLoggedIn = false;
  bool isLoadingRequestCount = false;
  bool isLoadingOngoingProjects = false;
  bool isLoadingBookingStats = false;

  String servicesError = '';

  int carouselIndex = 0;

  final List<Color> cardColors = const [
    Color(0xFFFFE4E1),
    Color(0xFFE3F2FD),
    Color(0xFFE8F5E9),
    Color(0xFFFFF3E0),
    Color(0xFFF3E5F5),
    Color(0xFFE0F7FA),
  ];

  final List<IconData> serviceIcons = const [
    Icons.plumbing,
    Icons.electrical_services,
    Icons.handyman,
    Icons.format_paint,
    Icons.home_repair_service,
    Icons.cleaning_services,
    Icons.construction,
    Icons.build,
    Icons.design_services,
    Icons.local_laundry_service,
  ];

  // --------------------------------------------------
  // DRAWER ITEMS
  // --------------------------------------------------

  final List<Map<String, dynamic>> drawerItems = [
    {
      'title': 'My Profile',
      'page': 'profile',
      'icon': Icons.person_outline,
    },
    {
      'title': 'My Services',
      'page': 'services',
      'icon': Icons.home_repair_service_outlined,
    },
    {
      'title': 'Requests',
      'page': 'requests',
      'icon': Icons.assignment_outlined,
    },
    {
      'title': 'Ongoing Projects',
      'page': 'ongoing_projects',
      'icon': Icons.engineering_outlined,
    },
    {
      'title': 'My Jobs',
      'page': 'my_jobs',
      'icon': Icons.task_alt_rounded,
    },
    {
      'title': 'Payments',
      'page': 'payments',
      'icon': Icons.payments_outlined,
    },
    {
      'title': 'Notifications',
      'page': 'notifications',
      'icon': Icons.notifications_none,
    },
    {
      'title': 'Settings',
      'page': 'settings',
      'icon': Icons.settings_outlined,
    },
    {
      'title': 'Reports',
      'page': 'reports',
      'icon': Icons.bar_chart_outlined,
    },
    {
      'title': 'Delete Account',
      'page': 'delete_account',
      'icon': Icons.delete_forever_outlined,
    },
  ];

  // --------------------------------------------------
  // BOTTOM NAVIGATION ITEMS
  // --------------------------------------------------

  final List<Map<String, dynamic>> bottomItems = [
    {
      'title': 'Services',
      'page': 'services',
      'icon': Icons.home_repair_service_outlined,
      'activeIcon': Icons.home_repair_service,
    },
    {
      'title': 'Ongoing',
      'page': 'ongoing_projects',
      'icon': Icons.engineering_outlined,
      'activeIcon': Icons.engineering_rounded,
    },
    {
      'title': 'My Jobs',
      'page': 'my_jobs',
      'icon': Icons.task_alt_outlined,
      'activeIcon': Icons.task_alt_rounded,
    },
    {
      'title': 'Notifications',
      'page': 'notifications',
      'icon': Icons.notifications_none,
      'activeIcon': Icons.notifications,
    },
    {
      'title': 'Reports',
      'page': 'reports',
      'icon': Icons.bar_chart_outlined,
      'activeIcon': Icons.bar_chart,
    },
  ];

  @override
  void initState() {
    super.initState();
    _initializeDashboard();
  }

  // --------------------------------------------------
  // INITIALIZATION
  // --------------------------------------------------

  Future<void> _initializeDashboard() async {
    await _loadSession();

    if (!mounted) return;

    if (!isLoggedIn) {
      _goToLogin();
      return;
    }

    await Future.wait([
      fetchServices(),
      fetchPendingRequestCount(),
      fetchBookingSummary(),
      fetchOngoingJobsCount(),
    ]);

    if (!mounted) return;

    _startCarousel();
  }

  // --------------------------------------------------
  // SESSION
  // --------------------------------------------------

  Future<void> _loadSession() async {
    try {
      final loggedIn = await SessionManager.isLoggedIn();
      final role = await SessionManager.getUserRole();

      if (!mounted) return;

      if (!loggedIn || role?.toLowerCase() != 'professional') {
        setState(() {
          isLoggedIn = false;
        });
        return;
      }

      final name = await SessionManager.getUserName();
      final email = await SessionManager.getUserEmail();
      final phone = await SessionManager.getUserPhone();
      final id = await SessionManager.getUserId();

      if (!mounted) return;

      setState(() {
        isLoggedIn = true;
        professionalId = id;

        professionalName =
        (name == null || name.trim().isEmpty)
            ? 'Professional'
            : name;

        professionalEmail = email ?? '';
        professionalPhone = phone ?? '';
      });
    } catch (e) {
      debugPrint('Session loading error: $e');

      if (!mounted) return;

      setState(() {
        isLoggedIn = false;
      });
    }
  }

  Future<void> _refreshSessionDetails() async {
    try {
      final name = await SessionManager.getUserName();
      final email = await SessionManager.getUserEmail();
      final phone = await SessionManager.getUserPhone();

      if (!mounted) return;

      setState(() {
        professionalName =
        (name == null || name.trim().isEmpty)
            ? 'Professional'
            : name;

        professionalEmail = email ?? '';
        professionalPhone = phone ?? '';
      });
    } catch (e) {
      debugPrint('Session refresh error: $e');
    }
  }

  void _goToLogin() {
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginPage(),
      ),
          (route) => false,
    );
  }

  // --------------------------------------------------
  // REQUEST COUNT
  // --------------------------------------------------

  Future<void> fetchPendingRequestCount() async {
    if (!mounted) return;

    try {
      final id = professionalId ?? await SessionManager.getUserId();

      if (id == null) {
        if (!mounted) return;

        setState(() {
          pendingRequestsCount = 0;
        });
        return;
      }

      setState(() {
        isLoadingRequestCount = true;
      });

      final uri = Uri.parse(requestsUrl).replace(
        queryParameters: {
          'professional_id': id.toString(),
        },
      );

      final response = await http.get(
        uri,
        headers: const {
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned HTTP ${response.statusCode}',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      List<dynamic> requests = [];

      if (decoded is List) {
        requests = decoded;
      } else if (decoded is Map) {
        if (decoded['success'] == false) {
          throw Exception(
            decoded['message']?.toString() ??
                'Unable to load requests.',
          );
        }

        if (decoded['data'] is List) {
          requests = decoded['data'] as List;
        } else if (decoded['bookings'] is List) {
          requests = decoded['bookings'] as List;
        }
      }

      final count = requests.where((request) {
        if (request is! Map) return false;

        return request['booking_status']
            ?.toString()
            .toLowerCase() ==
            'pending';
      }).length;

      if (!mounted) return;

      setState(() {
        pendingRequestsCount = count;
        isLoadingRequestCount = false;
      });
    } catch (e) {
      debugPrint('Pending request count error: $e');

      if (!mounted) return;

      setState(() {
        isLoadingRequestCount = false;
      });
    }
  }

  // --------------------------------------------------
  // BOOKING SUMMARY AND ONGOING PROJECT COUNT
  // --------------------------------------------------

  Future<void> fetchBookingSummary() async {
    if (!mounted) return;

    setState(() {
      isLoadingBookingStats = true;
      isLoadingOngoingProjects = true;
    });

    try {
      final response = await http.get(
        Uri.parse('$bookingsUrl?action=summary'),
        headers: const {
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned HTTP ${response.statusCode}',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      if (decoded is! Map || decoded['success'] == false) {
        throw Exception(
          decoded is Map
              ? decoded['message']?.toString() ??
              'Unable to load booking summary.'
              : 'Invalid booking summary response.',
        );
      }

      final summary = decoded['summary'];

      if (summary is! Map) {
        throw Exception('Booking summary is missing.');
      }

      final ongoingCount =
          int.tryParse(summary['in_progress']?.toString() ?? '0') ?? 0;

      final completedCount = int.tryParse(
        (summary['completed'] ??
            summary['completed_jobs'] ??
            summary['completed_count'] ??
            '0')
            .toString(),
      ) ??
          0;

      if (!mounted) return;

      setState(() {
        ongoingProjectsCount = ongoingCount;
        completedJobsCount = completedCount;

        isLoadingBookingStats = false;
        isLoadingOngoingProjects = false;
      });
    } catch (e) {
      debugPrint('Booking summary error: $e');

      if (!mounted) return;

      setState(() {
        isLoadingBookingStats = false;
        isLoadingOngoingProjects = false;
      });
    }
  }

  Future<void> fetchOngoingJobsCount() async {
    try {
      final id = professionalId ?? await SessionManager.getUserId();
      if (id == null) return;

      final response = await http.post(
        Uri.parse(professionalBookingActionsUrl),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'action': 'list_ongoing',
          'professional_id': id,
        }),
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned HTTP ${response.statusCode}',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      if (decoded is! Map || decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['message']?.toString() ??
              'Unable to load ongoing jobs.'
              : 'Invalid ongoing jobs response.',
        );
      }

      final rawBookings = decoded['bookings'];
      final count = rawBookings is List ? rawBookings.length : 0;

      if (!mounted) return;

      setState(() {
        ongoingJobsCount = count;
      });
    } catch (e) {
      debugPrint('Ongoing jobs count error: $e');
    }
  }

  Future<void> fetchOngoingProjectsCount() async {
    await fetchBookingSummary();
    await fetchOngoingJobsCount();
  }

  // --------------------------------------------------
  // OPEN ONGOING JOBS
  // --------------------------------------------------

  Future<void> _openOngoingJobs() async {
    if (!mounted) return;

    setState(() {
      selectedPage = 'ongoing_projects';
    });

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const OngoingJobs(),
      ),
    );

    if (!mounted) return;

    setState(() {
      selectedPage = 'home';
    });

    await Future.wait([
      fetchOngoingJobsCount(),
      fetchBookingSummary(),
    ]);
  }

  // --------------------------------------------------
  // OPEN MY JOBS
  // --------------------------------------------------

  Future<void> _openMyJobs() async {
    if (!mounted) return;

    setState(() {
      selectedPage = 'my_jobs';
    });

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MyJobs(),
      ),
    );

    if (!mounted) return;

    setState(() {
      selectedPage = 'home';
    });

    await Future.wait([
      fetchBookingSummary(),
      fetchOngoingJobsCount(),
    ]);
  }

  // --------------------------------------------------
  // OPEN DELETE ACCOUNT
  // --------------------------------------------------

  Future<void> _openDeleteAccount() async {
    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const DeleteAccountPage(),
      ),
    );

    if (!mounted) return;

    final loggedIn = await SessionManager.isLoggedIn();

    if (!mounted) return;

    if (!loggedIn) {
      _goToLogin();
    }
  }

  // --------------------------------------------------
  // PROFESSIONAL PROFILE
  // --------------------------------------------------

  Future<void> _openProfessionalProfile() async {
    if (!mounted) return;

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const ProfessionalProfile(),
      ),
    );

    if (!mounted) return;

    await _refreshSessionDetails();

    if (!mounted) return;

    if (result == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // --------------------------------------------------
  // SERVICES
  // --------------------------------------------------

  Future<void> fetchServices() async {
    if (!mounted) return;

    setState(() {
      isLoadingServices = true;
      servicesError = '';
    });

    try {
      final response = await http.get(
        Uri.parse(servicesUrl),
        headers: const {
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned HTTP ${response.statusCode}',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      List<dynamic> result = [];

      if (decoded is List) {
        result = decoded;
      } else if (decoded is Map) {
        if (decoded['success'] == false) {
          throw Exception(
            decoded['message']?.toString() ??
                'Unable to retrieve services.',
          );
        }

        if (decoded['services'] is List) {
          result = decoded['services'] as List;
        } else if (decoded['data'] is List) {
          result = decoded['data'] as List;
        }
      }

      final loadedServices = result
          .where(
            (item) =>
        item is Map &&
            item['name'] != null &&
            item['name'].toString().trim().isNotEmpty,
      )
          .map<Map<String, dynamic>>(
            (item) => {
          'id': item['id'],
          'name': item['name'].toString().trim(),
        },
      )
          .toList();

      if (!mounted) return;

      setState(() {
        services = loadedServices;
        isLoadingServices = false;
        servicesError = '';
        carouselIndex = 0;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_carouselController.hasClients ||
            services.isEmpty) {
          return;
        }

        _carouselController.jumpToPage(0);
      });

      _startCarousel();
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        isLoadingServices = false;
        servicesError = 'The server took too long to respond.';
      });
    } catch (e) {
      debugPrint('Fetch services error: $e');

      if (!mounted) return;

      setState(() {
        isLoadingServices = false;
        servicesError =
        'Unable to load services. Please try again.';
      });
    }
  }

  // --------------------------------------------------
  // AUTOMATIC SERVICES CAROUSEL
  // --------------------------------------------------

  void _startCarousel() {
    _carouselTimer?.cancel();

    if (services.length < 2) return;

    _carouselTimer = Timer.periodic(
      const Duration(seconds: 4),
          (_) {
        if (!mounted ||
            !_carouselController.hasClients ||
            services.length < 2) {
          return;
        }

        final nextIndex = (carouselIndex + 1) % services.length;

        _carouselController.animateToPage(
          nextIndex,
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeInOut,
        );
      },
    );
  }

  // --------------------------------------------------
  // PAGE NAVIGATION
  // --------------------------------------------------

  void changePage(String page) {
    if (!mounted) return;

    if (page == 'profile') {
      _openProfessionalProfile();
      return;
    }

    if (page == 'ongoing_projects') {
      _openOngoingJobs();
      return;
    }

    if (page == 'my_jobs' || page == 'completed_jobs') {
      _openMyJobs();
      return;
    }

    if (page == 'delete_account') {
      _openDeleteAccount();
      return;
    }

    setState(() {
      selectedPage = page;
    });

    if (page == 'requests') {
      fetchPendingRequestCount();
    }
  }

  void _selectDrawerPage(String page) {
    if (!mounted) return;

    Navigator.of(context).pop();

    if (page == 'profile') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openProfessionalProfile();
      });
      return;
    }

    if (page == 'ongoing_projects') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openOngoingJobs();
      });
      return;
    }

    if (page == 'my_jobs' || page == 'completed_jobs') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openMyJobs();
      });
      return;
    }

    if (page == 'delete_account') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openDeleteAccount();
      });
      return;
    }

    setState(() {
      selectedPage = page;
    });

    if (page == 'requests') {
      fetchPendingRequestCount();
    }
  }

  // --------------------------------------------------
  // LOGOUT
  // --------------------------------------------------

  Future<void> logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text('Logout'),
        content: const Text(
          'Are you sure you want to log out of your professional account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: fundyBlack),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: fundyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await SessionManager.logout();

      if (!mounted) return;

      _goToLogin();
    }
  }

  // --------------------------------------------------
  // DISPOSE
  // --------------------------------------------------

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _carouselController.dispose();
    super.dispose();
  }

  // --------------------------------------------------
  // MAIN SCAFFOLD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyGrey,
      drawer: _buildDrawer(),
      appBar: _buildAppBar(),
      body: _buildSelectedPage(),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  // --------------------------------------------------
  // APP BAR
  // --------------------------------------------------

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: fundyBlack,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.white,
      titleSpacing: 12,
      centerTitle: false,
      iconTheme: const IconThemeData(color: fundyBlack),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: fundyGrey,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Image.asset(
              'assets/logo.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.handyman_rounded,
                color: fundyRed,
                size: 25,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'FundyList',
            style: TextStyle(
              color: fundyBlack,
              fontWeight: FontWeight.w900,
              fontSize: 19,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => changePage('notifications'),
          icon: const Icon(
            Icons.notifications_active_rounded,
            color: fundyRed,
            size: 27,
          ),
        ),
        const SizedBox(width: 5),
      ],
    );
  }

  // --------------------------------------------------
  // COMPACT SIDE DRAWER
  // --------------------------------------------------

  Widget _buildDrawer() {
    return Drawer(
      width: MediaQuery.of(context).size.width * 0.79,
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            // Drawer header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 17, 18, 17),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [fundyRed, fundyDarkRed],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 49,
                        height: 49,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Image.asset(
                          'assets/logo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.handyman_rounded,
                            color: fundyRed,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(width: 11),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FUNDYLIST',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Professional workspace',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  Text(
                    professionalName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  if (professionalEmail.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      professionalEmail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 9),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'PROFESSIONAL ACCOUNT',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Menu items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                children: [
                  _drawerItem(
                    title: 'Dashboard',
                    icon: Icons.dashboard_outlined,
                    page: 'home',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    child: Divider(
                      color: Colors.grey.shade200,
                      height: 1,
                    ),
                  ),
                  ...drawerItems.map((item) {
                    return _drawerItem(
                      title: item['title'] as String,
                      icon: item['icon'] as IconData,
                      page: item['page'] as String,
                    );
                  }),
                ],
              ),
            ),

            // Logout
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Colors.grey.shade200),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
              child: _drawerItem(
                title: 'Logout',
                icon: Icons.logout_rounded,
                page: 'logout',
                isLogout: true,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // DRAWER ITEM
  // --------------------------------------------------

  Widget _drawerItem({
    required String title,
    required IconData icon,
    required String page,
    bool isLogout = false,
  }) {
    final selected = selectedPage == page;

    final int badgeCount = page == 'requests'
        ? pendingRequestsCount
        : page == 'ongoing_projects'
        ? ongoingJobsCount
        : (page == 'my_jobs' || page == 'completed_jobs')
        ? completedJobsCount
        : 0;

    final showBadge = badgeCount > 0;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: isLogout
            ? const Color(0xFFFFF1F1)
            : selected
            ? const Color(0xFFFFEEEE)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          if (isLogout) {
            Navigator.of(context).pop();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) logout();
            });
          } else {
            _selectDrawerPage(page);
          }
        },
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: fundyRed,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isLogout
                          ? fundyDarkRed
                          : selected
                          ? fundyDarkRed
                          : fundyBlack,
                      fontSize: 13,
                      fontWeight: isLogout || selected
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
                if (showBadge)
                  Container(
                    constraints: const BoxConstraints(
                      minWidth: 21,
                      minHeight: 21,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fundyRed,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                if (selected && !isLogout) ...[
                  if (showBadge) const SizedBox(width: 7),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: fundyRed,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // RED BOTTOM NAVIGATION
  // --------------------------------------------------

  Widget _buildBottomNavigation() {
    return Container(
      decoration: const BoxDecoration(
        color: fundyRed,
        boxShadow: [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 15,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: List.generate(bottomItems.length, (index) {
              final item = bottomItems[index];
              final page = item['page'] as String;
              final selected = selectedPage == page;

              return Expanded(
                child: InkWell(
                  onTap: () => changePage(page),
                  splashColor: Colors.white24,
                  highlightColor: Colors.white10,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 2,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: selected ? 43 : 35,
                          height: selected ? 34 : 30,
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Center(
                                child: Icon(
                                  selected
                                      ? item['activeIcon'] as IconData
                                      : item['icon'] as IconData,
                                  color: selected
                                      ? fundyRed
                                      : Colors.white,
                                  size: selected ? 23 : 21,
                                ),
                              ),
                              if (page == 'ongoing_projects' &&
                                  ongoingJobsCount > 0)
                                _bottomBadge(ongoingJobsCount),
                              if (page == 'my_jobs' &&
                                  completedJobsCount > 0)
                                _bottomBadge(completedJobsCount),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item['title'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: selected
                                ? FontWeight.w900
                                : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _bottomBadge(int count) {
    return Positioned(
      right: -8,
      top: -6,
      child: Container(
        constraints: const BoxConstraints(
          minWidth: 16,
          minHeight: 16,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fundyDarkRed,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white,
            width: 1.4,
          ),
        ),
        child: Text(
          count > 99 ? '99+' : '$count',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 8,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // PAGE SWITCHING
  // --------------------------------------------------

  Widget _buildSelectedPage() {
    switch (selectedPage) {
      case 'services':
        return const MyServicesPage();

      case 'requests':
        return const ProfessionalRequestsPage();

      case 'ongoing_projects':
        return _buildOngoingProjectsPage();

      case 'completed_jobs':
        return _buildCompletedJobsPage();

      case 'payments':
        return _buildPaymentsPage();

      case 'notifications':
        return _buildPlaceholderPage(
          title: 'Notifications',
          subtitle: 'Stay updated on your account and activities.',
          icon: Icons.notifications_none,
        );

      case 'settings':
        return _buildPlaceholderPage(
          title: 'Settings',
          subtitle: 'Manage your account preferences.',
          icon: Icons.settings_outlined,
        );

      case 'reports':
        return _buildPlaceholderPage(
          title: 'Reports',
          subtitle: 'Monitor your service activity and performance.',
          icon: Icons.bar_chart_outlined,
        );

      default:
        return _buildHomePage();
    }
  }

  // --------------------------------------------------
  // HOME PAGE
  // --------------------------------------------------

  Widget _buildHomePage() {
    return RefreshIndicator(
      color: fundyRed,
      onRefresh: () async {
        await Future.wait([
          fetchServices(),
          fetchPendingRequestCount(),
          fetchBookingSummary(),
          fetchOngoingJobsCount(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 25),
        children: [
          _buildWelcomeHeader(),
          const SizedBox(height: 22),
          _buildQuickStats(),
          const SizedBox(height: 25),
          _sectionHeading(
            'Explore Services',
            'Available service categories',
            action: TextButton(
              onPressed: () => changePage('services'),
              child: const Text(
                'View all',
                style: TextStyle(
                  color: fundyRed,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildServicesCarousel(),
          const SizedBox(height: 25),
          _buildDashboardShortcuts(),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // WELCOME HEADER
  // --------------------------------------------------

  Widget _buildWelcomeHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [fundyRed, fundyDarkRed],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: fundyRed.withOpacity(0.18),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'WELCOME BACK,',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  professionalName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Grow your business with FundyList.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 17),
                InkWell(
                  onTap: _openProfessionalProfile,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Manage your account',
                          style: TextStyle(
                            color: fundyRed,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: fundyRed,
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 75,
            height: 75,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.17),
              borderRadius: BorderRadius.circular(22),
            ),
            padding: const EdgeInsets.all(12),
            child: Image.asset(
              'assets/logo.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.engineering_rounded,
                color: Colors.white,
                size: 48,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // QUICK STATS
  // --------------------------------------------------

  Widget _buildQuickStats() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          SizedBox(
            width: 112,
            child: _statCard(
              title: 'Requests',
              value: '$pendingRequestsCount',
              icon: Icons.assignment_outlined,
              color: const Color(0xFFE3F2FD),
              iconColor: Colors.blue,
              page: 'requests',
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 112,
            child: _statCard(
              title: 'Ongoing',
              value: isLoadingOngoingProjects
                  ? '...'
                  : '$ongoingJobsCount',
              icon: Icons.engineering_outlined,
              color: const Color(0xFFFFF3E0),
              iconColor: Colors.deepOrange,
              page: 'ongoing_projects',
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 112,
            child: _statCard(
              title: 'My Jobs',
              value: isLoadingBookingStats
                  ? '...'
                  : '$completedJobsCount',
              icon: Icons.task_alt_rounded,
              color: const Color(0xFFE8F5E9),
              iconColor: const Color(0xFF218653),
              page: 'my_jobs',
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 112,
            child: _statCard(
              title: 'Reports',
              value: '--',
              icon: Icons.bar_chart,
              color: const Color(0xFFFFEBEE),
              iconColor: fundyRed,
              page: 'reports',
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color iconColor,
    required String page,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () => changePage(page),
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: 15,
          horizontal: 9,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFF0F0F0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.025),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 21,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: fundyBlack,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SECTION HEADING
  // --------------------------------------------------

  Widget _sectionHeading(
      String title,
      String subtitle, {
        Widget? action,
      }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: fundyBlack,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        if (action != null) action,
      ],
    );
  }

  // --------------------------------------------------
  // SERVICES CAROUSEL
  // --------------------------------------------------

  Widget _buildServicesCarousel() {
    if (isLoadingServices) {
      return const SizedBox(
        height: 205,
        child: Center(
          child: CircularProgressIndicator(color: fundyRed),
        ),
      );
    }

    if (servicesError.isNotEmpty) {
      return _errorCard();
    }

    if (services.isEmpty) {
      return Container(
        height: 160,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.home_repair_service_outlined,
              size: 38,
              color: Colors.grey,
            ),
            SizedBox(height: 8),
            Text(
              'No services available yet.',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 205,
          child: PageView.builder(
            controller: _carouselController,
            itemCount: services.length,
            onPageChanged: (index) {
              if (!mounted) return;

              setState(() {
                carouselIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final service = services[index];
              final color = cardColors[index % cardColors.length];
              final icon = serviceIcons[index % serviceIcons.length];

              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Material(
                  color: color,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => changePage('services'),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Stack(
                        children: [
                          Positioned(
                            right: -5,
                            bottom: -15,
                            child: Icon(
                              icon,
                              size: 115,
                              color: fundyBlack.withOpacity(0.07),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.max,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.85),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  icon,
                                  color: fundyRed,
                                  size: 27,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                service['name']?.toString() ?? 'Service',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  height: 1.15,
                                  fontWeight: FontWeight.bold,
                                  color: fundyBlack,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Explore this service category',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.black54,
                                  fontSize: 10,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'View service',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: fundyRed,
                                    ),
                                  ),
                                  SizedBox(width: 5),
                                  Icon(
                                    Icons.arrow_forward,
                                    color: fundyRed,
                                    size: 15,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            services.length,
                (index) {
              final active = carouselIndex == index;

              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: active ? fundyRed : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // DASHBOARD SHORTCUTS
  // --------------------------------------------------

  Widget _buildDashboardShortcuts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'Manage your work',
          'Quick access to your professional account',
        ),
        const SizedBox(height: 13),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.7,
          children: [
            _shortcutCard(
              'My Services',
              Icons.home_repair_service,
              const Color(0xFFFFEBEE),
              'services',
            ),
            _shortcutCard(
              'Requests ($pendingRequestsCount)',
              Icons.assignment,
              const Color(0xFFE3F2FD),
              'requests',
            ),
            _shortcutCard(
              'Ongoing Jobs ($ongoingJobsCount)',
              Icons.engineering_outlined,
              const Color(0xFFFFF3E0),
              'ongoing_projects',
            ),
            _shortcutCard(
              'My Jobs ($completedJobsCount)',
              Icons.task_alt_rounded,
              const Color(0xFFE8F5E9),
              'my_jobs',
            ),
            _shortcutCard(
              'Payments',
              Icons.payments_outlined,
              const Color(0xFFE3F2FD),
              'payments',
            ),
            _shortcutCard(
              'Reports',
              Icons.bar_chart,
              const Color(0xFFFFF3E0),
              'reports',
            ),
          ],
        ),
      ],
    );
  }

  Widget _shortcutCard(
      String title,
      IconData icon,
      Color color,
      String page,
      ) {
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () => changePage(page),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: fundyRed),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              size: 13,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // ONGOING PROJECTS PAGE
  // --------------------------------------------------

  Widget _buildOngoingProjectsPage() {
    return RefreshIndicator(
      color: fundyRed,
      onRefresh: fetchOngoingProjectsCount,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Ongoing Projects',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: fundyBlack,
                  ),
                ),
              ),
              _countBubble(ongoingProjectsCount),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Manage confirmed bookings and jobs currently in progress.',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 25),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.engineering_outlined,
                  color: fundyRed,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  isLoadingOngoingProjects
                      ? '...'
                      : '$ongoingProjectsCount',
                  style: const TextStyle(
                    color: fundyRed,
                    fontWeight: FontWeight.bold,
                    fontSize: 32,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Ongoing projects',
                  style: TextStyle(
                    color: fundyBlack,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'View confirmed bookings, start work, and complete your jobs.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _openOngoingJobs,
                    icon: const Icon(Icons.work_outline_rounded),
                    label: const Text('Open Ongoing Jobs'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: fundyRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openMyJobs,
                    icon: const Icon(Icons.task_alt_rounded),
                    label: const Text('View My Jobs'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: fundyDarkRed,
                      side: BorderSide(
                        color: fundyRed.withOpacity(0.35),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (ongoingProjectsCount == 0 &&
              !isLoadingOngoingProjects)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.task_alt,
                    size: 40,
                    color: Colors.green,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'No ongoing projects',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Your confirmed and in-progress bookings will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _countBubble(
      int count, {
        Color color = fundyRed,
      }) {
    return Container(
      constraints: const BoxConstraints(
        minWidth: 42,
        minHeight: 38,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 8,
      ),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, color.withOpacity(0.82)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.20),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  // --------------------------------------------------
  // COMPLETED JOBS SUMMARY PAGE
  // --------------------------------------------------

  Widget _buildCompletedJobsPage() {
    return RefreshIndicator(
      color: fundyRed,
      onRefresh: fetchBookingSummary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Completed Jobs',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: fundyBlack,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              _countBubble(
                completedJobsCount,
                color: const Color(0xFF218653),
              ),
            ],
          ),
          const SizedBox(height: 7),
          const Text(
            'A record of the work you have successfully completed.',
            style: TextStyle(
              color: Color(0xFF777777),
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: const Color(0xFFE8F1EB),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.035),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5EC),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.task_alt_rounded,
                    color: Color(0xFF218653),
                    size: 34,
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  isLoadingBookingStats
                      ? '...'
                      : '$completedJobsCount',
                  style: const TextStyle(
                    color: Color(0xFF218653),
                    fontWeight: FontWeight.w900,
                    fontSize: 35,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Completed jobs',
                  style: TextStyle(
                    color: fundyBlack,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Jobs marked as completed are counted here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _openMyJobs,
                    icon: const Icon(Icons.list_alt_rounded),
                    label: const Text('Open My Jobs'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: fundyRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (completedJobsCount == 0 && !isLoadingBookingStats)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 25,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFFEEEEEE),
                ),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.inbox_rounded,
                    size: 38,
                    color: Color(0xFF9E9E9E),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'No completed jobs yet',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: fundyBlack,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'When you finish a project and mark it completed, it will appear in this section.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => changePage('ongoing_projects'),
            icon: const Icon(Icons.engineering_outlined),
            label: const Text('View Ongoing Projects'),
            style: OutlinedButton.styleFrom(
              foregroundColor: fundyDarkRed,
              side: BorderSide(
                color: fundyRed.withOpacity(0.35),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // PAYMENTS PAGE
  // --------------------------------------------------

  Widget _buildPaymentsPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Payments',
          style: TextStyle(
            color: fundyBlack,
            fontSize: 23,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'View your earnings and payment activity.',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: fundyRed,
                size: 55,
              ),
              SizedBox(height: 15),
              Text(
                'Your payments',
                style: TextStyle(
                  color: fundyBlack,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Your payment history and earnings will appear here once the payment service is connected.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              SizedBox(height: 15),
              Chip(
                avatar: Icon(
                  Icons.info_outline,
                  color: fundyRed,
                  size: 17,
                ),
                label: Text(
                  'Payment records not connected',
                  style: TextStyle(
                    color: fundyDarkRed,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                backgroundColor: Color(0xFFFFEEEE),
                side: BorderSide.none,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // ERROR CARD
  // --------------------------------------------------

  Widget _errorCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline,
            color: fundyRed,
            size: 38,
          ),
          const SizedBox(height: 10),
          Text(
            servicesError,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: fetchServices,
            style: ElevatedButton.styleFrom(
              backgroundColor: fundyRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // PLACEHOLDER PAGES
  // --------------------------------------------------

  Widget _buildPlaceholderPage({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 105,
              height: 105,
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBEE),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Icon(
                icon,
                size: 55,
                color: fundyRed,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: fundyBlack,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Coming soon',
                style: TextStyle(
                  color: fundyRed,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
