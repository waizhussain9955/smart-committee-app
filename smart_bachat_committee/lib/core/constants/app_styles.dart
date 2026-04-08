import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Primary Fintech Colors
  static const Color primaryIndigo = Color(0xFF1E1B4B); // Deep Navy
  static const Color secondaryViolet = Color(0xFF4338CA); // Indigo
  
  // Semantic Accents
  static const Color accentEmerald = Color(0xFF10B981); // Success
  static const Color accentGold = Color(0xFFF59E0B); // Pending/Warning
  static const Color accentRed = Color(0xFFEF4444); // Error/Danger
  static const Color accentAzure = Color(0xFF3B82F6); // Info
  
  // Background & Surfaces
  static const Color background = Color(0xFFF8FAFC); // Clean slate background
  static const Color surface = Color(0xFFFFFFFF); // Pure white
  static const Color surfaceContainer = Color(0xFFFFFFFF);
  static const Color surfaceHigh = Color(0xFFF1F5F9); 
  static const Color surfaceHighest = Color(0xFFE2E8F0);
  
  // Text & Typography
  static const Color onSurface = Color(0xFF0F172A); // Midnight Slate
  static const Color onSurfaceVariant = Color(0xFF64748B); // Cool Grey
}

class AppStyles {
  // Brand Gradient
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [AppColors.primaryIndigo, AppColors.secondaryViolet],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Soft Premium Elevated Card
  static BoxDecoration glassCard = BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(20),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF0F172A).withValues(alpha: 0.05),
        offset: const Offset(0, 8),
        blurRadius: 24,
      ),
      BoxShadow(
        color: const Color(0xFF0F172A).withValues(alpha: 0.02),
        offset: const Offset(0, 2),
        blurRadius: 4,
      )
    ],
  );

  // Interaction-focused Card (e.g., for list items)
  static BoxDecoration interactiveCard = BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: AppColors.surfaceHighest, width: 1.5),
  );

  // Typography
  static TextStyle displayLarge = GoogleFonts.inter(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    color: AppColors.onSurface,
    letterSpacing: -0.8,
  );

  static TextStyle headlineSmall = GoogleFonts.inter(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.onSurface,
    letterSpacing: -0.2,
  );

  static TextStyle bodyMedium = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.onSurface,
  );

  static TextStyle labelSmall = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.onSurfaceVariant,
  );
}
