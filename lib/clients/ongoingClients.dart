import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

const String ongoingClientsApi =
    'https://hirabe.com/fundylist/clientOngoingProjects.php';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class OngoingClients extends StatefulWidget {
  const OngoingClients({super.key});

  @override
  State<OngoingClients> createState() => _OngoingClientsState();
}

class _OngoingClientsState extends State<OngoingClients> {
  List<Map<String, dynamic>> projects = [];
  bool isLoading = true;
  bool isRefreshing = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    fetchProjects();
  }

  Future<void> fetchProjects({bool refresh = false}) async {
    final clientId = await SessionManager.getUserId();
    final role = await SessionManager.getUserRole();

    if (clientId == null || role != 'client') {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        errorMessage = 'Please log in using your client account.';
      });
      return;
    }

    if (mounted) {
      setState(() {
        if (refresh) {
          isRefreshing = true;
        } else {
          isLoading = true;
        }
        errorMessage = null;
      });
    }

    try {
      final response = await http
          .post(
        Uri.parse(ongoingClientsApi),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': 'list_ongoing',
          'client_id': clientId,
        }),
      )
          .timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(response.body);

      if (response.statusCode != 200 || decoded is! Map) {
        throw Exception('Unable to load your projects.');
      }

      if (decoded['success'] != true) {
        throw Exception(
          decoded['message']?.toString() ?? 'Unable to load your projects.',
        );
      }

      final List<dynamic> responseProjects =
      decoded['projects'] is List ? decoded['projects'] : [];

      final loadedProjects = responseProjects
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      setState(() {
        projects = loadedProjects;
        isLoading = false;
        isRefreshing = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        isRefreshing = false;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String valueOf(dynamic value, {String fallback = 'Not provided'}) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }
    return value.toString();
  }

  String formatDate(dynamic value) {
    if (value == null || value.toString().isEmpty) return 'Not scheduled';

    try {
      final date = DateTime.parse(value.toString());
      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/${date.year}';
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
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final suffix = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour % 12 == 0 ? 12 : hour % 12;

      return '$displayHour:${minute.toString().padLeft(2, '0')} $suffix';
    } catch (_) {
      return value.toString();
    }
  }

  String formatPrice(dynamic value) {
    final amount = double.tryParse(value?.toString() ?? '') ?? 0;
    return 'KSh ${amount.toStringAsFixed(2)}';
  }

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.blue;
      case 'confirmed':
        return Colors.green;
      case 'in_progress':
        return fundyRed;
      default:
        return fundyBlack;
    }
  }

  String statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'in_progress':
        return 'In Progress';
      case 'accepted':
        return 'Accepted';
      case 'confirmed':
        return 'Confirmed';
      case 'pending':
        return 'Pending';
      default:
        return status.replaceAll('_', ' ');
    }
  }

  void showProjectDetails(Map<String, dynamic> project) {
    final status = valueOf(project['booking_status'], fallback: 'pending');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                        'Project Details',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: fundyBlack,
                        ),
                      ),
                    ),
                    _statusBadge(status),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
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
                          color: Colors.grey,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        valueOf(
                          project['booking_reference'],
                          fallback: '#${project['id'] ?? ''}',
                        ),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _detailSection('Service Information', [
                  _detailRow(
                    Icons.home_repair_service_outlined,
                    'Service',
                    valueOf(project['service_name']),
                  ),
                  _detailRow(
                    Icons.person_outline,
                    'Professional',
                    valueOf(project['professional_name']),
                  ),
                  _detailRow(
                    Icons.phone_outlined,
                    'Professional Phone',
                    valueOf(project['professional_phone']),
                  ),
                ]),
                const SizedBox(height: 18),
                _detailSection('Schedule and Location', [
                  _detailRow(
                    Icons.calendar_today_outlined,
                    'Booking Date',
                    formatDate(project['booking_date']),
                  ),
                  _detailRow(
                    Icons.access_time,
                    'Start Time',
                    formatTime(project['start_time']),
                  ),
                  _detailRow(
                    Icons.location_on_outlined,
                    'Location',
                    valueOf(project['location']),
                  ),
                ]),
                const SizedBox(height: 18),
                _detailSection('Payment Information', [
                  _detailRow(
                    Icons.payments_outlined,
                    'Estimated Price',
                    formatPrice(project['estimated_price']),
                  ),
                  _detailRow(
                    Icons.receipt_long_outlined,
                    'Final Price',
                    project['final_price'] == null
                        ? 'Not yet set'
                        : formatPrice(project['final_price']),
                  ),
                  _detailRow(
                    Icons.account_balance_wallet_outlined,
                    'Payment Status',
                    valueOf(project['payment_status']),
                  ),
                ]),
                const SizedBox(height: 18),
                const Text(
                  'Project Description',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: fundyGrey,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    valueOf(
                      project['description'],
                      fallback: 'No description provided.',
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: fundyRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Close Details',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statusBadge(String status) {
    final color = statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _detailSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: fundyBlack,
          ),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: fundyRed),
          const SizedBox(width: 11),
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fundyBlack,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectCard(Map<String, dynamic> project) {
    final status = valueOf(project['booking_status'], fallback: 'pending');
    final service = valueOf(project['service_name'], fallback: 'Service');
    final professional = valueOf(
      project['professional_name'],
      fallback: 'Professional',
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: fundyRed.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.home_repair_service_outlined,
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: fundyBlack,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Ref: ${valueOf(project['booking_reference'], fallback: '#${project['id'] ?? ''}')}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _statusBadge(status),
            ],
          ),
          const SizedBox(height: 17),
          _compactInfo(
            Icons.person_outline,
            'Professional',
            professional,
          ),
          const SizedBox(height: 10),
          _compactInfo(
            Icons.calendar_today_outlined,
            'Date',
            formatDate(project['booking_date']),
          ),
          const SizedBox(height: 10),
          _compactInfo(
            Icons.access_time,
            'Time',
            formatTime(project['start_time']),
          ),
          const SizedBox(height: 10),
          _compactInfo(
            Icons.location_on_outlined,
            'Location',
            valueOf(project['location']),
          ),
          const SizedBox(height: 15),
          const Divider(height: 1),
          const SizedBox(height: 13),
          Row(
            children: [
              const Text(
                'Estimated price',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const Spacer(),
              Text(
                formatPrice(project['estimated_price']),
                style: const TextStyle(
                  color: fundyRed,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => showProjectDetails(project),
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('View Details'),
              style: OutlinedButton.styleFrom(
                foregroundColor: fundyRed,
                side: const BorderSide(color: fundyRed),
                padding: const EdgeInsets.symmetric(vertical: 12),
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

  Widget _compactInfo(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.grey.shade600, size: 17),
        const SizedBox(width: 9),
        Text(
          '$label: ',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: fundyBlack,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: fundyRed.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.work_outline,
              size: 38,
              color: fundyRed,
            ),
          ),
          const SizedBox(height: 17),
          const Text(
            'No Ongoing Projects',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: fundyBlack,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your active bookings will appear here once you request a service.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => fetchProjects(refresh: true),
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
            style: OutlinedButton.styleFrom(
              foregroundColor: fundyRed,
              side: const BorderSide(color: fundyRed),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off, size: 42, color: fundyRed),
          const SizedBox(height: 12),
          Text(
            errorMessage ?? 'Something went wrong.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: fundyBlack, fontSize: 13),
          ),
          const SizedBox(height: 15),
          ElevatedButton.icon(
            onPressed: () => fetchProjects(),
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
            style: ElevatedButton.styleFrom(
              backgroundColor: fundyRed,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: fundyBlack,
        elevation: 0,
        title: const Text(
          'Ongoing Projects',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: isRefreshing
                ? null
                : () => fetchProjects(refresh: true),
            icon: isRefreshing
                ? const SizedBox(
              width: 19,
              height: 19,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: fundyRed,
              ),
            )
                : const Icon(Icons.refresh, color: fundyRed),
            tooltip: 'Refresh projects',
          ),
          const SizedBox(width: 5),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(color: fundyRed),
      )
          : RefreshIndicator(
        color: fundyRed,
        onRefresh: () => fetchProjects(refresh: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Projects',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: fundyBlack,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Track the progress of your service bookings.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: fundyRed,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${projects.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (errorMessage != null)
              _buildErrorState()
            else if (projects.isEmpty)
              _buildEmptyState()
            else
              ...projects.map(_buildProjectCard),
          ],
        ),
      ),
    );
  }
}
