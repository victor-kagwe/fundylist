import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

const String activeJobsUrl =
    'https://hirabe.com/fundylist/getProfessionalActiveJobs.php';

const String updateProgressUrl =
    'https://hirabe.com/fundylist/updateJobProgress.php';

class ProfessionalJobProgress extends StatefulWidget {
  const ProfessionalJobProgress({super.key});

  @override
  State<ProfessionalJobProgress> createState() =>
      _ProfessionalJobProgressState();
}

class _ProfessionalJobProgressState
    extends State<ProfessionalJobProgress> {
  List<Map<String, dynamic>> jobs = [];

  bool isLoading = true;
  bool isSaving = false;
  String errorMessage = '';

  int? professionalId;

  final TextEditingController titleController =
  TextEditingController();

  final TextEditingController noteController =
  TextEditingController();

  Map<String, dynamic>? selectedJob;

  String selectedStatus = 'accepted';
  double progressPercent = 10;

  final List<Map<String, dynamic>> statusOptions = [
    {
      'value': 'accepted',
      'label': 'Accepted',
      'minimum': 10,
    },
    {
      'value': 'confirmed',
      'label': 'Confirmed',
      'minimum': 25,
    },
    {
      'value': 'in_progress',
      'label': 'Work in Progress',
      'minimum': 50,
    },
    {
      'value': 'completed',
      'label': 'Completed',
      'minimum': 100,
    },
  ];

  @override
  void initState() {
    super.initState();
    fetchActiveJobs();
  }

  @override
  void dispose() {
    titleController.dispose();
    noteController.dispose();
    super.dispose();
  }

  // --------------------------------------------------
  // LOAD PROFESSIONAL JOBS
  // --------------------------------------------------

  Future<void> fetchActiveJobs() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      professionalId = await SessionManager.getUserId();

      if (professionalId == null) {
        throw Exception('Please log in to continue.');
      }

      final uri = Uri.parse(activeJobsUrl).replace(
        queryParameters: {
          'professional_id': professionalId.toString(),
        },
      );

      final response = await http.get(
        uri,
        headers: const {
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception('Server error: ${response.statusCode}');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map || decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['message']?.toString() ??
              'Unable to load bookings.'
              : 'Invalid server response.',
        );
      }

      final List<dynamic> data =
      decoded['data'] is List ? decoded['data'] : [];

      final loaded = data
          .where((item) => item is Map)
          .map<Map<String, dynamic>>(
            (item) => Map<String, dynamic>.from(item),
      )
          .toList();

      if (!mounted) return;

      setState(() {
        jobs = loaded;
        isLoading = false;

        if (selectedJob != null) {
          final selectedId = selectedJob!['id'].toString();

          final updated = jobs.where(
                (job) => job['id'].toString() == selectedId,
          );

          selectedJob = updated.isEmpty ? null : updated.first;
        }
      });
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = 'The server took too long to respond.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // --------------------------------------------------
  // HELPERS
  // --------------------------------------------------

  String valueOf(dynamic value, [String fallback = 'Not provided']) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }

    return value.toString();
  }

  String statusLabel(String status) {
    switch (status) {
      case 'accepted':
        return 'Accepted';
      case 'confirmed':
        return 'Confirmed';
      case 'in_progress':
        return 'Work in Progress';
      case 'completed':
        return 'Completed';
      default:
        return status;
    }
  }

  Color statusColor(String status) {
    switch (status) {
      case 'accepted':
        return Colors.blue;
      case 'confirmed':
        return Colors.deepPurple;
      case 'in_progress':
        return Colors.orange;
      case 'completed':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  int minimumForStatus(String status) {
    final option = statusOptions.firstWhere(
          (item) => item['value'] == status,
    );

    return option['minimum'] as int;
  }

  String formatDate(dynamic value) {
    if (value == null) return 'Not provided';

    try {
      final date = DateTime.parse(value.toString());

      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return value.toString();
    }
  }

  // --------------------------------------------------
  // SELECT BOOKING
  // --------------------------------------------------

  void selectJob(Map<String, dynamic> job) {
    final currentStatus =
    valueOf(job['booking_status'], 'accepted').toLowerCase();

    final currentProgress =
        int.tryParse(job['progress_percent']?.toString() ?? '') ??
            minimumForStatus(currentStatus);

    setState(() {
      selectedJob = job;
      selectedStatus = currentStatus;

      progressPercent = currentProgress
          .clamp(minimumForStatus(currentStatus), 100)
          .toDouble();

      titleController.text = valueOf(
        job['progress_title'],
        currentStatus == 'accepted'
            ? 'Request accepted'
            : statusLabel(currentStatus),
      );

      noteController.clear();
    });

    _showUpdateForm();
  }

  // --------------------------------------------------
  // UPDATE PROGRESS
  // --------------------------------------------------

  Future<void> submitProgress() async {
    if (selectedJob == null) return;

    if (titleController.text.trim().isEmpty) {
      _showMessage('Please enter a progress title.');
      return;
    }

    if (professionalId == null) {
      _showMessage('Professional account not found.');
      return;
    }

    final currentStatus =
    valueOf(selectedJob!['booking_status'], 'accepted');

    final order = {
      'accepted': 1,
      'confirmed': 2,
      'in_progress': 3,
      'completed': 4,
    };

    if ((order[selectedStatus] ?? 0) <
        (order[currentStatus] ?? 0)) {
      _showMessage('You cannot move the booking backwards.');
      return;
    }

    final minimum = minimumForStatus(selectedStatus);

    if (progressPercent < minimum) {
      _showMessage(
        'Progress must be at least $minimum% for this status.',
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final response = await http.post(
        Uri.parse(updateProgressUrl),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'booking_id': selectedJob!['id'].toString(),
          'professional_id': professionalId.toString(),
          'booking_status': selectedStatus,
          'progress_percent': progressPercent.round(),
          'progress_title': titleController.text.trim(),
          'progress_note': noteController.text.trim(),
        }),
      ).timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(response.body);

      if (response.statusCode != 200 ||
          decoded is! Map ||
          decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['message']?.toString() ??
              'Unable to update progress.'
              : 'Invalid server response.',
        );
      }

      if (!mounted) return;

      Navigator.pop(context);

      _showMessage(
        'Job progress updated successfully.',
        success: true,
      );

      await fetchActiveJobs();
    } on TimeoutException {
      _showMessage('Request timed out. Please try again.');
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  void _showMessage(String message, {bool success = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? Colors.green : fundyRed,
      ),
    );
  }

  // --------------------------------------------------
  // MAIN SCREEN
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundyGrey,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: fundyBlack,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Manage Job Progress',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: fetchActiveJobs,
            icon: const Icon(
              Icons.refresh,
              color: fundyRed,
            ),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  // --------------------------------------------------
  // BODY
  // --------------------------------------------------

  Widget _buildBody() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: fundyRed,
        ),
      );
    }

    if (errorMessage.isNotEmpty) {
      return _buildError();
    }

    if (jobs.isEmpty) {
      return _buildEmpty();
    }

    return RefreshIndicator(
      color: fundyRed,
      onRefresh: fetchActiveJobs,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeader(),
          const SizedBox(height: 20),
          const Text(
            'Your Active Bookings',
            style: TextStyle(
              color: fundyBlack,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 12),
          ...jobs.map(_buildJobCard),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // HEADER
  // --------------------------------------------------

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [fundyRed, fundyDarkRed],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'KEEP CLIENTS UPDATED',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Manage your work progress',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Share updates as you complete each job.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.engineering_outlined,
            size: 52,
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // JOB CARD
  // --------------------------------------------------

  Widget _buildJobCard(Map<String, dynamic> job) {
    final status =
    valueOf(job['booking_status'], 'accepted').toLowerCase();

    final progress =
        int.tryParse(job['progress_percent']?.toString() ?? '') ?? 0;

    final color = statusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Booking #${valueOf(job['booking_reference'])}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel(status),
                  style: TextStyle(
                    color: color,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _infoRow(
            Icons.person_outline,
            valueOf(job['client_name'], 'Client'),
          ),
          const SizedBox(height: 7),
          _infoRow(
            Icons.phone_outlined,
            valueOf(job['client_phone']),
          ),
          const SizedBox(height: 7),
          _infoRow(
            Icons.calendar_month_outlined,
            formatDate(job['booking_date']),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Current progress',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 11,
                  ),
                ),
              ),
              Text(
                '$progress%',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress / 100,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 11),
          Text(
            valueOf(job['progress_title'], 'No update yet'),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: status == 'completed'
                  ? null
                  : () => selectJob(job),
              icon: const Icon(Icons.edit_note),
              label: Text(
                status == 'completed'
                    ? 'Job Completed'
                    : 'Update Job Progress',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                disabledForegroundColor: Colors.grey.shade600,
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

  Widget _infoRow(IconData icon, String value) {
    return Row(
      children: [
        Icon(
          icon,
          color: fundyRed,
          size: 16,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // UPDATE FORM
  // --------------------------------------------------

  void _showUpdateForm() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 45,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Update Job Progress',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          color: fundyBlack,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Booking #${valueOf(selectedJob?['booking_reference'])}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 22),

                      const Text(
                        'Booking Status',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),

                      DropdownButtonFormField<String>(
                        value: selectedStatus,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: fundyGrey,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: statusOptions.map((item) {
                          return DropdownMenuItem<String>(
                            value: item['value'] as String,
                            child: Text(
                              item['label'] as String,
                            ),
                          );
                        }).toList(),
                        onChanged: isSaving
                            ? null
                            : (value) {
                          if (value == null) return;

                          final oldStatus = valueOf(
                            selectedJob?['booking_status'],
                            'accepted',
                          );

                          final order = {
                            'accepted': 1,
                            'confirmed': 2,
                            'in_progress': 3,
                            'completed': 4,
                          };

                          if ((order[value] ?? 0) <
                              (order[oldStatus] ?? 0)) {
                            _showMessage(
                              'You cannot move the booking backwards.',
                            );
                            return;
                          }

                          setSheetState(() {
                            selectedStatus = value;

                            final minimum =
                            minimumForStatus(value);

                            if (progressPercent < minimum) {
                              progressPercent =
                                  minimum.toDouble();
                            }

                            titleController.text =
                            value == 'accepted'
                                ? 'Request accepted'
                                : value == 'confirmed'
                                ? 'Booking confirmed'
                                : value == 'in_progress'
                                ? 'Work has started'
                                : 'Job completed';
                          });

                          setState(() {
                            selectedStatus = value;
                            progressPercent =
                                progressPercent;
                          });
                        },
                      ),

                      const SizedBox(height: 20),

                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Work completion',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(
                            '${progressPercent.round()}%',
                            style: const TextStyle(
                              color: fundyRed,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),

                      Slider(
                        value: progressPercent,
                        min: minimumForStatus(selectedStatus).toDouble(),
                        max: 100,
                        divisions: 100 -
                            minimumForStatus(selectedStatus),
                        activeColor: fundyRed,
                        inactiveColor: Colors.grey.shade200,
                        onChanged: isSaving
                            ? null
                            : (value) {
                          setSheetState(() {
                            progressPercent = value;
                          });

                          setState(() {
                            progressPercent = value;
                          });
                        },
                      ),

                      const SizedBox(height: 15),

                      const Text(
                        'Progress title',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),

                      TextField(
                        controller: titleController,
                        maxLength: 150,
                        decoration: InputDecoration(
                          hintText: 'e.g. Installing equipment',
                          filled: true,
                          fillColor: fundyGrey,
                          counterText: '',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),

                      const SizedBox(height: 15),

                      const Text(
                        'Progress description',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),

                      TextField(
                        controller: noteController,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText:
                          'Tell the client what you have done so far...',
                          filled: true,
                          fillColor: fundyGrey,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : submitProgress,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: fundyRed,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              vertical: 15,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: isSaving
                              ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                              : const Text(
                            'Publish Progress Update',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // --------------------------------------------------
  // EMPTY STATE
  // --------------------------------------------------

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.work_outline,
              color: fundyRed,
              size: 65,
            ),
            const SizedBox(height: 15),
            const Text(
              'No Active Jobs',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Accepted and confirmed bookings will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: fetchActiveJobs,
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
              ),
              child: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // ERROR STATE
  // --------------------------------------------------

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: fundyRed,
              size: 50,
            ),
            const SizedBox(height: 12),
            Text(
              errorMessage,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: fetchActiveJobs,
              style: ElevatedButton.styleFrom(
                backgroundColor: fundyRed,
                foregroundColor: Colors.white,
              ),
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}