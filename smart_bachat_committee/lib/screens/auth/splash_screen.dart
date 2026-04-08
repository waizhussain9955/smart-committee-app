import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import '../../core/constants/app_styles.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                gradient: AppStyles.primaryGradient,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: AppColors.primaryIndigo.withValues(alpha: 0.2), blurRadius: 30, offset: const Offset(0, 15))
                ],
              ),
              child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 48),
            ),
            const SizedBox(height: 32),
            Text("Smart Bachat", style: GoogleFonts.outfit(fontSize: 32, fontWeight: FontWeight.bold, color: AppColors.primaryIndigo, letterSpacing: -1)),
            const SizedBox(height: 8),
            Text("ELEVATE YOUR SAVINGS", style: AppStyles.labelSmall.copyWith(letterSpacing: 2, fontWeight: FontWeight.w800, fontSize: 10, color: AppColors.primaryIndigo.withValues(alpha: 0.5))),
            const SizedBox(height: 60),
            const SpinKitThreeBounce(color: AppColors.primaryIndigo, size: 24),
          ],
        ),
      ),
    );
  }
}
