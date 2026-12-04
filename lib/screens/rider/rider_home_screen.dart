import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_sizes.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../login/login_screen.dart';
import '../refill/refill_screen.dart';

import 'assigned_orders_screen.dart';
import 'pickup_scan_screen.dart';
import 'transaction_history_screen.dart';
import 'pending_payments_screen.dart';
import 'rider_shift_screen.dart';
import 'vehicle_scan_screen.dart';
import 'dispenser_scan_screen.dart';

class RiderHomeScreen extends StatelessWidget {
  final Account account;

  const RiderHomeScreen({super.key, required this.account});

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
              onPressed: () => Navigator.pop(dialogContext),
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
    final headerKey = GlobalKey<_HeroHeaderState>();
    double? startY;
    int? activePointer;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: Listener(
        onPointerDown: (event) {
          if (activePointer == null) {
            activePointer = event.pointer;
            startY = event.position.dy;
          }
        },
        onPointerUp: (event) {
          if (event.pointer != activePointer) return;
          if (startY != null && event.position.dy - startY! > 60) {
            headerKey.currentState?.refresh();
          }
          activePointer = null;
          startY = null;
        },
        onPointerCancel: (event) {
          if (event.pointer == activePointer) {
            activePointer = null;
            startY = null;
          }
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _HeroHeader(
                key: headerKey,
                name: account.accName,
                accId: account.accId,
                onLogout: () => _showLogoutDialog(context),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.screenPadding,
                AppSpacing.md,
                AppSizes.screenPadding,
                AppSizes.screenPadding,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const _SectionLabel('TRIP FLOW'),
                  const SizedBox(height: AppSpacing.md),
                  _CardGrid(
                    children: [
                      _DashboardCard(
                        icon: Icons.inventory_2_outlined,
                        iconColor: const Color(0xFF0284C7),
                        title: 'Load for Delivery',
                        description:
                            'Scan ready bottles into your delivery vehicle.',
                        onTap: () async {
                          final message = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => VehicleScanScreen(
                                account: account,
                                returning: false,
                              ),
                            ),
                          );
                          if (!context.mounted || message == null) return;
                          await showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Loading Completed'),
                              content: Text(message),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      _DashboardCard(
                        icon: Icons.local_shipping_rounded,
                        iconColor: const Color(0xFF0284C7),
                        title: 'Assigned Deliveries',
                        description: 'View your assigned bottle deliveries.',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AssignedOrdersScreen(account: account),
                            ),
                          );
                        },
                      ),
                      _DashboardCard(
                        icon: Icons.assignment_return_rounded,
                        iconColor: const Color(0xFFD97706),
                        title: 'Pickup Bottles',
                        description: 'Scan bottles returned by customers.',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  PickupScanScreen(account: account),
                            ),
                          );
                        },
                      ),
                      _DashboardCard(
                        icon: Icons.warehouse_outlined,
                        iconColor: const Color(0xFF059669),
                        title: 'Return to Station',
                        description: 'Scan collected bottles out of your vehicle at the station.',
                        onTap: () async {
                          final message = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => VehicleScanScreen(
                                account: account,
                                returning: true,
                              ),
                            ),
                          );
                          if (!context.mounted || message == null) return;
                          await showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Return Completed'),
                              content: Text(message),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _SectionLabel('MORE'),
                  const SizedBox(height: AppSpacing.md),
                  _CardGrid(
                    children: [
                      _DashboardCard(
                        icon: Icons.fact_check_outlined,
                        iconColor: const Color(0xFF059669),
                        title: 'My Shift',
                        description: 'Start a shift and submit your handover.',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RiderShiftScreen(accId: account.accId),
                          ),
                        ),
                      ),
                      _DashboardCard(
                        icon: Icons.pending_actions_rounded,
                        iconColor: const Color(0xFFD97706),
                        title: 'Pending Payments',
                        description:
                            'Check or safely retry interrupted payments.',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                PendingPaymentsScreen(accId: account.accId),
                          ),
                        ),
                      ),
                      _DashboardCard(
                        icon: Icons.history_rounded,
                        iconColor: const Color(0xFF6366F1),
                        title: 'Transaction History',
                        description:
                            'View delivered and picked-up transactions.',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TransactionHistoryScreen(
                                accId: account.accId,
                                account: account,
                              ),
                            ),
                          );
                        },
                      ),
                      _DashboardCard(
                        icon: Icons.qr_code_scanner,
                        iconColor: const Color(0xFF0E7490),
                        title: 'Dispensers',
                        description: 'Scan dispenser loading, delivery, pickup, return and maintenance.',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                DispenserScanScreen(account: account),
                          ),
                        ),
                      ),
                      if (account.hasRole('STATION_WORKER'))
                        _DashboardCard(
                          icon: Icons.water_drop_rounded,
                          iconColor: const Color(0xFF0284C7),
                          title: 'Refill',
                          description: 'Scan and record bottles refilled at the station.',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => RefillScreen(account: account),
                            ),
                          ),
                        ),
                    ],
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroHeader extends StatefulWidget {
  final String name;
  final int accId;
  final VoidCallback onLogout;
  const _HeroHeader({
    super.key,
    required this.name,
    required this.accId,
    required this.onLogout,
  });
  @override
  State<_HeroHeader> createState() => _HeroHeaderState();
}

class _HeroHeaderState extends State<_HeroHeader> with WidgetsBindingObserver {
  late Future<Map<String, dynamic>> _summary;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(_load);
  }

  void refresh() {
    if (mounted) setState(_load);
  }

  void _load() {
    _summary = _fetch();
  }

  Future<Map<String, dynamic>> _fetch() async {
    final response = await ApiService().dio.get(
      'api/rider/dashboard_summary.php',
      queryParameters: {'accId': widget.accId},
    );
    final body = response.data;
    if (body is! Map || body['success'] != true || body['data'] is! Map) {
      throw Exception('Unable to load summary');
    }
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: AppColors.heroGradient,
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPadding,
          16,
          AppSizes.screenPadding,
          24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 78,
                  height: 78,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.headline.copyWith(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(
                            AppSizes.radiusPill,
                          ),
                        ),
                        child: const Text(
                          'Rider',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: widget.onLogout,
                  tooltip: 'Logout',
                  icon: const Icon(Icons.logout_rounded, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const Text(
              'YOUR SUMMARY',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            FutureBuilder<Map<String, dynamic>>(
              future: _summary,
              builder: (context, snapshot) {
                final data = snapshot.data;
                final pending =
                    snapshot.connectionState != ConnectionState.done;
                String value(String key) => pending
                    ? '...'
                    : data == null
                    ? '-'
                    : data[key].toString();
                final amount = data == null
                    ? null
                    : (data['collectedToday'] as num?)?.toDouble();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _SummaryCard(
                            label: 'Assigned deliveries',
                            icon: Icons.local_shipping_outlined,
                            value: value('assignedDeliveries'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SummaryCard(
                            label: 'On vehicle',
                            icon: Icons.inventory_2_outlined,
                            value: value('onVehicle'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SummaryCard(
                            label: 'Collected today',
                            icon: Icons.payments_outlined,
                            value: pending
                                ? '...'
                                : amount == null
                                ? '-'
                                : 'PHP ${amount.toStringAsFixed(2)}',
                          ),
                        ),
                      ],
                    ),
                    if (snapshot.hasError)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Unable to load summary. Pull down to retry.',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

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
            padding: const EdgeInsets.all(12.0),
            child: LayoutBuilder(
              builder: (context, constraints) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Highlighted Container Icon
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: iconColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icon, color: iconColor, size: 26),
                      ),

                      const SizedBox(height: AppSpacing.sm),

                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.dashboardTitle.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: const Color(0xFF1E293B),
                            ),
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
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTextStyles.title.copyWith(
      fontWeight: FontWeight.bold,
      color: const Color(0xFF1E293B),
      fontSize: 16,
    ),
  );
}

class _CardGrid extends StatelessWidget {
  final List<Widget> children;
  const _CardGrid({required this.children});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - AppSpacing.md) / 2;
      return Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          for (final child in children)
            SizedBox(width: width, height: width, child: child),
        ],
      );
    },
  );
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
  });
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 105),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            height: 1.2,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
