import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_theme.dart';
import 'complaints_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  Future<void> _register() async {
    if (_nameCtrl.text.trim().isEmpty ||
        _phoneCtrl.text.trim().length < 8 ||
        _passCtrl.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter name, valid phone, and 8+ char password')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      // 1. Register user
      await ApiClient.dio.post(
        '/api/v1/auth/register',
        data: {
          'full_name': _nameCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
          'password': _passCtrl.text,
          'role': 'RESIDENT',
        },
      );

      // 2. Auto-login
      final loginRes = await ApiClient.dio.post(
        '/api/v1/auth/login',
        data: {
          'username': _phoneCtrl.text.trim(),
          'password': _passCtrl.text,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      await ApiClient.saveToken(loginRes.data['access_token']);

      // 3. Auto-create their first property so they can raise complaints immediately
      await ApiClient.dio.post(
        '/api/v1/properties',
        data: {
          'unit_number': _unitCtrl.text.trim().isEmpty ? 'A-101' : _unitCtrl.text.trim(),
          'building_block': 'Main Block',
          'address_line': _addressCtrl.text.trim().isEmpty
              ? 'Default Residence'
              : _addressCtrl.text.trim(),
        },
      );

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const ComplaintsScreen()),
          (_) => false,
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            content: Text('Sign up failed: ${e.response?.data ?? e.message}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Join HomeCare CMS', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Set up your resident profile and flat details', style: TextStyle(fontSize: 13, color: AppTheme.textMuted)),
              const SizedBox(height: 20),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email (Optional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Password (min 8 chars) *',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              const Text('Property Details', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textMuted)),
              const SizedBox(height: 10),
              TextField(
                controller: _unitCtrl,
                decoration: const InputDecoration(labelText: 'Flat / Unit Number (e.g. A-402)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _addressCtrl,
                decoration: const InputDecoration(labelText: 'Building / Address', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _loading ? null : _register,
                child: _loading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Create Account & Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
