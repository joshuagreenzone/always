import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_sizes.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

import '../login/login_screen.dart';
import '../refill/refill_history_screen.dart';
import '../refill/refill_screen.dart';
import '../refill/refilled_bottles_screen.dart';

import 'bottle_registration_screen.dart';
import 'dispenser_registration_screen.dart';
import '../rider/dispenser_scan_screen.dart';

class StationWorkerHomeScreen extends StatelessWidget {
  final Account account;

  const StationWorkerHomeScreen({super.key, required this.account});

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.radiusLg),
          ),
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                ),
              ),
              onPressed: () async {
                await AuthService().logout();
                if (!context.mounted || !dialogContext.mounted) return;
                Navigator.pop(dialogContext);

                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              },
              child: const Text(
                'Logout',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: CustomScrollView(
        slivers: [
          // --------------------------------------------------
          // HERO HEADER
          // --------------------------------------------------

          SliverToBoxAdapter(
            child: _HeroHeader(
              name: account.accName,
              onLogout: () {
                _showLogoutDialog(context);
              },
            ),
          ),

          // --------------------------------------------------
          // QUICK ACTIONS
          // --------------------------------------------------
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPadding,
              AppSpacing.md,
              AppSizes.screenPadding,
              AppSizes.screenPadding,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Padding(
                  padding: const EdgeInsets.only(
                    left: 4.0,
                    bottom: AppSpacing.md,
                  ),
                  child: Text(
                    'Quick actions',
                    style: AppTextStyles.title.copyWith(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E293B),
                      fontSize: 18,
                    ),
                  ),
                ),

                // --------------------------------------------------
                // REFILL
                // --------------------------------------------------
                _DashboardCard(
                  icon: Icons.water_drop_rounded,
                  iconColor: const Color(0xFF0284C7),
                  title: 'Refill',
                  description: 'Scan and register a refilled bottle.',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RefillScreen(account: account),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                _DashboardCard(
                  icon: Icons.qr_code_scanner,
                  iconColor: const Color(0xFF0E7490),
                  title: 'Dispensers',
                  description: 'Scan dispenser returns and maintenance.',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DispenserScanScreen(account: account),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // --------------------------------------------------
                // CURRENT REFILLED BOTTLES
                // --------------------------------------------------
                _DashboardCard(
                  icon: Icons.format_list_bulleted_rounded,
                  iconColor: const Color(0xFFD97706),
                  title: 'Ready for Loading',
                  description: 'View bottles currently ready for delivery.',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RefilledBottlesScreen(),
                      ),
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.md),

                // --------------------------------------------------
                // REFILL HISTORY
                // --------------------------------------------------
                _DashboardCard(
                  icon: Icons.history_rounded,
                  iconColor: const Color(0xFF6366F1),
                  title: 'Refill History',
                  description: 'View all previous refill records.',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RefillHistoryScreen(),
                      ),
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.md),

                // --------------------------------------------------
                // BOTTLE REGISTRATION
                // --------------------------------------------------
                _DashboardCard(
                  icon: Icons.qr_code_scanner_rounded,
                  iconColor: const Color(0xFF059669),
                  title: 'Bottle Registration',
                  description: 'Register bottles using their legacy QR codes.',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            BottleRegistrationScreen(account: account),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                _DashboardCard(
                  icon: Icons.qr_code_scanner_rounded,
                  iconColor: const Color(0xFF0E7490),
                  title: 'Dispenser Registration',
                  description:
                      'Scan a dispenser QR code and enter its details.',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          DispenserRegistrationScreen(account: account),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

// ==================================================================
// HERO HEADER
// ==================================================================

class _HeroHeader extends StatefulWidget {
  final String name;
  final VoidCallback onLogout;

  const _HeroHeader({required this.name, required this.onLogout});

  @override
  State<_HeroHeader> createState() => _HeroHeaderState();
}

class _HeroHeaderState extends State<_HeroHeader>
    with SingleTickerProviderStateMixin {
  AnimationController? _waveController;

  @override
  void initState() {
    super.initState();

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _waveController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_waveController == null) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: _waveController!,
      builder: (context, child) {
        return Stack(
          children: [
            // --------------------------------------------------
            // BACKGROUND WAVE
            // --------------------------------------------------

            ClipPath(
              clipper: DynamicWaveClipper(
                animationValue: _waveController!.value,
                waveFrequency: 1.2,
                waveHeight: 16.0,
                phaseOffset: 0.5,
              ),
              child: Container(
                height: 310,
                color: const Color(0xFF0284C7).withValues(alpha: 0.35),
              ),
            ),

            // --------------------------------------------------
            // FOREGROUND WAVE
            // --------------------------------------------------
            ClipPath(
              clipper: DynamicWaveClipper(
                animationValue: _waveController!.value,
                waveFrequency: 1.0,
                waveHeight: 20.0,
                phaseOffset: 0.0,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.heroGradient,
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSizes.screenPadding,
                      AppSpacing.sm,
                      AppSizes.screenPadding,
                      AppSpacing.xl * 2.5,
                    ),
                    child: Column(
                      children: [
                        // --------------------------------------------------
                        // LOGOUT
                        // --------------------------------------------------

                        Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.18,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.logout_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                            tooltip: 'Logout',
                            onPressed: widget.onLogout,
                          ),
                        ),

                        const SizedBox(height: 4),

                        // --------------------------------------------------
                        // LOGO
                        // --------------------------------------------------
                        Container(
                          width: 88,
                          height: 88,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/images/logo.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // --------------------------------------------------
                        // WELCOME
                        // --------------------------------------------------
                        Text(
                          'Welcome, ${widget.name}',
                          style: AppTextStyles.headline.copyWith(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),

                        const SizedBox(height: 8),

                        // --------------------------------------------------
                        // ROLE
                        // --------------------------------------------------
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(
                              AppSizes.radiusPill,
                            ),
                          ),
                          child: Text(
                            'Station Worker',
                            style: AppTextStyles.label.copyWith(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ==================================================================
// WAVE CLIPPER
// ==================================================================

class DynamicWaveClipper extends CustomClipper<Path> {
  final double animationValue;
  final double waveFrequency;
  final double waveHeight;
  final double phaseOffset;

  DynamicWaveClipper({
    required this.animationValue,
    this.waveFrequency = 1.0,
    this.waveHeight = 20.0,
    this.phaseOffset = 0.0,
  });

  @override
  Path getClip(Size size) {
    final path = Path();

    path.lineTo(0, size.height - 35);

    for (double i = 0; i <= size.width; i++) {
      final double relativeX = i / size.width;

      final double y =
          size.height -
          35 +
          math.sin(
                (relativeX * waveFrequency * 2 * math.pi) +
                    (animationValue * 2 * math.pi) +
                    phaseOffset,
              ) *
              waveHeight;

      path.lineTo(i, y);
    }

    path.lineTo(size.width, 0);

    path.close();

    return path;
  }

  @override
  bool shouldReclip(covariant DynamicWaveClipper oldDelegate) {
    return true;
  }
}

// ==================================================================
// DASHBOARD CARD
// ==================================================================

class _DashboardCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _DashboardCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: iconColor.withValues(alpha: 0.3), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: iconColor.withValues(alpha: 0.12),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                // --------------------------------------------------
                // ICON
                // --------------------------------------------------

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: iconColor, size: 26),
                ),

                const SizedBox(width: AppSpacing.md),

                // --------------------------------------------------
                // TEXT
                // --------------------------------------------------
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.dashboardTitle.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: const Color(0xFF1E293B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 4),

                      Text(
                        description,
                        style: AppTextStyles.dashboardDescription.copyWith(
                          fontSize: 13,
                          height: 1.3,
                          color: const Color(0xFF64748B),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: AppSpacing.sm),

                // --------------------------------------------------
                // CHEVRON
                // --------------------------------------------------
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: Color(0xFF64748B),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
