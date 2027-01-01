import 'package:flutter/material.dart';
import '../services/quick_nav_controller.dart';
import '../theme/app_theme_colors.dart';

class GlobalSpeedDialFab extends StatefulWidget {
  const GlobalSpeedDialFab({super.key});

  @override
  State<GlobalSpeedDialFab> createState() => _GlobalSpeedDialFabState();
}

class _GlobalSpeedDialFabState extends State<GlobalSpeedDialFab> {
  bool _isExpanded = false;

  void _launchForm(EntryDraft draft) {
    setState(() => _isExpanded = false);
    QuickNavController.instance.openEntryWithDraft(draft);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: QuickNavController.instance,
      builder: (context, _) {
        final screen = QuickNavController.instance.currentScreen;
        if (screen == 'Entry' || screen == 'Vault' || screen == 'Jars') {
          return const SizedBox.shrink();
        }
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final colors = AppThemeColors.of(context);
        final bottomPad = MediaQuery.of(context).padding.bottom;

        return Positioned(
          right: 16,
          bottom: bottomPad + 20,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (_isExpanded) ...[
                _SpeedDialItem(
                  label: 'Direct Form',
                  icon: Icons.receipt_long_rounded,
                  color: colors.primaryGradStart,
                  isDark: isDark,
                  onTap: () => _launchForm(const EntryDraft()),
                ),
                const SizedBox(height: 10),
                _SpeedDialItem(
                  label: 'Split Mode',
                  icon: Icons.call_split_rounded,
                  color: const Color(0xFF4338CA),
                  isDark: isDark,
                  onTap: () => _launchForm(const EntryDraft(enableSplit: true)),
                ),
                const SizedBox(height: 10),
                _SpeedDialItem(
                  label: 'Self Transfer',
                  icon: Icons.swap_horiz_rounded,
                  color: const Color(0xFF3B82F6),
                  isDark: isDark,
                  onTap: () => _launchForm(const EntryDraft(isSelfTransfer: true)),
                ),
                const SizedBox(height: 10),
                _SpeedDialItem(
                  label: 'Invoice',
                  icon: Icons.document_scanner_rounded,
                  color: const Color(0xFFEC4899),
                  isDark: isDark,
                  onTap: () {
                    setState(() => _isExpanded = false);
                    QuickNavController.instance.navigateTo('Invoices');
                  },
                ),
                const SizedBox(height: 10),
                _SpeedDialItem(
                  label: 'Recurring',
                  icon: Icons.autorenew_rounded,
                  color: const Color(0xFF10B981),
                  isDark: isDark,
                  onTap: () => _launchForm(const EntryDraft(enableRecurring: true)),
                ),
                const SizedBox(height: 10),
                _SpeedDialItem(
                  label: 'New EMI',
                  icon: Icons.credit_score_rounded,
                  color: const Color(0xFFF59E0B),
                  isDark: isDark,
                  onTap: () {
                    setState(() => _isExpanded = false);
                    QuickNavController.instance.openNewEmiSignal.value = true;
                    QuickNavController.instance.navigateTo('EMIs');
                  },
                ),
                const SizedBox(height: 12),
              ],
              FloatingActionButton(
                heroTag: 'global_speed_dial_fab',
                onPressed: () => setState(() => _isExpanded = !_isExpanded),
                backgroundColor: colors.primaryGradStart,
                foregroundColor: Colors.white,
                child: AnimatedRotation(
                  turns: _isExpanded ? 0.125 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.add_rounded, size: 28),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SpeedDialItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  const _SpeedDialItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E2547) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
