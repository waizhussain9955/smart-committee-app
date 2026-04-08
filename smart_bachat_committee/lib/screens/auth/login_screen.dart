import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_styles.dart';
import '../../core/services/auth_service.dart';
import '../../providers/user_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _isPasswordVisible = false;

  void _login() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showError("Please enter your credentials");
      return;
    }
    setState(() => _isLoading = true);
    final authService = Provider.of<AuthService>(context, listen: false);
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    
    final error = await authService.signInWithEmail(_emailController.text.trim(), _passwordController.text);
    
    if (error != null) {
      setState(() => _isLoading = false);
      _showError(error);
      return;
    }

    await userProvider.refreshUser();
    if (mounted) setState(() => _isLoading = false);

    if (userProvider.user == null) {
       _showError("Could not retrieve account details");
       await authService.signOut();
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: AppColors.accentRed,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              _buildBrandIdentity(),
              const SizedBox(height: 40),
              Text("Welcome Back", style: AppStyles.displayLarge),
              const SizedBox(height: 8),
              Text("Manage your savings and tracks with ease.", style: AppStyles.labelSmall.copyWith(fontSize: 14)),
              const SizedBox(height: 40),
              _buildInputField(
                controller: _emailController,
                label: "Email Address",
                icon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 20),
              _buildInputField(
                controller: _passwordController,
                label: "Password",
                icon: Icons.lock_outline_rounded,
                isObscure: !_isPasswordVisible,
                suffixIcon: IconButton(
                  icon: Icon(_isPasswordVisible ? Icons.visibility_off : Icons.visibility, color: AppColors.onSurfaceVariant, size: 20),
                  onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {},
                  child: const Text("Forgot Password?", style: TextStyle(color: AppColors.primaryIndigo, fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              ),
              const SizedBox(height: 24),
              _buildPrimaryButton(onTap: _login, text: "Sign In"),
              const SizedBox(height: 24),
              _buildSignUpLink(),
              const SizedBox(height: 32),
              _buildDivider(),
              const SizedBox(height: 32),
              _buildGoogleButton(
                onTap: () async {
                   setState(() => _isLoading = true);
                   final error = await authService.signInWithGoogle();
                   if (mounted) setState(() => _isLoading = false);
                   if (error != null) _showError(error);
                },
              ),
              const SizedBox(height: 48),
              _buildDevReset(authService),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrandIdentity() {
    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            gradient: AppStyles.primaryGradient,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(color: AppColors.primaryIndigo.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))
            ],
          ),
          child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 16),
        Text("Smart Bachat", style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primaryIndigo, letterSpacing: -0.5)),
      ],
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isObscure = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.onSurface)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))
            ],
          ),
          child: TextField(
            controller: controller,
            obscureText: isObscure,
            keyboardType: keyboardType,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: AppColors.primaryIndigo.withValues(alpha: 0.4), size: 20),
              suffixIcon: suffixIcon,
              hintText: "Enter $label",
              hintStyle: TextStyle(color: AppColors.onSurfaceVariant.withValues(alpha: 0.5), fontSize: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.surfaceHighest, width: 1.5)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.surfaceHighest, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.primaryIndigo, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryButton({required VoidCallback onTap, required String text}) {
    return ElevatedButton(
      onPressed: _isLoading ? null : onTap,
      style: ElevatedButton.styleFrom(
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 8,
        shadowColor: AppColors.primaryIndigo.withValues(alpha: 0.4),
      ),
      child: Ink(
        decoration: BoxDecoration(
          gradient: AppStyles.primaryGradient,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Container(
          width: double.infinity,
          height: 60,
          alignment: Alignment.center,
          child: _isLoading
              ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
              : Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        ),
      ),
    );
  }

  Widget _buildSignUpLink() {
    return Center(
      child: TextButton(
        onPressed: () => Navigator.pushNamed(context, '/signup'),
        child: RichText(
          text: TextSpan(
            text: "New here? ",
            style: AppStyles.labelSmall.copyWith(fontSize: 14),
            children: const [
              TextSpan(text: "Create an Account", style: TextStyle(color: AppColors.primaryIndigo, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        Expanded(child: Divider(color: AppColors.surfaceHighest, thickness: 1.5)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Text("Secure Sign In", style: AppStyles.labelSmall.copyWith(fontWeight: FontWeight.bold, fontSize: 11)),
        ),
        Expanded(child: Divider(color: AppColors.surfaceHighest, thickness: 1.5)),
      ],
    );
  }

  Widget _buildGoogleButton({required VoidCallback onTap}) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        side: const BorderSide(color: AppColors.surfaceHighest, width: 1.5),
        backgroundColor: Colors.white,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.g_mobiledata_rounded, size: 32, color: AppColors.accentAzure),
          const SizedBox(width: 8),
          Text("Continue with Google", style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildDevReset(AuthService authService) {
    return Center(
      child: Opacity(
        opacity: 0.4,
        child: TextButton(
          onPressed: () async {
            setState(() => _isLoading = true);
            await authService.seedRequestedUsers();
            if (mounted) setState(() => _isLoading = false);
          },
          child: const Text("Dev Only: System Reset", style: TextStyle(fontSize: 10, color: AppColors.onSurfaceVariant)),
        ),
      ),
    );
  }
}
