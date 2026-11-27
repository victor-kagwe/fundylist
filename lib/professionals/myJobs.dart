import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class MyJobs extends StatefulWidget {
  const MyJobs({super.key});

  @override
  State<MyJobs> createState() => _MyJobsState();
}

class _MyJobsState extends State<MyJobs> {
  static const String apiUrl =
      'https://hirabe.com/fundylist/professionalCompletedJobs.php';

  bool isLoading = true;
  String? errorMessage;

  List<Map<String, dynamic>> completedJobs = [];

  int professionalId = 0;

  @override
  void initState() {
    super.initState();
    loadCompletedJobs();
  }

  Future<void> loadCompletedJobs() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final rawId = await SessionManager.getUserId();
      final id = int.tryParse(rawId.toString());

      if (id == null || id <= 0) {
        throw Exception('Unable to identify your professional account.');
      }

      professionalId = id;

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'action': 'list',
          'professional_id': professionalId,
        }),
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception('Server error: ${response.statusCode}');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map || decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['message']?.toString() ??
              'Unable to load completed jobs.'
              : 'Invalid server response.',
        );
      }

      final dynamic jobsData =
          decoded['jobs'] ?? decoded['bookings'] ?? decoded['data'] ?? [];

      if (jobsData is! List) {
        throw Exception('The server returned an invalid jobs list.');
      }

      final jobs = jobsData
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where((job) {
        final status = (job['booking_status'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

        return status == 'completed';
      })
          .toList();

      if (!mounted) return;

      setState(() {
        completedJobs = jobs;
        isLoading = false;
      });
    } catch (e) {
      debugPrint('Completed jobs error: $e');

      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage =
            e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String valueOf(
      Map<String, dynamic> job,
      List<String> keys, {
        String fallback = 'Not provided',
      }) {
    for (final key in keys) {
      final value = job[key];

      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }

    return fallback;
  }

  String formatDate(String value) {
    if (value.isEmpty || value == 'Not provided') {
      return 'Date not provided';
    }

    final date = DateTime.tryParse(value);

    if (date == null) return value;

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String formatTime(String value) {
    if (value.isEmpty || value == 'Not provided') return '';

    final parts = value.split(':');

    if (parts.length < 2) return value;

    final hour = int.tryParse(parts[0]);

    if (hour == null) return value;

    final minute = parts[1];
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;

    return '$displayHour:$minute $period';
  }

  String formatPrice(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return 'Not set';
    }

    final amount = double.tryParse(value.toString());

    if (amount == null) return value.toString();

    return 'KSh ${amount.toStringAsFixed(2)}';
  }

  Widget buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [fundyRed, fundyDarkRed],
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
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'COMPLETED WORK',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'My Jobs',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Keep track of jobs you have successfully completed.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            height: 65,
            width: 65,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.17),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.task_alt_rounded,
              color: Colors.white,
              size: 37,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.grey.shade100),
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
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: fundyRed.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.done_all_rounded,
              color: fundyRed,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total completed jobs',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Your work history',
                  style: TextStyle(
                    color: fundyBlack,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Text(
            completedJobs.length.toString(),
            style: const TextStyle(
              color: fundyRed,
              fontSize: 28,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildJobCard(Map<String, dynamic> job) {
    final service = valueOf(
      job,
      ['service_name', 'service', 'name'],
      fallback: 'Service',
    );

    final client = valueOf(
      job,
      ['client_name', 'fullname', 'full_name', 'name'],
      fallback: 'Client',
    );

    final reference = valueOf(
      job,
      ['booking_reference'],
      fallback: 'JOB-${job['id'] ?? ''}',
    );

    final location = valueOf(
      job,
      ['location'],
      fallback: 'Location not provided',
    );

    final date = formatDate(
      valueOf(job, ['booking_date'], fallback: ''),
    );

    final startTime = formatTime(
      valueOf(job, ['start_time'], fallback: ''),
    );

    final price = formatPrice(
      job['final_price'] ?? job['estimated_price'],
    );

    final paymentStatus = valueOf(
      job,
      ['payment_status'],
      fallback: 'Unknown',
    ).toUpperCase();

    final description = valueOf(
      job,
      ['description'],
      fallback: '',
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade100),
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
                height: 45,
                width: 45,
                decoration: BoxDecoration(
                  color: fundyRed.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.home_repair_service_rounded,
                  color: fundyRed,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: fundyBlack,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reference,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: Colors.green,
                      size: 13,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'COMPLETED',
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          _detailRow(
            Icons.person_outline_rounded,
            'Client',
            client,
          ),
          const SizedBox(height: 11),
          _detailRow(
            Icons.calendar_today_rounded,
            'Date',
            date,
          ),
          if (startTime.isNotEmpty) ...[
            const SizedBox(height: 11),
            _detailRow(
              Icons.access_time_rounded,
              'Start time',
              startTime,
            ),
          ],
          const SizedBox(height: 11),
          _detailRow(
            Icons.location_on_outlined,
            'Location',
            location,
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 11),
            _detailRow(
              Icons.description_outlined,
              'Job details',
              description,
            ),
          ],
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: fundyGrey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Final job price',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  price,
                  style: const TextStyle(
                    color: fundyRed,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              const Icon(
                Icons.payment_rounded,
                size: 15,
                color: Colors.grey,
              ),
              const SizedBox(width: 6),
              const Text(
                'Payment status:',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                paymentStatus,
                style: TextStyle(
                  color: paymentStatus == 'PAID'
                      ? Colors.green
                      : fundyBlack,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _detailRow(
      IconData icon,
      String label,
      String value,
      ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: fundyRed, size: 17),
        const SizedBox(width: 9),
        SizedBox(
          width: 85,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: fundyBlack,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 30,
          vertical: 55,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 95,
              width: 95,
              decoration: BoxDecoration(
                color: fundyRed.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.work_history_outlined,
                color: fundyRed,
                size: 48,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No completed jobs yet',
              style: TextStyle(
                color: fundyBlack,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 9),
            const Text(
              'Your successfully completed bookings will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: loadCompletedJobs,
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('REFRESH'),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: fundyRed,
              size: 48,
            ),
            const SizedBox(height: 15),
            const Text(
              'Unable to load completed jobs',
              style: TextStyle(
                color: fundyBlack,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage ?? 'Please try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 17),
            ElevatedButton.icon(
              onPressed: loadCompletedJobs,
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('TRY AGAIN'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: fundyBlack,
        elevation: 0,
        title: const Text(
          'My Completed Jobs',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: isLoading ? null : loadCompletedJobs,
            icon: const Icon(
              Icons.refresh_rounded,
              color: fundyRed,
            ),
          ),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(color: fundyRed),
      )
          : errorMessage != null
          ? buildErrorState()
          : RefreshIndicator(
        color: fundyRed,
        onRefresh: loadCompletedJobs,
        child: completedJobs.isEmpty
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            buildEmptyState(),
          ],
        )
            : ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(18),
          children: [
            buildHeader(),
            const SizedBox(height: 17),
            buildSummaryCard(),
            const SizedBox(height: 23),
            const Text(
              'Completed Bookings',
              style: TextStyle(
                color: fundyBlack,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 13),
            ...completedJobs.map(buildJobCard),
          ],
        ),
      ),
    );
  }
}
