import 'package:flutter/material.dart';
import '../../core/constants/app_styles.dart';

class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text("Committee Schedule", style: AppStyles.headlineSmall),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
             _buildSummaryCard(),
             const SizedBox(height: 24),
             ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 15,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                   return _buildScheduleTile(index + 1);
                },
             ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.surfaceHighest, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Month 4 of 15", style: AppStyles.labelSmall),
          const SizedBox(height: 8),
          Text("Active Committee", style: AppStyles.displayLarge.copyWith(fontSize: 24)),
          const SizedBox(height: 12),
          Text("Current Pool: 300,000 PKR", style: AppStyles.bodyMedium.copyWith(color: AppColors.accentEmerald, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildScheduleTile(int month) {
    bool isCompleted = month < 4;
    bool isActive = month == 4;
    bool isUserTurn = month == 12;

    return Container(
       padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
       decoration: BoxDecoration(
         color: isActive ? AppColors.primaryIndigo.withValues(alpha: 0.1) : AppColors.surfaceContainer,
         borderRadius: BorderRadius.circular(16),
         border: Border.all(
           color: isActive ? AppColors.primaryIndigo : (isUserTurn ? AppColors.secondaryViolet : AppColors.surfaceHighest),
           width: 1.5,
         ),
       ),
       child: Row(
         children: [
           Column(
             mainAxisAlignment: MainAxisAlignment.center,
             children: [
                Text("Month", style: AppStyles.labelSmall.copyWith(fontSize: 10)),
                Text("$month", style: AppStyles.headlineSmall.copyWith(color: isActive ? AppColors.primaryIndigo : AppColors.onSurface)),
             ],
           ),
           const SizedBox(width: 24),
           Expanded(
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Text("Member Payout", style: AppStyles.labelSmall),
                 Text("Alice Smith", style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold)), // Placeholder
               ],
             ),
           ),
           if (isUserTurn) 
              Container(
                 padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                 decoration: BoxDecoration(
                   color: AppColors.secondaryViolet,
                   borderRadius: BorderRadius.circular(8),
                 ),
                 child: Text("YOU", style: AppStyles.labelSmall.copyWith(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10)),
              ),
           const SizedBox(width: 12),
           _buildStatusIndicator(isCompleted, isActive),
         ],
       ),
    );
  }

  Widget _buildStatusIndicator(bool completed, bool active) {
     if (completed) return const Icon(Icons.check_circle, color: AppColors.accentEmerald, size: 20);
     if (active) {
       return Container(
        padding: const EdgeInsets.all(4),
        decoration: const BoxDecoration(color: AppColors.primaryIndigo, shape: BoxShape.circle),
        child: const Icon(Icons.play_arrow, color: Colors.white, size: 12),
     );
     }
     return const Icon(Icons.circle_outlined, color: AppColors.surfaceHighest, size: 20);
  }
}
