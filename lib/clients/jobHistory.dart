import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

const String jobHistoryApi =
    'https://hirabe.com/fundylist/clientJobHistory.php';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);
const Color fundyTextGrey = Color(0xFF777777);
const Color fundyWhite = Colors.white;

class JobHistory extends StatefulWidget {
  const JobHistory({super.key});

  @override
  State<JobHistory> createState() => _JobHistoryState();
}

class _JobHistoryState extends State<JobHistory> {
  bool isLoading = true;
  String? errorMessage;
  List<Map<String, dynamic>> completedJobs = [];

  @override
  void initState() {
    super.initState();
    fetchJobHistory();
  }

  Future<void> fetchJobHistory() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final clientId = await SessionManager.getUserId();

      if (clientId == null || clientId <= 0) {
        throw Exception('Your session has expired. Please log in again.');
      }

      final response = await http
          .post(
        Uri.parse(jobHistoryApi),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'action': 'list',
          'client_id': clientId,
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception('Unable to load job history. Please try again.');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid server response.');
      }

      if (decoded['success'] != true) {
        throw Exception(
          decoded['message']?.toString() ??
              'Unable to retrieve completed bookings.',
        );
      }

      final List<dynamic> jobs =
      decoded['jobs'] is List ? decoded['jobs'] : [];

      final parsedJobs = jobs
          .whereType<Map>()
          .map((job) => Map<String, dynamic>.from(job))
          .toList();

      if (!mounted) return;

      setState(() {
        completedJobs = parsedJobs;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String formatDate(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Date not available';
    }

    try {
      final date = DateTime.parse(value.toString());
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];

      return '${date.day} ${months[date.month - 1]} ${date.year}';
    } catch (_) {
      return value.toString();
    }
  }

  String formatTime(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Not specified';
    }

    try {
      final parts = value.toString().split(':');
      int hour = int.parse(parts[0]);
      final minute = parts.length > 1 ? parts[1] : '00';
      final period = hour >= 12 ? 'PM' : 'AM';

      hour = hour % 12;
      if (hour == 0) hour = 12;

      return '$hour:$minute $period';
    } catch (_) {
      return value.toString();
    }
  }

  String formatPrice(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Not specified';
    }

    final amount = double.tryParse(value.toString());

    if (amount == null) return value.toString();

    return 'KSh ${amount.toStringAsFixed(2)}';
  }

  String getBookingReference(Map<String, dynamic> job) {
    return job['booking_reference']?.toString().isNotEmpty == true
        ? job['booking_reference'].toString()
        : 'Booking #${job['id'] ?? ''}';
  }

  void showJobDetails(Map<String, dynamic> job) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: fundyWhite,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(25),
                ),
              ),
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(22),
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Booking Details',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                            color: fundyBlack,
                          ),
                        ),
                      ),
                      _completedBadge(),
                    ],
                  ),

                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: fundyGrey,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'BOOKING REFERENCE',
                          style: TextStyle(
                            fontSize: 11,
                            color: fundyTextGrey,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          getBookingReference(job),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: fundyBlack,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  _detailRow(
                    Icons.home_repair_service_outlined,
                    'Service',
                    job['service_name']?.toString() ?? 'Service',
                  ),
                  _detailRow(
                    Icons.person_outline,
                    'Professional',
                    job['professional_name']?.toString() ??
                        'Professional',
                  ),
                  _detailRow(
                    Icons.phone_outlined,
                    'Professional phone',
                    job['professional_phone']?.toString() ??
                        'Not available',
                  ),
                  _detailRow(
                    Icons.calendar_today_outlined,
                    'Booking date',
                    formatDate(job['booking_date']),
                  ),
                  _detailRow(
                    Icons.access_time,
                    'Start time',
                    formatTime(job['start_time']),
                  ),
                  _detailRow(
                    Icons.location_on_outlined,
                    'Location',
                    job['location']?.toString() ?? 'Not specified',
                  ),
                  _detailRow(
                    Icons.payments_outlined,
                    'Final price',
                    formatPrice(job['final_price'] ??
                        job['estimated_price']),
                  ),
                  _detailRow(
                    Icons.payment_outlined,
                    'Payment status',
                    job['payment_status']?.toString() ?? 'Unknown',
                  ),

                  if ((job['description'] ?? '')
                      .toString()
                      .trim()
                      .isNotEmpty) ...[
                    const SizedBox(height: 15),
                    const Text(
                      'Job Description',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: fundyBlack,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      job['description'].toString(),
                      style: const TextStyle(
                        color: fundyTextGrey,
                        height: 1.5,
                      ),
                    ),
                  ],

                  if ((job['professional_notes'] ?? '')
                      .toString()
                      .trim()
                      .isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Professional Notes',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: fundyBlack,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      job['professional_notes'].toString(),
                      style: const TextStyle(
                        color: fundyTextGrey,
                        height: 1.5,
                      ),
                    ),
                  ],

                  const SizedBox(height: 25),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: fundyRed,
                        foregroundColor: fundyWhite,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: const Text(
                        'Close Details',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _detailRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: fundyRed.withOpacity(0.09),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              color: fundyRed,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: fundyTextGrey,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: fundyBlack,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _completedBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle,
            color: Colors.green,
            size: 14,
          ),
          SizedBox(width: 5),
          Text(
            'Completed',
            style: TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildJobCard(Map<String, dynamic> job) {
    return InkWell(
      onTap: () => showJobDetails(job),
      borderRadius: BorderRadius.circular(17),
      child: Container(
        margin: const EdgeInsets.only(bottom: 15),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: fundyWhite,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.035),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 46,
                  width: 46,
                  decoration: BoxDecoration(
                    color: fundyRed.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.home_repair_service_outlined,
                    color: fundyRed,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job['service_name']?.toString() ?? 'Service',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: fundyBlack,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        getBookingReference(job),
                        style: const TextStyle(
                          color: fundyTextGrey,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.check_circle,
                  color: Colors.green,
                  size: 21,
                ),
              ],
            ),

            const SizedBox(height: 17),
            Divider(color: Colors.grey.shade200, height: 1),
            const SizedBox(height: 15),

            Row(
              children: [
                const Icon(
                  Icons.person_outline,
                  color: fundyTextGrey,
                  size: 17,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    job['professional_name']?.toString() ??
                        'Professional',
                    style: const TextStyle(
                      fontSize: 12,
                      color: fundyTextGrey,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  color: fundyTextGrey,
                  size: 16,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    formatDate(job['booking_date']),
                    style: const TextStyle(
                      fontSize: 12,
                      color: fundyTextGrey,
                    ),
                  ),
                ),
                Text(
                  formatPrice(
                    job['final_price'] ?? job['estimated_price'],
                  ),
                  style: const TextStyle(
                    color: fundyRed,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 15),

            Row(
              children: [
                Expanded(
                  child: Text(
                    'Completed booking',
                    style: TextStyle(
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
                const Text(
                  'View details',
                  style: TextStyle(
                    color: fundyRed,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: fundyRed,
                  size: 12,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 105,
              width: 105,
              decoration: BoxDecoration(
                color: fundyRed.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.history,
                color: fundyRed,
                size: 48,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'No Completed Jobs Yet',
              style: TextStyle(
                fontSize: 18,
                color: fundyBlack,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 9),
            const Text(
              'Your completed bookings will appear here. '
                  'Once a professional finishes a job, you can view '
                  'its details in your job history.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: fundyTextGrey,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: fetchJobHistory,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: fundyRed,
                side: const BorderSide(color: fundyRed),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: fundyWhite,
        foregroundColor: fundyBlack,
        elevation: 0,
        title: const Text(
          'Job History',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 19,
          ),
        ),
        actions: [
          IconButton(
            onPressed: fetchJobHistory,
            tooltip: 'Refresh',
            icon: const Icon(
              Icons.refresh,
              color: fundyRed,
            ),
          ),
          const SizedBox(width: 5),
        ],
      ),
      body: RefreshIndicator(
        color: fundyRed,
        onRefresh: fetchJobHistory,
        child: isLoading
            ? const Center(
          child: CircularProgressIndicator(color: fundyRed),
        )
            : errorMessage != null
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            const Icon(
              Icons.cloud_off_outlined,
              size: 55,
              color: fundyRed,
            ),
            const SizedBox(height: 15),
            const Center(
              child: Text(
                'Unable to Load Job History',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: fundyBlack,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 30,
              ),
              child: Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: fundyTextGrey,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: ElevatedButton.icon(
                onPressed: fetchJobHistory,
                icon: const Icon(Icons.refresh),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  foregroundColor: fundyWhite,
                ),
              ),
            ),
          ],
        )
            : completedJobs.isEmpty
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height *
                  0.55,
              child: buildEmptyState(),
            ),
          ],
        )
            : ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    fundyRed,
                    fundyDarkRed,
                  ],
                ),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Completed Projects',
                          style: TextStyle(
                            color: fundyWhite,
                            fontSize: 13,
                          ),
                        ),
                        SizedBox(height: 7),
                        Text(
                          'Your job history',
                          style: TextStyle(
                            color: fundyWhite,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 55,
                    width: 55,
                    decoration: BoxDecoration(
                      color: fundyWhite.withOpacity(0.18),
                      borderRadius:
                      BorderRadius.circular(15),
                    ),
                    child: Center(
                      child: Text(
                        '${completedJobs.length}',
                        style: const TextStyle(
                          color: fundyWhite,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Completed Bookings',
                    style: TextStyle(
                      fontSize: 16,
                      color: fundyBlack,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${completedJobs.length} jobs',
                  style: const TextStyle(
                    fontSize: 12,
                    color: fundyTextGrey,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            ...completedJobs.map(buildJobCard),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
