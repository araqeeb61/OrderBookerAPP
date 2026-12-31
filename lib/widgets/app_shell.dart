import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'product_image.dart';

class _NavItem {
  final AppTab id;
  final String label;
  final String shortLabel;
  final IconData icon;
  final IconData activeIcon;

  const _NavItem({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.activeIcon,
  });
}

const List<_NavItem> _kNavItems = [
  _NavItem(
    id: AppTab.products,
    label: 'Products',
    shortLabel: 'Products',
    icon: Icons.inventory_2_outlined,
    activeIcon: Icons.inventory_2_rounded,
  ),
  _NavItem(
    id: AppTab.sales,
    label: 'Sales Ledger',
    shortLabel: 'Sales',
    icon: Icons.receipt_long_outlined,
    activeIcon: Icons.receipt_long_rounded,
  ),
  _NavItem(
    id: AppTab.insights,
    label: 'Insights',
    shortLabel: 'Insights',
    icon: Icons.bar_chart_outlined,
    activeIcon: Icons.bar_chart_rounded,
  ),
  _NavItem(
    id: AppTab.backup,
    label: 'Backup & Import',
    shortLabel: 'Backup',
    icon: Icons.backup_outlined,
    activeIcon: Icons.backup_rounded,
  ),
  _NavItem(
    id: AppTab.settings,
    label: 'Business Settings',
    shortLabel: 'Settings',
    icon: Icons.settings_outlined,
    activeIcon: Icons.settings_rounded,
  ),
];

class AppShell extends StatefulWidget {
  final AppTab activeTab;
  final void Function(AppTab tab) onSelectTab;
  final BusinessSettings settings;
  final int pendingBalanceCount;
  final VoidCallback onAddProduct;
  final Widget child;

  const AppShell({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    required this.settings,
    required this.pendingBalanceCount,
    required this.onAddProduct,
    required this.child,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _isOffline = false;

  @override
  void initState() {
    super.initState();
    Connectivity().checkConnectivity().then(_updateStatus);
    _connSub = Connectivity().onConnectivityChanged.listen(_updateStatus);
  }

  void _updateStatus(List<ConnectivityResult> results) {
    final offline = results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (mounted && offline != _isOffline) {
      setState(() => _isOffline = offline);
    }
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;

    if (isWide) {
      return Scaffold(
        backgroundColor: context.bgColor,
        body: Row(
          children: [
            // Tablet / Desktop Left Sidebar
            Container(
              width: 248,
              decoration: BoxDecoration(
                color: context.surfaceColor,
                border: Border(right: BorderSide(color: context.borderColor)),
              ),
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                      child: Row(
                        children: [
                          BusinessAvatar(
                            logoDataUrl: widget.settings.logoDataUrl,
                            businessName: widget.settings.businessName,
                            size: 38,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.settings.businessName.isNotEmpty
                                      ? widget.settings.businessName
                                      : 'LedgerFlow',
                                  style: AppTypography.display(
                                    size: 16,
                                    weight: FontWeight.w700,
                                    color: context.textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'Offline Ledger',
                                  style: AppTypography.sans(
                                    size: 12,
                                    color: context.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(color: context.borderColor),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: FilledButton.icon(
                        onPressed: widget.onAddProduct,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text('Add Product',
                            style: AppTypography.sans(
                                weight: FontWeight.w600, color: Colors.white)),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        children: _kNavItems.map((item) {
                          final active = widget.activeTab == item.id;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => widget.onSelectTab(item.id),
                              child: Container(
                                height: 44,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: active
                                      ? (context.isDark
                                          ? AppColors.primary.withValues(alpha: 0.25)
                                          : AppColors.primaryTint)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      active ? item.activeIcon : item.icon,
                                      size: 20,
                                      color: active
                                          ? context.primaryAccent
                                          : context.textSecondary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        style: AppTypography.sans(
                                          size: 13.5,
                                          weight: FontWeight.w500,
                                          color: active
                                              ? context.primaryAccent
                                              : context.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (item.id == AppTab.sales &&
                                        widget.pendingBalanceCount > 0)
                                      Text(
                                        '${widget.pendingBalanceCount}',
                                        style: AppTypography.mono(
                                          size: 12,
                                          weight: FontWeight.w600,
                                          color: context.amberText,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    Divider(color: context.borderColor),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        _isOffline
                            ? 'Offline mode — saved locally'
                            : 'Stored on this device',
                        style: AppTypography.sans(
                          size: 12,
                          color: _isOffline ? context.amberText : context.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Mobile Top Bar + Bottom Navigation Bar
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Container(
          decoration: BoxDecoration(
            color: context.surfaceColor,
            border: Border(bottom: BorderSide(color: context.borderColor)),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  BusinessAvatar(
                    logoDataUrl: widget.settings.logoDataUrl,
                    businessName: widget.settings.businessName,
                    size: 32,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.settings.businessName.isNotEmpty
                          ? widget.settings.businessName
                          : 'LedgerFlow',
                      style: AppTypography.display(
                        size: 16.5,
                        weight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: widget.onAddProduct,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text('Add',
                        style: AppTypography.sans(
                            size: 12.5, weight: FontWeight.w600, color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (_isOffline)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              color: context.isDark
                  ? const Color(0xFF451A03)
                  : AppColors.amberBgLight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off_rounded, size: 14, color: context.amberText),
                  const SizedBox(width: 6),
                  Text(
                    'Offline mode — all data is saved locally',
                    style: AppTypography.sans(
                      size: 12,
                      weight: FontWeight.w500,
                      color: context.amberText,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(child: widget.child),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.surfaceColor,
          border: Border(top: BorderSide(color: context.borderColor)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: _kNavItems.map((item) {
                final active = widget.activeTab == item.id;
                return Expanded(
                  child: InkWell(
                    onTap: () => widget.onSelectTab(item.id),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              active ? item.activeIcon : item.icon,
                              size: 22,
                              color: active ? context.primaryAccent : context.textMuted,
                            ),
                            if (item.id == AppTab.sales && widget.pendingBalanceCount > 0)
                              Positioned(
                                right: -8,
                                top: -4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: AppColors.amberBright,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${widget.pendingBalanceCount}',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.shortLabel,
                          style: AppTypography.sans(
                            size: 11,
                            weight: active ? FontWeight.w600 : FontWeight.w500,
                            color: active ? context.primaryAccent : context.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
