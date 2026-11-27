import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:fundylist/bookings/bookingIndex.dart' as booking;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../loginScreen.dart';
import '../servicePage.dart';
import '../sessionmanager.dart';
import 'clientRequest.dart' as requests;
import 'clientsProfile.dart';
import 'ongoingClients.dart' as ongoing;
import 'jobHistory.dart' as history;
import 'deleteAccount.dart';

// --------------------------------------------------
// FUN DYLIST THEME
// --------------------------------------------------

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);
const Color fundyBackground = Color(0xFFFAFAFA);

class ClientDashboard extends StatefulWidget {
  const ClientDashboard({super.key});

  @override
  State<ClientDashboard> createState() => _ClientDashboardState();
}

class _ClientDashboardState extends State<ClientDashboard> {
  // --------------------------------------------------
  // API URLS
  // --------------------------------------------------

  static const String servicesUrl =
      'https://appscalesolutions.co.ke/fundylist/getServices.php';

  static const String requestsUrl =
      'https://hirabe.com/fundylist/getClientRequests.php';

  static const String ongoingProjectsUrl =
      'https://hirabe.com/fundylist/clientOngoingProjects.php';

  // --------------------------------------------------
  // CONTROLLERS
  // --------------------------------------------------

  final TextEditingController searchController = TextEditingController();
  final PageController carouselController = PageController();

  Timer? carouselTimer;

  // --------------------------------------------------
  // NAVIGATION INDEXES
  // --------------------------------------------------

  // 0 Profile
  // 1 Services
  // 2 Bookings
  // 3 Requests
  // 4 Ongoing Projects
  // 5 Notifications
  // 6 Job History
  // 7 Payments
  // 8 Reports
  // 9 Settings
  // 10 Delete Account
  // 11 Logout

  int selectedIndex = 1;
  int carouselIndex = 0;

  // --------------------------------------------------
  // COUNTS
  // --------------------------------------------------

  int bookingsCount = 0;
  int requestsCount = 0;
  int ongoingProjectsCount = 0;
  int notificationsCount = 0;

  // --------------------------------------------------
  // LOADING STATES
  // --------------------------------------------------

  bool isLoading = true;
  bool isSessionLoading = true;
  bool isLocationLoading = true;

  bool isLoadingRequestsCount = false;
  bool isLoadingProjectsCount = false;

  // --------------------------------------------------
  // USER DETAILS
  // --------------------------------------------------

  String currentLocation = 'Getting location...';
  String? locationError;
  String? errorMessage;

  String clientName = 'Client';
  String clientEmail = '';
  String clientPhone = '';

  int? loggedInClientId;

  // --------------------------------------------------
  // SERVICES
  // --------------------------------------------------

  List<Map<String, dynamic>> services = [];
  List<Map<String, dynamic>> filteredServices = [];

  // --------------------------------------------------
  // CARD COLORS
  // --------------------------------------------------

  final List<Color> cardColors = const [
    Color(0xFFFFE4E5),
    Color(0xFFE4ECFF),
    Color(0xFFFFF0D9),
    Color(0xFFE2F5EA),
    Color(0xFFF0E5FF),
    Color(0xFFFFEBD9),
  ];

  final List<IconData> serviceIcons = const [
    Icons.handyman_rounded,
    Icons.plumbing_rounded,
    Icons.electrical_services_rounded,
    Icons.cleaning_services_rounded,
    Icons.format_paint_rounded,
    Icons.build_circle_rounded,
    Icons.home_repair_service_rounded,
    Icons.local_shipping_rounded,
  ];

  // --------------------------------------------------
  // NAVIGATION ITEMS
  // --------------------------------------------------

  final List<_NavigationItem> navigationItems = const [
    _NavigationItem(
      label: 'My Profile',
      icon: Icons.person_outline_rounded,
    ),
    _NavigationItem(
      label: 'Services',
      icon: Icons.grid_view_rounded,
    ),
    _NavigationItem(
      label: 'Bookings',
      icon: Icons.calendar_month_outlined,
    ),
    _NavigationItem(
      label: 'Requests',
      icon: Icons.assignment_outlined,
    ),
    _NavigationItem(
      label: 'Ongoing Projects',
      icon: Icons.engineering_rounded,
    ),
    _NavigationItem(
      label: 'Notifications',
      icon: Icons.notifications_none_rounded,
    ),
    _NavigationItem(
      label: 'Job History',
      icon: Icons.history_rounded,
    ),
    _NavigationItem(
      label: 'Payments',
      icon: Icons.payments_outlined,
    ),
    _NavigationItem(
      label: 'Reports',
      icon: Icons.analytics_outlined,
    ),
    _NavigationItem(
      label: 'Settings',
      icon: Icons.settings_outlined,
    ),
    _NavigationItem(
      label: 'Delete Account',
      icon: Icons.delete_outline_rounded,
    ),
    _NavigationItem(
      label: 'Logout',
      icon: Icons.logout_rounded,
    ),
  ];

  // --------------------------------------------------
  // INITIALIZATION
  // --------------------------------------------------

  @override
  void initState() {
    super.initState();

    searchController.addListener(filterServices);

    loadSession();
    fetchServices();
    getCurrentLocation();
    startCarousel();
  }

  @override
  void dispose() {
    carouselTimer?.cancel();

    searchController.removeListener(filterServices);
    searchController.dispose();

    carouselController.dispose();

    super.dispose();
  }

  // --------------------------------------------------
  // SESSION
  // --------------------------------------------------

  Future<void> loadSession() async {
    try {
      final loggedIn = await SessionManager.isLoggedIn();

      if (!mounted) return;

      if (!loggedIn) {
        setState(() {
          isSessionLoading = false;
        });

        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => LoginPage(),
          ),
              (route) => false,
        );

        return;
      }

      final rawId = await SessionManager.getUserId();

      final id = int.tryParse(rawId.toString());

      final name = await SessionManager.getUserName();
      final email = await SessionManager.getUserEmail();
      final phone = await SessionManager.getUserPhone();

      if (!mounted) return;

      setState(() {
        loggedInClientId = id;

        clientName = name?.trim().isNotEmpty == true
            ? name!.trim()
            : 'Client';

        clientEmail = email ?? '';
        clientPhone = phone ?? '';

        isSessionLoading = false;
      });

      await refreshDashboardCounts();
    } catch (e) {
      debugPrint('Session loading error: $e');

      if (!mounted) return;

      setState(() {
        isSessionLoading = false;
      });
    }
  }

  // --------------------------------------------------
  // HELPER: CHECK API SUCCESS
  // --------------------------------------------------

  bool isApiSuccess(dynamic decoded) {
    if (decoded is! Map) return false;

    final value = decoded['success'];

    return value == true ||
        value == 1 ||
        value == '1' ||
        value == 'true';
  }

  // --------------------------------------------------
  // HELPER: GET CLIENT ID
  // --------------------------------------------------

  Future<int?> getClientId() async {
    int? id = loggedInClientId;

    if (id == null || id <= 0) {
      final rawId = await SessionManager.getUserId();
      id = int.tryParse(rawId.toString());
    }

    if (id == null || id <= 0) {
      return null;
    }

    return id;
  }

  // --------------------------------------------------
  // REQUESTS COUNT
  // --------------------------------------------------

  Future<void> fetchRequestsCount() async {
    if (isLoadingRequestsCount) return;

    isLoadingRequestsCount = true;

    try {
      final clientId = await getClientId();

      if (clientId == null) {
        if (mounted) {
          setState(() {
            requestsCount = 0;
            notificationsCount = 0;
          });
        }

        return;
      }

      final uri = Uri.parse(requestsUrl).replace(
        queryParameters: {
          'client_id': clientId.toString(),
        },
      );

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned ${response.statusCode}',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      List<dynamic> requestList = [];

      if (decoded is List) {
        requestList = decoded;
      } else if (decoded is Map) {
        if (decoded.containsKey('success') &&
            !isApiSuccess(decoded)) {
          throw Exception(
            decoded['message']?.toString() ??
                'Unable to retrieve requests.',
          );
        }

        final dynamic data = decoded['data'] ??
            decoded['requests'] ??
            decoded['bookings'] ??
            [];

        if (data is List) {
          requestList = data;
        }
      }

      final pendingCount = requestList.where((item) {
        if (item is! Map) return false;

        final status = (
            item['booking_status'] ??
                item['status'] ??
                ''
        ).toString().trim().toLowerCase();

        return status == 'pending';
      }).length;

      if (!mounted) return;

      setState(() {
        requestsCount = pendingCount;
        notificationsCount = pendingCount;
      });
    } catch (e) {
      debugPrint('Request count error: $e');
    } finally {
      isLoadingRequestsCount = false;
    }
  }

  // --------------------------------------------------
  // ONGOING PROJECTS COUNT
  // --------------------------------------------------

  Future<void> fetchOngoingProjectsCount() async {
    if (isLoadingProjectsCount) return;

    isLoadingProjectsCount = true;

    try {
      final clientId = await getClientId();

      if (clientId == null) {
        if (mounted) {
          setState(() {
            ongoingProjectsCount = 0;
          });
        }

        return;
      }

      final response = await http.post(
        Uri.parse(ongoingProjectsUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'action': 'list_ongoing',
          'client_id': clientId,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned ${response.statusCode}',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        throw Exception('Invalid server response.');
      }

      if (!isApiSuccess(decoded)) {
        throw Exception(
          decoded['message']?.toString() ??
              'Unable to load ongoing projects.',
        );
      }

      final dynamic responseData = decoded['projects'] ??
          decoded['data'] ??
          decoded['bookings'] ??
          [];

      final List<dynamic> projects =
      responseData is List ? responseData : [];

      final count = projects.where((item) {
        if (item is! Map) return false;

        final status = (
            item['booking_status'] ??
                item['status'] ??
                ''
        ).toString().trim().toLowerCase();

        return status == 'pending' ||
            status == 'accepted' ||
            status == 'confirmed' ||
            status == 'in_progress';
      }).length;

      if (!mounted) return;

      setState(() {
        ongoingProjectsCount = count;
      });
    } catch (e) {
      debugPrint('Ongoing projects count error: $e');
    } finally {
      isLoadingProjectsCount = false;
    }
  }

  // --------------------------------------------------
  // REFRESH COUNTS
  // --------------------------------------------------

  Future<void> refreshDashboardCounts() async {
    await Future.wait([
      fetchRequestsCount(),
      fetchOngoingProjectsCount(),
    ]);
  }

  // --------------------------------------------------
  // LOCATION
  // --------------------------------------------------

  Future<void> getCurrentLocation() async {
    if (!mounted) return;

    setState(() {
      isLocationLoading = true;
      locationError = null;
      currentLocation = 'Getting location...';
    });

    try {
      final serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw Exception(
          'Location services are disabled. Please enable GPS.',
        );
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw Exception('Location permission was denied.');
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location permission is permanently denied. Enable it in app settings.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );

      String readableLocation = 'Location unavailable';

      try {
        final placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );

        if (placemarks.isNotEmpty) {
          final place = placemarks.first;

          final parts = <String>[
            place.locality ?? '',
            place.subLocality ?? '',
            place.subAdministrativeArea ?? '',
            place.administrativeArea ?? '',
            place.country ?? '',
          ]
              .map((part) => part.trim())
              .where((part) => part.isNotEmpty)
              .toList();

          final uniqueParts = <String>[];

          for (final part in parts) {
            if (!uniqueParts.any(
                  (existing) =>
              existing.toLowerCase() == part.toLowerCase(),
            )) {
              uniqueParts.add(part);
            }
          }

          if (uniqueParts.isNotEmpty) {
            readableLocation = uniqueParts.join(', ');
          }
        }
      } catch (e) {
        debugPrint('Reverse geocoding error: $e');
      }

      if (!mounted) return;

      setState(() {
        currentLocation = readableLocation;
        isLocationLoading = false;

        locationError =
        readableLocation == 'Location unavailable'
            ? 'Your address could not be identified. You can still browse all professionals.'
            : null;
      });
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        currentLocation = 'Location unavailable';
        locationError = 'Location request timed out.';
        isLocationLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        currentLocation = 'Location unavailable';
        locationError = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
        isLocationLoading = false;
      });
    }
  }

  // --------------------------------------------------
  // LOCATION INDICATOR
  // --------------------------------------------------

  Widget buildLocationIndicator() {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        if (locationError != null) {
          getCurrentLocation();
        } else {
          showLocationDetails();
        }
      },
      child: Container(
        constraints: const BoxConstraints(maxWidth: 135),
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: fundyGrey,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_on_rounded,
              color: fundyRed,
              size: 19,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'YOUR LOCATION',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 8,
                      color: Colors.grey,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          isLocationLoading
                              ? 'Locating...'
                              : currentLocation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            color: fundyBlack,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      if (isLocationLoading)
                        const SizedBox(
                          height: 10,
                          width: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: fundyRed,
                          ),
                        )
                      else
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14,
                          color: Colors.grey,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // LOCATION DETAILS
  // --------------------------------------------------

  void showLocationDetails() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    height: 5,
                    width: 45,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Your Current Location',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: fundyBlack,
                  ),
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: fundyGrey,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Colors.white,
                        child: Icon(
                          Icons.location_on_rounded,
                          color: fundyRed,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          currentLocation,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (locationError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    locationError!,
                    style: const TextStyle(
                      color: fundyRed,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(sheetContext);
                      await getCurrentLocation();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: fundyRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    icon: const Icon(Icons.my_location_rounded),
                    label: const Text('UPDATE LOCATION'),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // SERVICE PAGE
  // --------------------------------------------------

  Future<void> openServicePage(
      Map<String, dynamic> service,
      ) async {
    final serviceId = service['id'] ??
        service['service_id'] ??
        service['serviceId'];

    final serviceName =
    (service['name'] ?? '').toString().trim();

    if (serviceId == null || serviceName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Invalid service information. Please try again.',
          ),
        ),
      );
      return;
    }

    if (isLocationLoading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Getting your location...'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final locationForSearch =
    currentLocation == 'Location unavailable' ||
        currentLocation == 'Getting location...'
        ? ''
        : currentLocation;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ServicePage(
          serviceId: serviceId.toString(),
          serviceName: serviceName,
          clientLocation: locationForSearch,
        ),
      ),
    );

    if (!mounted) return;

    await refreshDashboardCounts();
  }

  // --------------------------------------------------
  // FETCH SERVICES
  // --------------------------------------------------

  Future<void> fetchServices() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });
    }

    try {
      final response = await http.get(
        Uri.parse(servicesUrl),
        headers: {
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception(
          'Server error: ${response.statusCode}',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      List<dynamic> serviceList = [];

      if (decoded is List) {
        serviceList = decoded;
      } else if (decoded is Map) {
        if (decoded.containsKey('success') &&
            !isApiSuccess(decoded)) {
          throw Exception(
            decoded['message']?.toString() ??
                'Unable to load services.',
          );
        }

        if (decoded['services'] is List) {
          serviceList = decoded['services'];
        } else if (decoded['data'] is List) {
          serviceList = decoded['data'];
        }
      }

      final loadedServices = serviceList
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
      )
          .where((item) {
        final id = item['id'] ??
            item['service_id'] ??
            item['serviceId'];

        final name = item['name'];

        return id != null &&
            name != null &&
            name.toString().trim().isNotEmpty;
      })
          .toList();

      if (!mounted) return;

      setState(() {
        services = loadedServices;
        filteredServices = List.from(loadedServices);
        carouselIndex = 0;
        isLoading = false;
      });

      if (carouselController.hasClients) {
        carouselController.jumpToPage(0);
      }
    } catch (e) {
      debugPrint('Fetch services error: $e');

      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage =
        'Unable to load services. Please check your connection.';
      });
    }
  }

  // --------------------------------------------------
  // SEARCH
  // --------------------------------------------------

  void filterServices() {
    final query = searchController.text.trim().toLowerCase();

    if (!mounted) return;

    setState(() {
      filteredServices = services.where((service) {
        final name = (service['name'] ?? '')
            .toString()
            .toLowerCase();

        return name.contains(query);
      }).toList();
    });
  }

  // --------------------------------------------------
  // CAROUSEL
  // --------------------------------------------------

  void startCarousel() {
    carouselTimer?.cancel();

    carouselTimer = Timer.periodic(
      const Duration(seconds: 4),
          (timer) {
        if (!mounted ||
            services.length < 2 ||
            !carouselController.hasClients) {
          return;
        }

        final nextPage =
            (carouselIndex + 1) % services.length;

        carouselController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      },
    );
  }

  // --------------------------------------------------
  // NAVIGATION
  // --------------------------------------------------

  Future<void> selectPage(int index) async {
    if (!mounted) return;

    if (index == 11) {
      await logout();
      return;
    }

    if (index == 10) {
      await openDeleteAccount();
      return;
    }

    if (index == 0) {
      setState(() {
        selectedIndex = 0;
      });

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ClientsProfile(),
        ),
      );

      if (!mounted) return;

      setState(() {
        selectedIndex = 1;
      });

      await refreshDashboardCounts();
      return;
    }

    if (index == 1) {
      setState(() {
        selectedIndex = 1;
      });
      return;
    }

    if (index == 2) {
      setState(() {
        selectedIndex = 2;
      });

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => booking.BookingPage(),
        ),
      );

      if (!mounted) return;

      setState(() {
        selectedIndex = 1;
      });

      await refreshDashboardCounts();
      return;
    }

    if (index == 3) {
      setState(() {
        selectedIndex = 3;
      });

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => requests.ClientRequestPage(),
        ),
      );

      if (!mounted) return;

      setState(() {
        selectedIndex = 1;
      });

      await refreshDashboardCounts();
      return;
    }

    if (index == 4) {
      setState(() {
        selectedIndex = 4;
      });

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ongoing.OngoingClients(),
        ),
      );

      if (!mounted) return;

      setState(() {
        selectedIndex = 1;
      });

      await refreshDashboardCounts();
      return;
    }

    if (index == 5) {
      setState(() {
        selectedIndex = 5;
      });
      return;
    }

    if (index == 6) {
      setState(() {
        selectedIndex = 6;
      });

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => history.JobHistory(),
        ),
      );

      if (!mounted) return;

      setState(() {
        selectedIndex = 1;
      });

      await refreshDashboardCounts();
      return;
    }

    if (index == 7 || index == 8 || index == 9) {
      setState(() {
        selectedIndex = index;
      });
    }
  }

  // --------------------------------------------------
  // OPEN DELETE ACCOUNT
  // --------------------------------------------------

  Future<void> openDeleteAccount() async {
    final clientId = loggedInClientId;

    if (clientId == null || clientId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to identify your account. Please log in again.',
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeleteAccountPage(
          userId: clientId.toString(),
        ),
      ),
    );

    if (!mounted) return;

    setState(() {
      selectedIndex = 1;
    });

    await refreshDashboardCounts();
  }

  // --------------------------------------------------
  // LOGOUT
  // --------------------------------------------------

  Future<void> logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Logout',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: fundyBlack,
            ),
          ),
          content: const Text(
            'Are you sure you want to log out of FundyList?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text(
                'CANCEL',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('LOGOUT'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true || !mounted) return;

    await SessionManager.logout();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginPage(),
      ),
          (route) => false,
    );
  }

  // --------------------------------------------------
  // LOGO
  // --------------------------------------------------

  Widget buildLogo() {
    return Image.asset(
      'assets/icon/logo.png',
      height: 42,
      width: 42,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) {
        return Image.asset(
          'assets/logo.png',
          height: 42,
          width: 42,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) {
            return const Icon(
              Icons.handyman_rounded,
              color: fundyRed,
              size: 36,
            );
          },
        );
      },
    );
  }

  // --------------------------------------------------
  // COUNT BADGE
  // --------------------------------------------------

  Widget buildCountBadge({
    required Widget child,
    required int count,
    double right = -8,
    double top = -7,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (count > 0)
          Positioned(
            right: right,
            top: top,
            child: Container(
              constraints: const BoxConstraints(
                minWidth: 18,
                minHeight: 18,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: fundyRed,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white,
                  width: 1.5,
                ),
              ),
              child: Text(
                count > 99 ? '99+' : count.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // --------------------------------------------------
  // NAVIGATION COUNTS
  // --------------------------------------------------

  int countForIndex(int index) {
    switch (index) {
      case 2:
        return bookingsCount;
      case 3:
        return requestsCount;
      case 4:
        return ongoingProjectsCount;
      case 5:
        return notificationsCount;
      default:
        return 0;
    }
  }

  // --------------------------------------------------
  // DRAWER
  // --------------------------------------------------

  Widget buildDrawer() {
    return Drawer(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                20,
                22,
                20,
                22,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    fundyRed,
                    fundyDarkRed,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: buildLogo(),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    clientName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (clientEmail.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      clientEmail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  const Text(
                    'FundyList Client Account',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                children: [
                  for (int index = 0;
                  index < navigationItems.length;
                  index++)
                    _buildDrawerItem(index),
                ],
              ),
            ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.fromLTRB(
                15,
                13,
                15,
                15,
              ),
              child: Text(
                'FundyList — Find the right professional for every job.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem(int index) {
    final item = navigationItems[index];
    final selected = selectedIndex == index;
    final count = countForIndex(index);
    final isDanger = index == 10 || index == 11;

    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: selected
            ? fundyRed.withOpacity(0.09)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.pop(context);
            selectPage(index);
          },
          child: Container(
            constraints: const BoxConstraints(
              minHeight: 48,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  color: fundyRed,
                  size: 21,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      color: isDanger ? fundyRed : fundyBlack,
                      fontSize: 13,
                      fontWeight: selected
                          ? FontWeight.w900
                          : FontWeight.w600,
                    ),
                  ),
                ),
                if (count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: fundyRed,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  )
                else if (selected)
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: fundyRed,
                    size: 19,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // BOTTOM NAVIGATION
  // --------------------------------------------------

  Widget buildBottomNavigation() {
    const bottomNavigationIndexes = [
      1,
      2,
      3,
      4,
      6,
      5,
    ];

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            fundyRed,
            fundyDarkRed,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 67,
          child: Row(
            children: bottomNavigationIndexes.map((index) {
              final item = navigationItems[index];
              final selected = selectedIndex == index;
              final count = countForIndex(index);

              String label = item.label;

              if (index == 4) label = 'Ongoing';
              if (index == 6) label = 'History';

              return Expanded(
                child: InkWell(
                  onTap: () => selectPage(index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 5,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(
                            milliseconds: 180,
                          ),
                          height: 31,
                          width: 43,
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.white.withOpacity(0.22)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: buildCountBadge(
                              count: count,
                              right: -7,
                              top: -5,
                              child: Icon(
                                item.icon,
                                color: Colors.white,
                                size: selected ? 24 : 21,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: selected
                                ? FontWeight.w900
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 3),
                        AnimatedContainer(
                          duration: const Duration(
                            milliseconds: 180,
                          ),
                          height: 3,
                          width: selected ? 17 : 0,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // WELCOME HEADER
  // --------------------------------------------------

  Widget buildWelcomeHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            fundyRed,
            fundyDarkRed,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: fundyRed.withOpacity(0.20),
            blurRadius: 15,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'WELCOME BACK 👋',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  clientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'What service do you need today?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${services.length} services available',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            height: 75,
            width: 75,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.home_repair_service_rounded,
              size: 43,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // SEARCH FIELD
  // --------------------------------------------------

  Widget buildSearchField() {
    return TextField(
      controller: searchController,
      decoration: InputDecoration(
        hintText: 'Search for a service...',
        hintStyle: const TextStyle(
          color: Colors.grey,
          fontSize: 14,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: fundyRed,
        ),
        suffixIcon: searchController.text.isNotEmpty
            ? IconButton(
          onPressed: searchController.clear,
          icon: const Icon(
            Icons.close_rounded,
            color: Colors.grey,
          ),
        )
            : const Icon(
          Icons.tune_rounded,
          color: Colors.grey,
        ),
        filled: true,
        fillColor: fundyGrey,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: Colors.grey.shade200,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: fundyRed,
            width: 1.4,
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SERVICE CAROUSEL
  // --------------------------------------------------

  Widget buildCarousel() {
    if (services.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        SizedBox(
          height: 175,
          child: PageView.builder(
            controller: carouselController,
            itemCount: services.length,
            onPageChanged: (index) {
              if (!mounted) return;

              setState(() {
                carouselIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final service = services[index];

              final color =
              cardColors[index % cardColors.length];

              final icon =
              serviceIcons[index % serviceIcons.length];

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 2,
                ),
                child: Material(
                  color: color,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => openServicePage(service),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              mainAxisAlignment:
                              MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'POPULAR SERVICE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: fundyBlack,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  service['name'].toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 21,
                                    color: fundyBlack,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                const Text(
                                  'Tap to find professionals near you.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            height: 85,
                            width: 85,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.65),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              icon,
                              color: fundyRed,
                              size: 48,
                            ),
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
                margin: const EdgeInsets.symmetric(
                  horizontal: 3,
                ),
                height: 7,
                width: active ? 22 : 7,
                decoration: BoxDecoration(
                  color: active
                      ? fundyRed
                      : Colors.grey.shade300,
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
  // SERVICE CARD
  // --------------------------------------------------

  Widget buildServiceCard(
      Map<String, dynamic> service,
      int index,
      ) {
    final color = cardColors[index % cardColors.length];
    final icon = serviceIcons[index % serviceIcons.length];

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => openServicePage(service),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.grey.shade100,
            ),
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
                height: 54,
                width: 54,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  icon,
                  color: fundyRed,
                  size: 29,
                ),
              ),
              const Spacer(),
              Text(
                service['name'].toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: fundyBlack,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              const Row(
                children: [
                  Text(
                    'Find Professionals',
                    style: TextStyle(
                      color: fundyRed,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: fundyRed,
                    size: 14,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SERVICES CONTENT
  // --------------------------------------------------

  Widget buildServicesContent() {
    return RefreshIndicator(
      color: fundyRed,
      onRefresh: fetchServices,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          18,
          15,
          18,
          25,
        ),
        children: [
          buildWelcomeHeader(),
          const SizedBox(height: 24),
          const Text(
            'Find a Service',
            style: TextStyle(
              fontSize: 18,
              color: fundyBlack,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          buildSearchField(),
          const SizedBox(height: 24),
          if (isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: CircularProgressIndicator(
                  color: fundyRed,
                ),
              ),
            )
          else if (errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Column(
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      color: fundyRed,
                      size: 45,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: fetchServices,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: fundyRed,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(
                        Icons.refresh_rounded,
                      ),
                      label: const Text('TRY AGAIN'),
                    ),
                  ],
                ),
              ),
            )
          else if (services.isEmpty)
              const Padding(
                padding: EdgeInsets.all(25),
                child: Column(
                  children: [
                    Icon(
                      Icons.home_repair_service_outlined,
                      color: Colors.grey,
                      size: 48,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No services are currently available.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              )
            else ...[
                if (searchController.text.trim().isEmpty) ...[
                  const Text(
                    'Discover Services',
                    style: TextStyle(
                      color: fundyBlack,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 13),
                  buildCarousel(),
                  const SizedBox(height: 27),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'All Services',
                      style: TextStyle(
                        color: fundyBlack,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${filteredServices.length} found',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                if (filteredServices.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(
                      child: Text(
                        'No matching services found.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredServices.length,
                    gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 13,
                      mainAxisSpacing: 13,
                      childAspectRatio: 1.18,
                    ),
                    itemBuilder: (context, index) {
                      return buildServiceCard(
                        filteredServices[index],
                        index,
                      );
                    },
                  ),
              ],
        ],
      ),
    );
  }

  // --------------------------------------------------
  // ONGOING PROJECTS OVERVIEW
  // --------------------------------------------------

  Widget buildOngoingProjectsOverview() {
    return RefreshIndicator(
      color: fundyRed,
      onRefresh: fetchOngoingProjectsCount,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Ongoing Projects',
                  style: TextStyle(
                    color: fundyBlack,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _countPill(ongoingProjectsCount),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'View your active bookings and track the progress of your projects.',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 25),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  fundyRed,
                  fundyDarkRed,
                ],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'YOUR PROJECTS',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Stay on top of your jobs',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$ongoingProjectsCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: Colors.grey.shade100,
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.engineering_rounded,
                  color: fundyRed,
                  size: 48,
                ),
                const SizedBox(height: 12),
                const Text(
                  'View your projects',
                  style: TextStyle(
                    color: fundyBlack,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Open your project list to view booking details, professional information, schedules and current project status.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    height: 1.5,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: openOngoingProjects,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: fundyRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 15,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    icon: const Icon(
                      Icons.visibility_rounded,
                    ),
                    label: const Text('VIEW MY PROJECTS'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: refreshDashboardCounts,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh projects'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _countPill(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: fundyRed,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Future<void> openOngoingProjects() async {
    await selectPage(4);
  }

  // --------------------------------------------------
  // PAYMENTS PAGE
  // --------------------------------------------------

  Widget buildPaymentsPage() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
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
          'Keep track of payments related to your FundyList bookings.',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                fundyRed,
                fundyDarkRed,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: fundyRed.withOpacity(0.18),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PAYMENT CENTRE',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    SizedBox(height: 9),
                    Text(
                      'Your payments in one place',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 7),
                    Text(
                      'Payment information for your service bookings.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 12),
              Icon(
                Icons.account_balance_wallet_rounded,
                color: Colors.white,
                size: 53,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _buildPaymentOption(
          icon: Icons.receipt_long_rounded,
          title: 'Payment History',
          description:
          'Your completed and pending payment records.',
        ),
        const SizedBox(height: 12),
        _buildPaymentOption(
          icon: Icons.pending_actions_rounded,
          title: 'Pending Payments',
          description:
          'Payments awaiting completion or confirmation.',
        ),
        const SizedBox(height: 12),
        _buildPaymentOption(
          icon: Icons.security_rounded,
          title: 'Secure Transactions',
          description:
          'Keep your booking and payment details secure.',
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: fundyRed.withOpacity(0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: fundyRed.withOpacity(0.12),
            ),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: fundyRed,
                size: 21,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your payment records will appear here once they are connected to the FundyList payment service.',
                  style: TextStyle(
                    color: fundyBlack,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentOption({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.grey.shade100,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: fundyRed.withOpacity(0.09),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: fundyRed,
              size: 25,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: fundyBlack,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // REPORTS PAGE
  // --------------------------------------------------

  Widget buildReportsPage() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'My Reports',
          style: TextStyle(
            color: fundyBlack,
            fontSize: 23,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'View summaries of your activity on FundyList.',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 25),
        _buildReportCard(
          icon: Icons.calendar_month_rounded,
          title: 'Booking Reports',
          description:
          'View your booking history and activity.',
        ),
        const SizedBox(height: 14),
        _buildReportCard(
          icon: Icons.payments_outlined,
          title: 'Payment Reports',
          description:
          'View your service payment records.',
        ),
        const SizedBox(height: 14),
        _buildReportCard(
          icon: Icons.people_outline_rounded,
          title: 'Professional Reports',
          description:
          'Review professionals you have interacted with.',
        ),
      ],
    );
  }

  Widget _buildReportCard({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: Colors.grey.shade100,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: fundyRed.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: fundyRed,
              size: 27,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: fundyBlack,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            color: fundyRed,
            size: 15,
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // SIMPLE PAGE
  // --------------------------------------------------

  Widget buildSimplePage({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 100,
              width: 100,
              decoration: BoxDecoration(
                color: fundyRed.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 52,
                color: fundyRed,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: fundyBlack,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.grey,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SELECTED PAGE
  // --------------------------------------------------

  Widget buildSelectedPage() {
    switch (selectedIndex) {
      case 0:
        return buildSimplePage(
          icon: Icons.person_outline_rounded,
          title: 'My Profile',
          description:
          'Open Profile from the navigation menu to view and edit your details.',
        );

      case 1:
        return buildServicesContent();

      case 2:
        return buildSimplePage(
          icon: Icons.calendar_month_rounded,
          title: 'My Bookings',
          description:
          'Your bookings are available from the Bookings navigation item.',
        );

      case 3:
        return buildSimplePage(
          icon: Icons.assignment_outlined,
          title: 'My Requests',
          description:
          'View and manage your pending service requests.',
        );

      case 4:
        return buildOngoingProjectsOverview();

      case 5:
        return buildSimplePage(
          icon: Icons.notifications_active_outlined,
          title: 'Notifications',
          description:
          'Stay updated with booking confirmations and account notifications.',
        );

      case 6:
        return buildSimplePage(
          icon: Icons.history_rounded,
          title: 'Job History',
          description:
          'View your completed bookings and previous jobs.',
        );

      case 7:
        return buildPaymentsPage();

      case 8:
        return buildReportsPage();

      case 9:
        return buildSimplePage(
          icon: Icons.settings_outlined,
          title: 'Settings',
          description:
          'Manage your account preferences and application settings.',
        );

      default:
        return buildServicesContent();
    }
  }

  // --------------------------------------------------
  // NOTIFICATION BUTTON
  // --------------------------------------------------

  Widget buildNotificationButton() {
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => selectPage(5),
      icon: buildCountBadge(
        count: notificationsCount,
        right: -5,
        top: -5,
        child: const Icon(
          Icons.notifications_active_rounded,
          color: fundyRed,
          size: 27,
        ),
      ),
    );
  }

  // --------------------------------------------------
  // MAIN BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (isSessionLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(
            color: fundyRed,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: fundyBackground,
      drawer: buildDrawer(),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: fundyBlack,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            buildLogo(),
            const SizedBox(width: 7),
            const Text(
              'FundyList',
              style: TextStyle(
                fontSize: 19,
                color: fundyBlack,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        actions: [
          buildLocationIndicator(),
          const SizedBox(width: 3),
          buildNotificationButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: buildSelectedPage(),
      bottomNavigationBar: buildBottomNavigation(),
    );
  }
}

// --------------------------------------------------
// NAVIGATION ITEM MODEL
// --------------------------------------------------

class _NavigationItem {
  final String label;
  final IconData icon;

  const _NavigationItem({
    required this.label,
    required this.icon,
  });
}