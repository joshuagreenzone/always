import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class DeliveryCheckoutProgress extends StatelessWidget {
  final int step;
  const DeliveryCheckoutProgress({super.key, required this.step});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0)
            Expanded(child: Container(height: 2, color: AppColors.border)),
          Expanded(
            flex: 2,
            child: Column(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: i <= step
                      ? AppColors.primary
                      : AppColors.border,
                  child: i < step
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: i == step
                                ? Colors.white
                                : AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                ),
                const SizedBox(height: 6),
                Text(
                  ['Review', 'Payment', 'Acknowledge'][i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: i == step
                        ? AppColors.primary
                        : AppColors.textSecondary,
                    fontWeight: i == step ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class DeliveryCheckoutCard extends StatelessWidget {
  final Widget child;
  const DeliveryCheckoutCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  );
}
