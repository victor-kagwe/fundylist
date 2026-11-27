import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../sessionmanager.dart';

const Color fundyRed = Color(0xFFE53935);
const Color fundyDarkRed = Color(0xFFC90012);
const Color fundyBlack = Color(0xFF171717);
const Color fundyGrey = Color(0xFFF5F5F5);

class MyServicesPage extends StatefulWidget {
  const MyServicesPage({super.key});

  @override
  State<MyServicesPage> createState() => _MyServicesPageState();
}

class _MyServicesPageState extends State<MyServicesPage> {
  static const String apiUrl =
      'https://hirabe.com/fundylist/professionalSkills.php';

  final TextEditingController portfolioController = TextEditingController();

  int? professionalId;
  int? selectedServiceId;

  String selectedServiceName = '';
  String savedServiceName = '';

  List<Map<String, dynamic>> services = [];
  List<Map<String, dynamic>> skills = [];

  Set<int> selectedSkillIds = {};
  Set<int> savedSkillIds = {};

  bool isLoading = true;
  bool isSaving = false;
  bool isEditing = false;

  @override
  void initState() {
    super.initState();
    loadPage();
  }

  @override
  void dispose() {
    portfolioController.dispose();
    super.dispose();
  }

  int? parseId(dynamic value) {
    if (value == null) return null;
    return int.tryParse(value.toString());
  }

  Future<Map<String, dynamic>> postApi(
      Map<String, dynamic> data,
      ) async {
    final response = await http
        .post(
      Uri.parse(apiUrl),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode(data),
    )
        .timeout(const Duration(seconds: 30));

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid response from server.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        decoded['message']?.toString() ?? 'Server request failed.',
      );
    }

    if (decoded['success'] != true) {
      throw Exception(
        decoded['message']?.toString() ?? 'Request failed.',
      );
    }

    return decoded;
  }

  Future<void> loadPage() async {
    setState(() => isLoading = true);

    try {
      final id = await SessionManager.getUserId();

      professionalId = parseId(id);

      if (professionalId == null || professionalId! <= 0) {
        throw Exception('Please log in again to manage your services.');
      }

      await loadAvailableServices();
      await loadSavedService();
    } catch (e) {
      if (mounted) {
        showMessage(e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> loadAvailableServices() async {
    final result = await postApi({
      'action': 'available',
      'professional_id': professionalId,
    });

    final List<dynamic> serviceData = result['services'] ?? [];

    services = serviceData
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> loadSavedService() async {
    final result = await postApi({
      'action': 'fetch',
      'professional_id': professionalId,
    });

    final saved = result['service'];

    if (saved == null) {
      selectedServiceId = null;
      selectedServiceName = '';
      savedServiceName = '';
      selectedSkillIds.clear();
      savedSkillIds.clear();
      portfolioController.clear();
      skills.clear();
      isEditing = true;
      return;
    }

    selectedServiceId = parseId(saved['id']);
    selectedServiceName = saved['name']?.toString() ?? '';
    savedServiceName = selectedServiceName;

    final List<dynamic> skillData = result['skills'] ?? [];

    savedSkillIds = skillData
        .map((item) => parseId(item['id']))
        .whereType<int>()
        .toSet();

    selectedSkillIds = Set<int>.from(savedSkillIds);

    portfolioController.text = result['portfolio']?.toString() ?? '';

    if (selectedServiceId != null) {
      await loadSkills(selectedServiceId!);
    }

    isEditing = false;
  }

  Future<void> loadSkills(int serviceId) async {
    final result = await postApi({
      'action': 'available',
      'service_id': serviceId,
      'professional_id': professionalId,
    });

    final List<dynamic> skillData = result['skills'] ?? [];

    if (!mounted) return;

    setState(() {
      skills = skillData
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      final validIds = skills
          .map((item) => parseId(item['id']))
          .whereType<int>()
          .toSet();

      selectedSkillIds.removeWhere((id) => !validIds.contains(id));
    });
  }

  Future<void> onServiceChanged(int? serviceId) async {
    if (serviceId == null) return;

    final service = services.firstWhere(
          (item) => parseId(item['id']) == serviceId,
      orElse: () => {},
    );

    setState(() {
      selectedServiceId = serviceId;
      selectedServiceName = service['name']?.toString() ?? '';
      selectedSkillIds.clear();
      skills.clear();
    });

    try {
      await loadSkills(serviceId);
    } catch (e) {
      if (mounted) {
        showMessage(
          e.toString().replaceFirst('Exception: ', ''),
          error: true,
        );
      }
    }
  }

  void toggleSkill(int skillId, bool checked) {
    setState(() {
      if (checked) {
        selectedSkillIds.add(skillId);
      } else {
        selectedSkillIds.remove(skillId);
      }
    });
  }

  Future<void> saveServices() async {
    if (professionalId == null) return;

    if (selectedServiceId == null) {
      showMessage('Please select a service.', error: true);
      return;
    }

    if (selectedSkillIds.isEmpty) {
      showMessage('Please select at least one skill.', error: true);
      return;
    }

    setState(() => isSaving = true);

    try {
      final result = await postApi({
        'action': 'save',
        'professional_id': professionalId,
        'service_id': selectedServiceId,
        'skill_ids': selectedSkillIds.toList(),
        'portfolio': portfolioController.text.trim(),
      });

      await loadSavedService();

      if (!mounted) return;

      setState(() {
        isEditing = false;
      });

      showMessage(
        result['message']?.toString() ??
            'Your service and skills have been saved.',
      );
    } catch (e) {
      if (mounted) {
        showMessage(
          e.toString().replaceFirst('Exception: ', ''),
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Future<void> removeServices() async {
    if (professionalId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove service'),
        content: const Text(
          'Are you sure you want to remove your registered service and all its selected skills?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: fundyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => isSaving = true);

    try {
      final result = await postApi({
        'action': 'remove',
        'professional_id': professionalId,
      });

      setState(() {
        selectedServiceId = null;
        selectedServiceName = '';
        savedServiceName = '';
        selectedSkillIds.clear();
        savedSkillIds.clear();
        skills.clear();
        portfolioController.clear();
        isEditing = true;
      });

      showMessage(
        result['message']?.toString() ?? 'Service removed successfully.',
      );
    } catch (e) {
      if (mounted) {
        showMessage(
          e.toString().replaceFirst('Exception: ', ''),
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  void startEditing() {
    setState(() {
      isEditing = true;
      selectedSkillIds = Set<int>.from(savedSkillIds);
    });
  }

  void cancelEditing() {
    setState(() {
      selectedServiceId = savedSkillIds.isEmpty
          ? null
          : selectedServiceId;

      selectedSkillIds = Set<int>.from(savedSkillIds);
      selectedServiceName = savedServiceName;
      isEditing = false;
    });
  }

  void showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? fundyDarkRed : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget sectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: fundyBlack,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ],
    );
  }

  Widget buildSavedView() {
    final selectedSkills = skills
        .where((item) => savedSkillIds.contains(parseId(item['id'])))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: fundyRed.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: fundyRed.withValues(alpha: 0.18),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: fundyRed.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.home_repair_service,
                  color: fundyRed,
                  size: 27,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Registered service',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      savedServiceName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: fundyBlack,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        sectionTitle(
          'My skills',
          subtitle: 'Skills you offer under this service',
        ),
        const SizedBox(height: 12),
        if (selectedSkills.isEmpty)
          const Text('No skills registered.')
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: selectedSkills.map((skill) {
              return Chip(
                avatar: const Icon(
                  Icons.check_circle,
                  size: 17,
                  color: fundyRed,
                ),
                label: Text(skill['name']?.toString() ?? ''),
                backgroundColor: fundyGrey,
                side: BorderSide.none,
              );
            }).toList(),
          ),
        if (portfolioController.text.trim().isNotEmpty) ...[
          const SizedBox(height: 22),
          sectionTitle('Portfolio / Additional details'),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: fundyGrey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(portfolioController.text),
          ),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: isSaving ? null : startEditing,
                icon: const Icon(Icons.edit),
                label: const Text('Edit service'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            IconButton(
              tooltip: 'Remove service',
              onPressed: isSaving ? null : removeServices,
              icon: const Icon(Icons.delete_outline, color: fundyRed),
              style: IconButton.styleFrom(
                backgroundColor: fundyRed.withValues(alpha: 0.08),
                padding: const EdgeInsets.all(14),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget buildEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionTitle(
          'Choose your service',
          subtitle: 'You can register one main service.',
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<int>(
          value: selectedServiceId,
          isExpanded: true,
          decoration: InputDecoration(
            prefixIcon: const Icon(
              Icons.home_repair_service,
              color: fundyRed,
            ),
            hintText: 'Select a service',
            filled: true,
            fillColor: fundyGrey,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          items: services.map((service) {
            final id = parseId(service['id']);

            return DropdownMenuItem<int>(
              value: id,
              child: Text(service['name']?.toString() ?? ''),
            );
          }).toList(),
          onChanged: isSaving ? null : onServiceChanged,
        ),
        const SizedBox(height: 24),
        sectionTitle(
          'Select your skills',
          subtitle: 'Select all the skills you can provide.',
        ),
        const SizedBox(height: 10),
        if (selectedServiceId == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: fundyGrey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Select a service first to view its available skills.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          )
        else if (skills.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: fundyGrey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'No skills are available under this service.',
              textAlign: TextAlign.center,
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: fundyGrey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: skills.map((skill) {
                final skillId = parseId(skill['id']);

                if (skillId == null) return const SizedBox.shrink();

                return CheckboxListTile(
                  value: selectedSkillIds.contains(skillId),
                  onChanged: isSaving
                      ? null
                      : (checked) =>
                      toggleSkill(skillId, checked ?? false),
                  activeColor: fundyRed,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    skill['name']?.toString() ?? '',
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  dense: true,
                );
              }).toList(),
            ),
          ),
        const SizedBox(height: 22),
        sectionTitle(
          'Portfolio / Additional details',
          subtitle: 'Describe your experience or examples of your work (optional).',
        ),
        const SizedBox(height: 10),
        TextField(
          controller: portfolioController,
          maxLines: 4,
          enabled: !isSaving,
          decoration: InputDecoration(
            hintText: 'Describe your experience, previous work or portfolio...',
            filled: true,
            fillColor: fundyGrey,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: isSaving ? null : saveServices,
                icon: isSaving
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(Icons.save),
                label: Text(isSaving ? 'Saving...' : 'Save service'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: fundyRed,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            if (savedSkillIds.isNotEmpty) ...[
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: isSaving ? null : cancelEditing,
                style: OutlinedButton.styleFrom(
                  foregroundColor: fundyBlack,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                child: const Text('Cancel'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasSavedService = savedSkillIds.isNotEmpty && !isEditing;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'My Services',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: fundyRed,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: isLoading ? null : loadPage,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(color: fundyRed),
      )
          : RefreshIndicator(
        color: fundyRed,
        onRefresh: loadPage,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [fundyRed, fundyDarkRed],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.engineering,
                    color: Colors.white,
                    size: 36,
                  ),
                  SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Professional services',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Register one service and choose all the skills you offer.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: hasSavedService
                  ? buildSavedView()
                  : buildEditor(),
            ),
          ],
        ),
      ),
    );
  }
}