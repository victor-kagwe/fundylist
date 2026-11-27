
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lottie/lottie.dart';

import '../sessionmanager.dart';

const String ongoingJobsApi =
    'https://hirabe.com/fundylist/professionalBookingActions.php';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class OngoingJobs extends StatefulWidget {
  const OngoingJobs({super.key});

  @override
  State<OngoingJobs> createState() => _OngoingJobsState();
}

class _OngoingJobsState extends State<OngoingJobs> {
  bool isLoading = true;
  bool isProcessing = false;

  String errorMessage = '';
  int? professionalId;

  List<Map<String, dynamic>> jobs = [];

  @override
  void initState() {
    super.initState();
    fetchJobs();
  }

  // --------------------------------------------------
  // FETCH JOBS
  // --------------------------------------------------

  Future<void> fetchJobs() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final int? userId = await SessionManager.getUserId();

      final String role =
      (await SessionManager.getUserRole()).toString();

      if (userId == null || role != 'professional') {
        throw Exception(
          'Unable to identify your professional account. Please log in again.',
        );
      }

      professionalId = userId;

      final response = await http
          .post(
        Uri.parse(ongoingJobsApi),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'action': 'list_ongoing',
          'professional_id': userId,
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception(
          'Server error (${response.statusCode}). Please try again.',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        throw Exception('The server returned an invalid response.');
      }

      final Map<String, dynamic> data =
      Map<String, dynamic>.from(decoded);

      if (data['success'] != true) {
        throw Exception(
          data['message']?.toString() ?? 'Failed to load jobs.',
        );
      }

      final dynamic rawBookings = data['bookings'];

      if (rawBookings != null && rawBookings is! List) {
        throw Exception('Invalid bookings list received.');
      }

      final List<Map<String, dynamic>> loadedJobs =
      (rawBookings as List? ?? <dynamic>[])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      setState(() {
        jobs = loadedJobs;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage =
            e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // --------------------------------------------------
  // UPDATE BOOKING STATUS
  // --------------------------------------------------

  Future<void> updateBookingStatus({
    required Map<String, dynamic> job,
    required String action,
    required String successMessage,
  }) async {
    if (isProcessing) return;

    final int bookingId =
        int.tryParse(job['id']?.toString() ?? '') ?? 0;

    if (bookingId <= 0 || professionalId == null) {
      _showMessage('Invalid booking information.');
      return;
    }

    setState(() => isProcessing = true);

    try {
      final response = await http
          .post(
        Uri.parse(ongoingJobsApi),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'action': action,
          'professional_id': professionalId,
          'booking_id': bookingId,
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception(
          'Server error (${response.statusCode}). Please try again.',
        );
      }

      final dynamic decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        throw Exception('Invalid server response.');
      }

      final Map<String, dynamic> data =
      Map<String, dynamic>.from(decoded);

      if (data['success'] != true) {
        throw Exception(
          data['message']?.toString() ?? 'Unable to update booking.',
        );
      }

      if (!mounted) return;

      _showMessage(
        data['message']?.toString() ?? successMessage,
      );

      await fetchJobs();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => isProcessing = false);
      }
    }
  }

  // --------------------------------------------------
  // START WORK
  // --------------------------------------------------

  Future<void> startWork(Map<String, dynamic> job) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Start Work',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: fundyBlack,
            ),
          ),
          content: const Text(
            'Are you ready to start working on this booking? '
                'The booking status will change to In Progress.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Start Work'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await updateBookingStatus(
      job: job,
      action: 'start_work',
      successMessage: 'Work started successfully.',
    );
  }

  // --------------------------------------------------
  // COMPLETE WORK
  // --------------------------------------------------

  Future<void> completeWork(Map<String, dynamic> job) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Complete Work',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: fundyBlack,
            ),
          ),
          content: const Text(
            'Have you finished this job? Completing this task '
                'will change the booking status to Completed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Not Yet'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Complete Work'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await updateBookingStatus(
      job: job,
      action: 'complete_work',
      successMessage: 'Job completed successfully.',
    );
  }

  // --------------------------------------------------
  // HELPERS
  // --------------------------------------------------

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: fundyBlack,
      ),
    );
  }

  String _formatDate(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Not specified';
    }

    try {
      final date = DateTime.parse(value.toString());

      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/'
          '${date.year}';
    } catch (_) {
      return value.toString();
    }
  }

  String _formatTime(dynamic value) {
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

  String _currency(dynamic value) {
    final amount =
        double.tryParse(value?.toString() ?? '') ?? 0;

    return 'KSh ${amount.toStringAsFixed(2)}';
  }

  int get confirmedCount => jobs.where(
        (job) => job['booking_status']?.toString() == 'confirmed',
  ).length;

  int get inProgressCount => jobs.where(
        (job) => job['booking_status']?.toString() == 'in_progress',
  ).length;

  // --------------------------------------------------
  // SECTION HEADING
  // --------------------------------------------------

  Widget _sectionHeading(
      String title, {
        String? subtitle,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: fundyBlack,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ],
    );
  }

  // --------------------------------------------------
  // ANIMATION TILE
  // --------------------------------------------------

  Widget _animationTile({
    required String title,
    required String subtitle,
    required String asset,
    required Color tint,
    required int count,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: fundyBlack,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                count.toString(),
                style: TextStyle(
                  color: tint,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Center(
              child: Lottie.asset(
                asset,
                fit: BoxFit.contain,
                repeat: true,
                errorBuilder: (context, error, stackTrace) {
                  return Icon(
                    Icons.animation_outlined,
                    size: 40,
                    color: tint.withOpacity(0.65),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // WORK OVERVIEW GRID - BELOW JOB CARDS
  // --------------------------------------------------

  Widget _buildAnimationGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double ratio =
        constraints.maxWidth < 360 ? 1.05 : 1.18;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Work Overview',
              subtitle: 'A quick summary of your active assignments',
            ),
            const SizedBox(height: 13),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 11,
              mainAxisSpacing: 11,
              childAspectRatio: ratio,
              children: [
                _animationTile(
                  title: 'Confirmed',
                  subtitle: 'Ready to begin',
                  asset: 'assets/animations/couple.json',
                  tint: Colors.orange.shade800,
                  count: confirmedCount,
                ),
                _animationTile(
                  title: 'In Progress',
                  subtitle: 'Currently working',
                  asset: 'assets/animations/plumbing.json',
                  tint: Colors.blue.shade700,
                  count: inProgressCount,
                ),
                _animationTile(
                  title: 'Total Jobs',
                  subtitle: 'Active assignments',
                  asset: 'assets/animations/profiles.json',
                  tint: fundyRed,
                  count: jobs.length,
                ),
                _animationTile(
                  title: 'Completed',
                  subtitle: 'Finished jobs',
                  asset: 'assets/animations/working.json',
                  tint: Colors.green.shade700,
                  count: 0,
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  // --------------------------------------------------
  // JOB PROGRESS
  // --------------------------------------------------

  Widget _buildJobProgress(String status) {
    final bool inProgress = status == 'in_progress';

    final double progress = inProgress ? 0.85 : 0.50;
    final String stage =
    inProgress ? 'Work in progress' : 'Ready to start';

    final Color progressColor =
    inProgress ? Colors.blue.shade600 : fundyRed;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fundyGrey,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Job progress',
                  style: TextStyle(
                    color: fundyBlack,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  color: progressColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.grey.shade300,
              valueColor:
              AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                inProgress
                    ? Icons.engineering_outlined
                    : Icons.event_available_outlined,
                size: 14,
                color: Colors.grey.shade600,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  stage,
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Text(
                'Completion',
                style: TextStyle(
                  color: Colors.black45,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // STATUS BADGE
  // --------------------------------------------------

  Widget _statusBadge(String status) {
    final bool inProgress = status == 'in_progress';

    final Color color = inProgress
        ? Colors.blue.shade700
        : Colors.orange.shade800;

    final String label =
    inProgress ? 'IN PROGRESS' : 'CONFIRMED';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  // --------------------------------------------------
  // DETAIL ROW
  // --------------------------------------------------

  Widget _detailRow({
    required IconData icon,
    required String text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Icon(
              icon,
              size: 16,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // JOB CARD
  // --------------------------------------------------

  Widget _buildJobCard(Map<String, dynamic> job) {
    final String status =
        job['booking_status']?.toString() ?? 'confirmed';

    final bool isConfirmed = status == 'confirmed';
    final bool isInProgress = status == 'in_progress';

    final String clientName =
        job['client_name']?.toString() ?? 'Client';

    final String serviceName =
        job['service_name']?.toString() ?? 'Service';

    final String bookingReference =
        job['booking_reference']?.toString() ??
            job['id']?.toString() ??
            'N/A';

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: fundyRed.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.handyman_outlined,
                  color: fundyRed,
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      serviceName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: fundyBlack,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Booking #$bookingReference',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _statusBadge(status),
            ],
          ),

          const SizedBox(height: 14),

          _buildJobProgress(status),

          const SizedBox(height: 12),

          Divider(
            color: Colors.grey.shade200,
            height: 1,
          ),

          const SizedBox(height: 12),

          _detailRow(
            icon: Icons.person_outline,
            text: clientName,
          ),
          _detailRow(
            icon: Icons.phone_outlined,
            text: job['client_phone']?.toString() ?? 'Not provided',
          ),
          _detailRow(
            icon: Icons.calendar_today_outlined,
            text: _formatDate(job['booking_date']),
          ),
          _detailRow(
            icon: Icons.access_time,
            text: _formatTime(job['start_time']),
          ),
          _detailRow(
            icon: Icons.location_on_outlined,
            text: job['location']?.toString() ??
                'Location not provided',
          ),
          _detailRow(
            icon: Icons.payments_outlined,
            text: _currency(job['estimated_price']),
          ),

          if (job['description'] != null &&
              job['description'].toString().trim().isNotEmpty)
            _detailRow(
              icon: Icons.description_outlined,
              text: job['description'].toString(),
            ),

          const SizedBox(height: 5),

          if (isConfirmed)
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed:
                isProcessing ? null : () => startWork(job),
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: const Text(
                  'Start Work',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),

          if (isInProgress)
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed:
                isProcessing ? null : () => completeWork(job),
                icon: const Icon(
                  Icons.check_circle_outline,
                  size: 20,
                ),
                label: const Text(
                  'Complete Work',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // LOADING ANIMATION TILE
  // --------------------------------------------------

  Widget _loadingAnimationTile({
    required String asset,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Expanded(
            child: Lottie.asset(
              asset,
              fit: BoxFit.contain,
              repeat: true,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(
                  Icons.animation_outlined,
                  color: fundyRed,
                  size: 40,
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: fundyBlack,
              fontWeight: FontWeight.w600,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // LOADING STATE
  // --------------------------------------------------

  Widget _buildLoadingState() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Column(
        children: [
          const SizedBox(height: 8),
          const Text(
            'Preparing your workspace',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: fundyBlack,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Please wait while we load your active jobs.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: const LinearProgressIndicator(
              minHeight: 6,
              backgroundColor: Color(0xFFFFDAD8),
              valueColor:
              AlwaysStoppedAnimation<Color>(fundyRed),
            ),
          ),
          const SizedBox(height: 20),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 11,
            mainAxisSpacing: 11,
            childAspectRatio: 1.05,
            children: [
              _loadingAnimationTile(
                asset: 'assets/animations/confirmed.json',
                label: 'Loading bookings',
              ),
              _loadingAnimationTile(
                asset: 'assets/animations/in_progress.json',
                label: 'Checking progress',
              ),
              _loadingAnimationTile(
                asset: 'assets/animations/jobs.json',
                label: 'Preparing jobs',
              ),
              _loadingAnimationTile(
                asset: 'assets/animations/completed.json',
                label: 'Almost there',
              ),
            ],
          ),
          const SizedBox(height: 15),
          const Text(
            'FundyList • Professional workspace',
            style: TextStyle(
              color: Colors.black45,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // EMPTY STATE
  // --------------------------------------------------

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(21),
              decoration: BoxDecoration(
                color: fundyRed.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.work_outline_rounded,
                size: 48,
                color: fundyRed,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No Ongoing Jobs',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: fundyBlack,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Your confirmed and in-progress jobs will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 17),
            OutlinedButton.icon(
              onPressed: fetchJobs,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: fundyRed,
                side: const BorderSide(color: fundyRed),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // ERROR STATE
  // --------------------------------------------------

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              color: fundyRed,
              size: 48,
            ),
            const SizedBox(height: 13),
            const Text(
              'Unable to Load Jobs',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: fundyBlack,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 17),
            ElevatedButton.icon(
              onPressed: fetchJobs,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // MAIN UI
  // JOB CARDS FIRST, ANIMATION GRID BELOW
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: fundyBlack,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'Ongoing Jobs',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: fundyBlack,
          ),
        ),
        actions: [
          IconButton(
            onPressed: isLoading ? null : fetchJobs,
            icon: const Icon(
              Icons.refresh_rounded,
              color: fundyRed,
            ),
            tooltip: 'Refresh jobs',
          ),
          const SizedBox(width: 4),
        ],
      ),

      body: RefreshIndicator(
        color: fundyRed,
        onRefresh: fetchJobs,
        child: isLoading
            ? _buildLoadingState()
            : errorMessage.isNotEmpty
            ? _buildErrorState()
            : ListView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            16,
            17,
            16,
            24,
          ),
          children: [
            // --------------------------------
            // 1. YOUR JOBS - AT THE TOP
            // --------------------------------

            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Text(
                    'Your Jobs',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: fundyBlack,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: fundyRed.withOpacity(0.09),
                    borderRadius:
                    BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${jobs.length} Jobs',
                    style: const TextStyle(
                      color: fundyRed,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 5),

            Text(
              'Manage your confirmed and active bookings.',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 11,
              ),
            ),

            const SizedBox(height: 15),

            // --------------------------------
            // 2. WORK CARDS
            // --------------------------------

            if (jobs.isEmpty)
              SizedBox(
                height: 290,
                child: _buildEmptyState(),
              )
            else
              ...jobs.map(_buildJobCard),

            // --------------------------------
            // 3. OVERVIEW GRID BELOW THE CARDS
            // --------------------------------

            const SizedBox(height: 14),

            Divider(
              color: Colors.grey.shade300,
              height: 1,
            ),

            const SizedBox(height: 20),

            _buildAnimationGrid(),
          ],
        ),
      ),

      // STATUS UPDATE INDICATOR
      bottomNavigationBar: isProcessing
          ? const LinearProgressIndicator(
        minHeight: 3,
        backgroundColor: Color(0xFFFFDAD8),
        valueColor:
        AlwaysStoppedAnimation<Color>(fundyRed),
      )
          : null,
    );
  }
}
