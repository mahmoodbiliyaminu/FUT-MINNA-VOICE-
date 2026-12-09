import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import 'home_screen.dart';

class SetupScreen extends StatefulWidget {
  final UserProfile? existingProfile;

  const SetupScreen({super.key, this.existingProfile});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  static const Color _futGreen = Color(0xFF006400);

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _matricController;
  late String _selectedDept;
  late String _selectedHostel;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.existingProfile?.fullName ?? '');
    _matricController =
        TextEditingController(text: widget.existingProfile?.matricNo ?? '');
    _selectedDept = widget.existingProfile?.department ??
        UserProfile.departments.first;
    _selectedHostel = widget.existingProfile?.hostelCampus ??
        UserProfile.hostels.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _matricController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final profile = UserProfile(
      fullName: _nameController.text.trim(),
      matricNo: _matricController.text.trim().toUpperCase(),
      department: _selectedDept,
      hostelCampus: _selectedHostel,
    );

    await UserProfile.save(profile);
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HomeScreen(profile: profile),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F4),
      appBar: AppBar(
        backgroundColor: _futGreen,
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'FUT Minna Voice',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
            ),
            Text(
              'Offline • No Data • No Airtime',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFFE082)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.wifi_off_rounded, color: Color(0xFF8D6E00)),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Set up your student identity for peer-to-peer mesh discovery in lecture halls and hostels.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF5D4037),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    hintText: 'e.g. Bili Mahmood',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Please enter your full name'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _matricController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Matric No',
                    hintText: 'e.g. U21TT1234',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Please enter your matric number'
                      : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _selectedDept,
                  decoration: const InputDecoration(
                    labelText: 'Department',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: Icon(Icons.school_outlined),
                  ),
                  items: UserProfile.departments
                      .map(
                        (dept) => DropdownMenuItem(
                          value: dept,
                          child: Text(dept),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedDept = val);
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _selectedHostel,
                  decoration: const InputDecoration(
                    labelText: 'Hostel / Campus',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: Icon(Icons.apartment_outlined),
                  ),
                  items: UserProfile.hostels
                      .map(
                        (hostel) => DropdownMenuItem(
                          value: hostel,
                          child: Text(hostel),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedHostel = val);
                  },
                ),
                const SizedBox(height: 28),
                ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _futGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.save_rounded),
                  label: Text(
                    _isSaving ? 'Saving Profile...' : 'Save Profile',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
