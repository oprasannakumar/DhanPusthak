import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import '../services/email_alert_service.dart';
import '../services/google_auth_service.dart';
import '../services/google_sheets_service.dart';
import '../services/local_backup_service.dart';
import '../services/quick_nav_controller.dart';
import '../services/storage_service.dart';
import '../theme/app_theme_colors.dart';
import '../utils/currency_formatter.dart';
import 'app_feature_tour_sheet.dart';
import 'due_notifications_sheet.dart';
import 'theme_toggle_button.dart';
import 'top_island_toast.dart';

/// Compact circular Google Profile avatar button used in place of back buttons
/// on primary & secondary AppBars (Item #21).
class ProfileAvatarButton extends StatelessWidget {
  final VoidCallback? onTap;

  const ProfileAvatarButton({super.key, this.onTap});

  Widget _buildFallbackAvatar(GoogleUserProfile user) {
    final name = user.displayName ?? '';
    final initial = name.isNotEmpty
        ? name[0].toUpperCase()
        : (user.email.isNotEmpty ? user.email[0].toUpperCase() : 'G');
    return Container(
      color: const Color(0xFF4338CA),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    return ValueListenableBuilder<GoogleUserProfile?>(
      valueListenable: GoogleAuthService.instance.currentUserNotifier,
      builder: (context, gUser, _) {
        return Tooltip(
          message: gUser != null ? (gUser.email) : 'Account & Sync',
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              if (onTap != null) {
                onTap!();
              } else {
                showProfileAccountSheet(context);
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.inputBg,
                border: Border.all(
                  color: gUser != null
                      ? const Color(0xFF10B981).withValues(alpha: 0.7)
                      : colors.inputBorder,
                  width: 1.4,
                ),
              ),
              child: ClipOval(
                child: gUser?.photoBytes != null
                    ? Image.memory(
                        gUser!.photoBytes!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _buildFallbackAvatar(gUser),
                      )
                    : (gUser?.photoUrl != null
                        ? Image.network(
                            gUser!.photoUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _buildFallbackAvatar(gUser),
                          )
                        : (gUser != null
                            ? _buildFallbackAvatar(gUser)
                            : const Center(
                                child: Text(
                                  'G',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Color(0xFF4285F4),
                                  ),
                                ),
                              ))),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Standardized top-bar actions replacing back/refresh/PDF buttons (Item #21):
/// Form shortcut + Hub shortcut + Rotating Theme toggle.
class AppNavActions extends StatelessWidget {
  final bool showFormButton;
  final bool showHubButton;
  final bool showBellButton;
  final bool showThemeButton;

  const AppNavActions({
    super.key,
    this.showFormButton = true,
    this.showHubButton = true,
    this.showBellButton = false,
    this.showThemeButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<int>(
          valueListenable: StorageService.instance.pendingSyncNotifier,
          builder: (context, pending, _) {
            if (pending <= 0) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'Pending Sync ($pending)',
              onPressed: () {
                HapticFeedback.selectionClick();
                openPendingSyncSheet(context);
              },
              icon: Badge.count(
                count: pending,
                backgroundColor: const Color(0xFFF59E0B),
                textColor: Colors.white,
                child: const Icon(Icons.cloud_upload_outlined, size: 21, color: Color(0xFFF59E0B)),
              ),
            );
          },
        ),
        if (showFormButton)
          IconButton(
            icon: const Icon(Icons.note_add_outlined, size: 22),
            tooltip: 'Open Entry Form',
            onPressed: () {
              HapticFeedback.selectionClick();
              QuickNavController.instance.navigateTo('Entry');
            },
          ),
        if (showHubButton)
          IconButton(
            icon: const Icon(Icons.grid_view_rounded, size: 22),
            tooltip: 'Command Hub',
            onPressed: () {
              HapticFeedback.selectionClick();
              QuickNavController.instance.navigateTo('Hub');
            },
          ),
        if (showBellButton)
          const Padding(
            padding: EdgeInsets.only(right: 6),
            child: DueNotificationsBellButton(),
          ),
        if (showThemeButton)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ThemeToggleRotatingButton(
              isDark: isDark,
              onToggle: () => StorageService.instance.toggleDarkMode(),
            ),
          ),
      ],
    );
  }
}

/// Shows the unified Google Account & Sheets bottom sheet from any screen.
void showProfileAccountSheet(
  BuildContext context, {
  Future<void> Function()? onAfterSyncOrRestore,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final cardBg = isDark ? const Color(0xFF1B2042) : Colors.white;
  final textPrimary = isDark ? Colors.white : const Color(0xFF1E293B);
  final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  final storage = StorageService.instance;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return Container(
            margin: EdgeInsets.only(
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
              left: 12,
              right: 12,
              top: 40,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: ValueListenableBuilder<GoogleUserProfile?>(
                valueListenable: GoogleAuthService.instance.currentUserNotifier,
                builder: (_, user, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white24 : Colors.black12,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFF4285F4).withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Text('📊', style: TextStyle(fontSize: 18)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Google Account & Sheets',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (user != null) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF242A56) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF10B981).withValues(alpha: 0.4),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: const Color(0xFF4285F4).withValues(alpha: 0.2),
                                backgroundImage: user.photoBytes != null
                                    ? MemoryImage(user.photoBytes!)
                                    : (user.photoUrl != null ? NetworkImage(user.photoUrl!) : null),
                                child: (user.photoBytes == null && user.photoUrl == null)
                                    ? Text(
                                        (user.displayName != null && user.displayName!.isNotEmpty)
                                            ? user.displayName![0].toUpperCase()
                                            : 'G',
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF4285F4),
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.displayName ?? 'Google User',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      user.email,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF10B981)),
                                          SizedBox(width: 4),
                                          Text(
                                            'Connected to Google Sheets',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF10B981),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        ValueListenableBuilder<int>(
                          valueListenable: EmailAlertService.instance.emailAlertsNotifier,
                          builder: (_, _, _) {
                            return FutureBuilder<bool>(
                              future: GoogleAuthService.instance.hasGmailPermission(),
                              builder: (_, snap) {
                                final connected = snap.data ?? false;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: (connected ? const Color(0xFF10B981) : const Color(0xFF0EA5E9))
                                        .withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: (connected ? const Color(0xFF10B981) : const Color(0xFF0EA5E9))
                                          .withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        connected ? Icons.mark_email_read_rounded : Icons.mail_outline_rounded,
                                        size: 18,
                                        color: connected ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          connected
                                              ? 'Bank Email Alerts Connected (Gmail Read-Only)'
                                              : 'Connect Gmail to detect sub-₹500 bank alert emails',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                      if (!connected)
                                        TextButton(
                                          onPressed: () async {
                                            final ok = await GoogleAuthService.instance.requestGmailPermission();
                                            if (ok) {
                                              EmailAlertService.instance.emailAlertsNotifier.value++;
                                            }
                                          },
                                          child: const Text('Connect', style: TextStyle(fontWeight: FontWeight.bold)),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        ),
                        ValueListenableBuilder<bool>(
                          valueListenable: GoogleSheetsService.instance.isSyncingNotifier,
                          builder: (_, isSyncing, _) {
                            return SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF4285F4),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  elevation: 0,
                                ),
                                onPressed: isSyncing
                                    ? null
                                    : () async {
                                                                                final txs = await storage.getTransactions(forceRefresh: true);
                                        unawaited(GoogleSheetsService.instance.fetchDealerPrices(forceRefresh: true));
                                        unawaited(GoogleSheetsService.instance.fetchInvoiceItems(forceRefresh: true));
                                        if (onAfterSyncOrRestore != null) {
                                          await onAfterSyncOrRestore();
                                        }
                                        if (!sheetCtx.mounted) return;
                                        TopIslandToast.showSnack(sheetCtx, 
                                          SnackBar(
                                            content: Text(
                                              '✅ Loaded ${txs.length} transactions live from Google Sheets!',
                                              textAlign: TextAlign.center,
                                            ),
                                            backgroundColor: const Color(0xFF10B981),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      },
                                icon: isSyncing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Icon(Icons.refresh_rounded, size: 20),
                                label: Text(
                                  isSyncing ? 'Refreshing...' : 'Refresh Live from Google Sheets',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF059669),
                              side: const BorderSide(color: Color(0xFF059669), width: 1.2),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () async {
                              final ok = await GoogleSheetsService.instance.backupAllConfigAndMasters();
                              if (!sheetCtx.mounted) return;
                              final err = GoogleSheetsService.instance.lastBackupError;
                              TopIslandToast.showSnack(
                                sheetCtx,
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? '✅ Config, balances & investments backed up to Google Sheets!'
                                        : '❌ Backup failed: ${err ?? "Check connection."}',
                                    textAlign: TextAlign.center,
                                  ),
                                  backgroundColor: ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            icon: const Icon(Icons.cloud_upload_rounded, size: 19),
                            label: const Text(
                              'Backup Config & Investments to Sheets',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ValueListenableBuilder<int>(
                                valueListenable: StorageService.instance.pendingSyncNotifier,
                                builder: (_, pendingCount, _) {
                                  return OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                    onPressed: () => openPendingSyncSheet(sheetCtx),
                                    icon: Icon(
                                      pendingCount > 0 ? Icons.cloud_upload_outlined : Icons.cloud_done_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      pendingCount > 0 ? 'Queue ($pendingCount)' : 'Sync Queue',
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                onPressed: () => openAppLockSetupDialog(sheetCtx),
                                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                                label: const Text(
                                  'PIN Lock',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                              side: const BorderSide(color: Colors.redAccent, width: 1.2),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            onPressed: () async {
                              await GoogleAuthService.instance.signOut();
                              if (sheetCtx.mounted) setSheetState(() {});
                            },
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('Disconnect Google Account', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFDC2626),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: sheetCtx,
                                builder: (dlgCtx) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                  title: const Row(
                                    children: [
                                      Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626)),
                                      SizedBox(width: 8),
                                      Text('Delete Account?'),
                                    ],
                                  ),
                                  content: const Text(
                                    'WARNING: This will permanently disconnect your Google account from this app and erase ALL locally stored data on this device (transactions, balances, EMIs, masters, budgets, and PIN lock).\n\nYour Google Drive backup files will remain in Drive unless you delete them manually.',
                                    style: TextStyle(fontSize: 13, height: 1.4),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(dlgCtx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
                                      onPressed: () => Navigator.of(dlgCtx).pop(true),
                                      child: const Text('Delete Account'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true) return;
                              await GoogleAuthService.instance.deleteAccountAndLocalData();
                              if (onAfterSyncOrRestore != null) {
                                await onAfterSyncOrRestore();
                              }
                              if (sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop();
                                TopIslandToast.showSnack(context, 
                                  const SnackBar(
                                    content: Text('Account disconnected and local data cleared.'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.delete_forever_rounded, size: 18),
                            label: const Text('Delete Account & Local Data', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF242A56) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark ? const Color(0xFF2C3360) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                'Sign in with your Google account to automatically store transaction logs to Google Sheets.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, height: 1.4),
                              ),
                              const SizedBox(height: 16),
                              ValueListenableBuilder<bool>(
                                valueListenable: GoogleAuthService.instance.isLoadingNotifier,
                                builder: (_, isLoading, _) {
                                  return SizedBox(
                                    width: double.infinity,
                                    height: 48,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: const Color(0xFF1E293B),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                          side: const BorderSide(color: Color(0xFFE2E8F0), width: 1.5),
                                        ),
                                        elevation: 1,
                                      ),
                                      onPressed: isLoading
                                          ? null
                                          : () async {
                                                                                            final res = await GoogleAuthService.instance.signIn();
                                              if (sheetCtx.mounted) setSheetState(() {});
                                              if (!sheetCtx.mounted) return;
                                              if (res != null) {
                                                TopIslandToast.showSnack(sheetCtx, 
                                                  SnackBar(
                                                    content: Text(
                                                      '✅ Connected as ${res.displayName ?? res.email}! Checking Google Sheet...',
                                                      textAlign: TextAlign.center,
                                                    ),
                                                    backgroundColor: const Color(0xFF10B981),
                                                    behavior: SnackBarBehavior.floating,
                                                  ),
                                                );
                                                final token = await GoogleAuthService.instance.getAccessToken();
                                                if (token != null) {
                                                  final localTxs = await StorageService.instance.getTransactions();
                                                  final localConfig = await StorageService.instance.getAccountBalanceConfig();
                                                  final hasLocalBalances = localConfig.isConfigured &&
                                                      (localConfig.bankOpeningBalances.isNotEmpty ||
                                                          localConfig.creditCardLimits.isNotEmpty ||
                                                          localConfig.walletOpeningBalances.isNotEmpty ||
                                                          localConfig.rewardOpeningBalances.isNotEmpty ||
                                                          localConfig.cashOpeningDenominations.values.any((v) => v > 0));

                                                  final sheetId = await GoogleSheetsService.instance.findOrCreateLedger(token);
                                                  if (sheetId != null) {
                                                    if (localTxs.isNotEmpty || hasLocalBalances) {
                                                      await StorageService.instance.getTransactions(forceRefresh: true);
                                                      await GoogleSheetsService.instance.backupAllConfigAndMasters();
                                                    } else {
                                                      await GoogleSheetsService.instance.restoreAllFromSheet(token, sheetId);
                                                      await StorageService.instance.getTransactions(forceRefresh: true);
                                                    }
                                                  }
                                                  StorageService.instance.transactionsNotifier.value++;
                                                  if (onAfterSyncOrRestore != null) {
                                                    await onAfterSyncOrRestore();
                                                  }
                                                  if (sheetCtx.mounted) setSheetState(() {});
                                                }
                                              } else {
                                                final err = GoogleAuthService.instance.errorMessageNotifier.value;
                                                if (err != null && err.isNotEmpty) {
                                                  TopIslandToast.showSnack(sheetCtx, 
                                                    SnackBar(
                                                      content: Text(err, textAlign: TextAlign.center),
                                                      backgroundColor: const Color(0xFFEF4444),
                                                      behavior: SnackBarBehavior.floating,
                                                    ),
                                                  );
                                                }
                                              }
                                            },
                                      child: isLoading
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(strokeWidth: 2),
                                            )
                                          : const Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  'G',
                                                  style: TextStyle(
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.w900,
                                                    color: Color(0xFF4285F4),
                                                  ),
                                                ),
                                                SizedBox(width: 12),
                                                Text(
                                                  'Sign in with Google',
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.bold,
                                                    color: Color(0xFF1E293B),
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 10),
                      FutureBuilder<({String? dir, bool autoSync, DateTime? lastAt})>(
                        future: Future.wait([
                          LocalBackupService.instance.getAutoBackupDirectory(),
                          LocalBackupService.instance.isAutoSyncEnabled(),
                          LocalBackupService.instance.getLastBackupTime(),
                        ]).then((res) => (dir: res[0] as String?, autoSync: res[1] as bool, lastAt: res[2] as DateTime?)),
                        builder: (ctx, dirSnap) {
                          final autoDir = dirSnap.data?.dir;
                          final autoSync = dirSnap.data?.autoSync ?? false;
                          final lastAt = dirSnap.data?.lastAt;
                          final hasDir = autoDir != null && autoDir.isNotEmpty;
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E2448) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.folder_copy_rounded, color: Color(0xFF4F46E5), size: 19),
                                    const SizedBox(width: 8),
                                    const Expanded(
                                      child: Text(
                                        'Local File Manager Backup',
                                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    Text(
                                      autoSync ? 'Auto-Sync ON' : 'Auto-Sync OFF',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: autoSync ? const Color(0xFF059669) : Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Transform.scale(
                                      scale: 0.8,
                                      child: Switch.adaptive(
                                        value: autoSync,
                                        activeTrackColor: const Color(0xFF10B981),
                                        onChanged: (val) async {
                                          await LocalBackupService.instance.setAutoSyncEnabled(val);
                                          if (!sheetCtx.mounted) return;
                                          setSheetState(() {});
                                          TopIslandToast.showSnack(
                                            sheetCtx,
                                            SnackBar(
                                              content: Text(
                                                val ? '✅ Local Auto-Sync enabled' : '⏸️ Local Auto-Sync disabled',
                                                textAlign: TextAlign.center,
                                              ),
                                              backgroundColor: val ? const Color(0xFF10B981) : Colors.grey.shade700,
                                              behavior: SnackBarBehavior.floating,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  hasDir
                                      ? '${autoSync ? "Auto-updating" : "Manual backup folder"} (${LocalBackupService.backupFileName}):\n$autoDir'
                                      : 'Pick a folder in File Manager to save ${LocalBackupService.backupFileName} locally without a Google account.',
                                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600, height: 1.35),
                                ),
                                if (lastAt != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Last backed up: ${lastAt.day.toString().padLeft(2, '0')}/${lastAt.month.toString().padLeft(2, '0')}/${lastAt.year} ${lastAt.hour.toString().padLeft(2, '0')}:${lastAt.minute.toString().padLeft(2, '0')}',
                                    style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500, fontWeight: FontWeight.w600),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                FutureBuilder<bool>(
                                  future: LocalBackupService.instance.isEncryptionEnabled(),
                                  builder: (ctx, encSnap) {
                                    final isEnc = encSnap.data ?? false;
                                    return Row(
                                      children: [
                                        Icon(
                                          isEnc ? Icons.lock_rounded : Icons.lock_open_rounded,
                                          size: 16,
                                          color: isEnc ? const Color(0xFF4F46E5) : Colors.grey.shade600,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            isEnc ? 'Encrypted Backup (AES-256)' : 'Encrypt Local Backup',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: isEnc ? const Color(0xFF4F46E5) : Colors.grey.shade700,
                                            ),
                                          ),
                                        ),
                                        Transform.scale(
                                          scale: 0.78,
                                          child: Switch.adaptive(
                                            value: isEnc,
                                            activeTrackColor: const Color(0xFF4F46E5),
                                            onChanged: (val) async {
                                              if (!val) {
                                                await LocalBackupService.instance.setEncryption(false);
                                                if (sheetCtx.mounted) setSheetState(() {});
                                                return;
                                              }
                                              final ctrl = TextEditingController();
                                              final pass = await showDialog<String>(
                                                context: sheetCtx,
                                                builder: (dCtx) => AlertDialog(
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                                  title: const Text('Backup Passphrase', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                                  content: TextField(
                                                    controller: ctrl,
                                                    obscureText: true,
                                                    decoration: const InputDecoration(
                                                      hintText: 'Enter passphrase to encrypt backup',
                                                      border: OutlineInputBorder(),
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Cancel')),
                                                    FilledButton(
                                                      onPressed: () => Navigator.pop(dCtx, ctrl.text.trim()),
                                                      child: const Text('Enable'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              if (pass != null && pass.isNotEmpty) {
                                                await LocalBackupService.instance.setEncryption(true, passphrase: pass);
                                                if (sheetCtx.mounted) setSheetState(() {});
                                              }
                                            },
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFF4F46E5),
                                          side: const BorderSide(color: Color(0xFF4F46E5)),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                          padding: const EdgeInsets.symmetric(vertical: 9),
                                        ),
                                        onPressed: () async {
                                          final ok = await LocalBackupService.instance.writeBackupNow(forceManual: true);
                                          if (!sheetCtx.mounted) return;
                                          setSheetState(() {});
                                          TopIslandToast.showSnack(
                                            sheetCtx,
                                            SnackBar(
                                              content: Text(
                                                ok
                                                    ? '✅ Backed up ${LocalBackupService.backupFileName}'
                                                    : '❌ Backup failed: ${LocalBackupService.instance.lastError ?? "No folder"}',
                                                textAlign: TextAlign.center,
                                              ),
                                              backgroundColor: ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                              behavior: SnackBarBehavior.floating,
                                            ),
                                          );
                                        },
                                        icon: const Icon(Icons.save_alt_rounded, size: 17),
                                        label: const Text(
                                          'Backup Now',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF10B981),
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                          padding: const EdgeInsets.symmetric(vertical: 9),
                                        ),
                                        onPressed: () async {
                                          try {
                                            final count = await LocalBackupService.instance.restoreBackupFromFile();
                                            if (!sheetCtx.mounted) return;
                                            if (count != null) {
                                              if (onAfterSyncOrRestore != null) {
                                                await onAfterSyncOrRestore();
                                              }
                                              if (!sheetCtx.mounted) return;
                                              Navigator.of(sheetCtx).pop();
                                              TopIslandToast.showSnack(
                                                sheetCtx,
                                                SnackBar(
                                                  content: Text('✅ Restored $count transactions from backup file!', textAlign: TextAlign.center),
                                                  backgroundColor: const Color(0xFF10B981),
                                                  behavior: SnackBarBehavior.floating,
                                                ),
                                              );
                                            }
                                          } catch (e) {
                                            if (!sheetCtx.mounted) return;
                                            TopIslandToast.showSnack(
                                              sheetCtx,
                                              SnackBar(
                                                content: Text('❌ Restore failed: $e', textAlign: TextAlign.center),
                                                backgroundColor: const Color(0xFFEF4444),
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                        },
                                        icon: const Icon(Icons.restore_page_rounded, size: 17),
                                        label: const Text(
                                          'Restore File',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton.icon(
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            showAppFeatureTour(context);
                          },
                          icon: const Icon(Icons.explore_outlined, size: 16),
                          label: const Text('Interactive App Tour', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      Center(
                        child: TextButton.icon(
                          onPressed: () async {
                            final uri = Uri.parse('https://github.com/oprasannakumar/daily_finance_app/blob/main/PRIVACY_POLICY.md');
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          },
                          icon: const Icon(Icons.privacy_tip_outlined, size: 16),
                          label: const Text('Privacy Policy', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      Center(
                        child: Text(
                          'DhanPusthak v3.1.0',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      );
    },
  );
}

Future<void> openPendingSyncSheet(BuildContext sheetCtx) async {
  final storage = StorageService.instance;
  final details = await storage.getPendingSyncDetails();
  final isOnline = await storage.hasNetworkConnection();
  if (!sheetCtx.mounted) return;
  final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;

  await showModalBottomSheet<void>(
    context: sheetCtx,
    backgroundColor: isDark ? const Color(0xFF151932) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      final total = details.saves.length + details.deletes.length;
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).padding.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                  size: 18,
                  color: isOnline ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                ),
                const SizedBox(width: 8),
                Text(
                  'Pending Sync Queue ($total)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (total > 0)
                  FilledButton(
                    onPressed: () async {
                      final ok = await storage.syncPendingNow();
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      TopIslandToast.showSnack(sheetCtx, 
                        SnackBar(
                          content: Text(ok
                              ? 'All queued items synced!'
                              : 'Offline or server unreachable — kept in queue.'),
                        ),
                      );
                    },
                    child: const Text('Sync Now'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (total == 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text('All local entries are synced with Google Sheets.'),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ...details.saves.map((tx) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.upload_rounded, color: Color(0xFF4F46E5)),
                          title: Text(
                            tx.narration.isNotEmpty ? tx.narration : tx.purpose,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text('${tx.referenceId} · ₹${IndianCurrency.format(tx.totalAmount)}'),
                        )),
                    ...details.deletes.map((ref) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
                          title: Text('Pending Delete: $ref'),
                        )),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

Future<void> openAppLockSetupDialog(BuildContext sheetCtx) async {
  final storage = StorageService.instance;
  final existing = await storage.getAppLockPin();
  final existingBio = await storage.getBiometricLockEnabled();
  if (!sheetCtx.mounted) return;
  final ctrl = TextEditingController(text: existing ?? '');
  final pinFocus = FocusNode();
  bool showPin = false;
  bool bioEnabled = existingBio;

  await showModalBottomSheet<void>(
    context: sheetCtx,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (dlgCtx) {
      final isDark = Theme.of(dlgCtx).brightness == Brightness.dark;
      return StatefulBuilder(
        builder: (ctx, setDlgState) {
          final pinText = ctrl.text;
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF151933) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF4F46E5), Color(0xFF4338CA)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.lock_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              existing != null ? 'App Lock Settings' : 'Set 4-Digit App PIN',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              'Protect your financial data with PIN or Biometrics',
                              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // 4-box visual PIN indicator (single PIN input)
                  GestureDetector(
                    onTap: () => pinFocus.requestFocus(),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ...List.generate(4, (i) {
                          final filled = i < pinText.length;
                          return Container(
                            width: 48,
                            height: 54,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E2448) : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: filled ? const Color(0xFF4F46E5) : Colors.grey.withValues(alpha: 0.25),
                                width: filled ? 2 : 1,
                              ),
                            ),
                            child: Text(
                              filled ? (showPin ? pinText[i] : '●') : '',
                              style: TextStyle(
                                fontSize: showPin ? 20 : 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF4F46E5),
                              ),
                            ),
                          );
                        }),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: Icon(
                            showPin ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 20,
                            color: Colors.grey.shade600,
                          ),
                          onPressed: () => setDlgState(() => showPin = !showPin),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 1,
                    height: 1,
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        controller: ctrl,
                        focusNode: pinFocus,
                        maxLength: 4,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDlgState(() {}),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E2448) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                    ),
                    child: SwitchListTile.adaptive(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      secondary: const Icon(Icons.fingerprint_rounded, color: Color(0xFF4F46E5)),
                      title: const Text('Biometric Unlock', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      subtitle: const Text('Fingerprint / Face only (no password fallback)', style: TextStyle(fontSize: 11)),
                      value: bioEnabled,
                      onChanged: (v) => setDlgState(() => bioEnabled = v),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (existing != null || existingBio) ...[
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFEF4444),
                              side: const BorderSide(color: Color(0xFFEF4444)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: () async {
                              await storage.setAppLockPin(null);
                              await storage.setBiometricLockEnabled(false);
                              if (!dlgCtx.mounted) return;
                              Navigator.of(dlgCtx).pop();
                              TopIslandToast.showSnack(
                                sheetCtx,
                                const SnackBar(content: Text('App Lock disabled.')),
                              );
                            },
                            child: const Text('Disable Lock', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          onPressed: () async {
                            final pin = ctrl.text.trim();
                            if (pin.isNotEmpty && (pin.length != 4 || int.tryParse(pin) == null)) return;
                            if (pin.isEmpty && !bioEnabled) return;
                            await storage.setAppLockPin(pin.isEmpty ? null : pin);
                            await storage.setBiometricLockEnabled(bioEnabled);
                            if (!dlgCtx.mounted) return;
                            Navigator.of(dlgCtx).pop();
                            TopIslandToast.showSnack(
                              sheetCtx,
                              const SnackBar(content: Text('App Lock settings saved.')),
                            );
                          },
                          child: const Text('Save Settings', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  ctrl.dispose();
  pinFocus.dispose();
}
