import 'package:flutter/material.dart';

import '../../core/app_format.dart';
import '../../core/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'license_controller.dart';

String licenseMessage(AppLocalizations strings, String? reason) =>
    switch (reason) {
      'invalid_key' => strings.invalidKey,
      'phone_mismatch' => strings.phoneMismatch,
      'revoked' => strings.licenseRevoked,
      'expired' => strings.licenseExpired,
      'not_started' => strings.licenseNotStarted,
      'device_bound' => strings.deviceBound,
      'device_not_bound' => strings.deviceNotBound,
      'device_mismatch' => strings.deviceMismatch,
      'offline_grace_ended' => strings.graceEnded,
      'clock_changed' => strings.clockChanged,
      'network_unavailable' => strings.networkUnavailable,
      'storage_unavailable' => strings.storageUnavailable,
      'profile_sync_failed' => strings.profileSyncFailed,
      'verification_failed' => strings.verificationFailed,
      'update_required' => strings.updateRequired,
      _ => strings.activationFailed,
    };

class LicenseStatusCard extends StatelessWidget {
  const LicenseStatusCard({super.key, required this.state, this.onCheck});
  final LicenseState state;
  final VoidCallback? onCheck;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final now = DateTime.now().toUtc();
    final access = state.accessAt(now);
    final reason = state.reasonAt(now);
    final snapshot = state.snapshot;
    final blocked = access == LicenseAccess.readOnly;
    final title = switch (access) {
      LicenseAccess.active => strings.licenseActive,
      LicenseAccess.offlineGrace => strings.offlineGraceStatus,
      LicenseAccess.readOnly => strings.readOnlyStatus,
      LicenseAccess.needsActivation => strings.activateTitle,
    };
    return Card(
      color: blocked
          ? AppColors.redSoft
          : access == LicenseAccess.offlineGrace
          ? AppColors.orangeSoft
          : AppColors.greenSoft,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  blocked ? Icons.lock_outline : Icons.verified_user_outlined,
                  color: blocked ? AppColors.red : AppColors.green,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            if (reason != null) ...[
              const SizedBox(height: 8),
              Text(licenseMessage(strings, reason)),
              if (reason == 'update_required' &&
                  snapshot?.forceUpdateMessage != null) ...[
                const SizedBox(height: 6),
                Text(snapshot!.forceUpdateMessage!),
              ],
            ],
            if (blocked && reason != 'update_required') ...[
              const SizedBox(height: 8),
              Text(strings.readOnlyHint),
              const SizedBox(height: 6),
              Text(strings.contactSeller),
            ],
            if (snapshot != null) ...[
              const SizedBox(height: 10),
              Text(
                snapshot.expiresAt == null
                    ? strings.noExpiry
                    : '${strings.validUntil}: ${AppFormat.date(context, snapshot.expiresAt!.toLocal().subtract(const Duration(days: 1)))}',
              ),
              Text('${strings.offlineGraceDays}: ${snapshot.graceDays}'),
            ],
            if (onCheck != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: state.checking ? null : onCheck,
                icon: state.checking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                label: Text(strings.checkNow),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
