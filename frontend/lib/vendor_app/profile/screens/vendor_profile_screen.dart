import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../auth/providers/vendor_auth_provider.dart';

class VendorProfileScreen extends ConsumerWidget {
  const VendorProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(vendorAuthNotifierProvider);
    final profile = state.profile;

    final businessName = profile?.businessName?.trim().isNotEmpty == true
        ? profile!.businessName!.trim()
        : 'Vendor Outlet';
    final cuisine = profile?.cuisine?.trim().isNotEmpty == true
        ? profile!.cuisine!.trim()
        : null;
    final description = profile?.description?.trim().isNotEmpty == true
        ? profile!.description!.trim()
        : null;
    final tenantId = profile?.tenantId?.trim().isNotEmpty == true
        ? profile!.tenantId!.trim()
        : 'Unassigned';
    final phone = profile?.phone.trim().isNotEmpty == true
        ? profile!.phone.trim()
        : 'Not available';
    final email = profile?.email?.trim().isNotEmpty == true
        ? profile!.email!.trim()
        : 'Not available';
    final isVerified = profile?.isVerified ?? false;
    final avgRating = profile?.avgRating ?? 0.0;
    final initials = businessName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: true,
        title: Text('My Profile',
            style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.go('/vendor/dashboard'),
        ),
        actions: [
          TextButton(
            onPressed: () => context.go('/vendor/profile/edit'),
            child: Text('Edit',
                style:
                    AppTextStyles.labelMedium.copyWith(color: Colors.white)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // ── Hero card ───────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12)
                ],
              ),
              child: Column(
                children: [
                  // Avatar / Logo
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          width: 4),
                    ),
                    child: CircleAvatar(
                      radius: 42,
                      backgroundColor:
                          AppColors.primary.withValues(alpha: 0.12),
                      backgroundImage: profile?.logoUrl != null
                          ? NetworkImage(profile!.logoUrl!)
                          : null,
                      child: profile?.logoUrl == null
                          ? Text(
                              initials.isEmpty ? 'V' : initials,
                              style: AppTextStyles.headlineMedium.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Business name
                  Text(businessName,
                      style: AppTextStyles.headlineMedium,
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),

                  // Cuisine chip (if available)
                  if (cuisine != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(cuisine,
                          style: AppTextStyles.labelMedium
                              .copyWith(color: AppColors.primary)),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Verification badge
                  _buildVerificationBadge(isVerified, avgRating),

                  const SizedBox(height: 12),

                  // Description (if any)
                  if (description != null && description.isNotEmpty)
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: Colors.grey.shade600, height: 1.5),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Preview button ─────────────────────────────────────
            OutlinedButton.icon(
              onPressed: () => _showCustomerPreview(context, profile,
                  businessName, cuisine, description, avgRating, profile?.ratingCount ?? 0, isVerified),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Preview — How customers see you'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.6), width: 1.5),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 20),

            // ── Outlet Info (read-only) ────────────────────────────
            _buildSection(
              title: 'Outlet Info',
              subtitle: 'Set by Admin · Read-only',
              children: [
                _buildInfoRow('Business Name', businessName),
                _buildDivider(),
                _buildInfoRow('Phone', phone),
                _buildDivider(),
                _buildInfoRow('Email', email),
                _buildDivider(),
                _buildInfoRow('Tenant / Org', tenantId),
                _buildDivider(),
                _buildInfoRow(
                    'Location',
                    profile?.city?.trim().isNotEmpty == true
                        ? profile!.city!.trim()
                        : 'Not set'),
                _buildDivider(),
                _buildInfoRow(
                    'FSSAI No.',
                    profile?.fssaiNumber?.trim().isNotEmpty == true
                        ? profile!.fssaiNumber!.trim()
                        : 'Not uploaded'),
              ],
            ),
            const SizedBox(height: 16),
            // Preview button ... (rest of the file)
            const SizedBox(height: 20),

            // ── Quick links ───────────────────────────────────────
            _buildSection(
              title: 'Quick Links',
              children: [
                InkWell(
                  onTap: () => context.push('/vendor/menu/hours'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Operating Hours',
                              style: AppTextStyles.bodyLarge),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
                _buildDivider(),
                InkWell(
                  onTap: () => context.go('/vendor/ratings'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Row(
                      children: [
                        const Icon(Icons.star_outline,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Ratings & Reviews',
                              style: AppTextStyles.bodyLarge),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
                _buildDivider(),
                InkWell(
                  onTap: () => context.push('/vendor/promotions'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Row(
                      children: [
                        const Icon(Icons.campaign_outlined,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Active Promotions',
                              style: AppTextStyles.bodyLarge),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
                _buildDivider(),
                InkWell(
                  onTap: () => context.push('/vendor/settings/order-limits'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Row(
                      children: [
                        const Icon(Icons.speed,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Order Limits',
                              style: AppTextStyles.bodyLarge),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
                _buildDivider(),
                InkWell(
                  onTap: () => context.push('/vendor/kitchen/pairing'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Row(
                      children: [
                        const Icon(Icons.phonelink_setup,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Pair Kitchen Display',
                              style: AppTextStyles.bodyLarge),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
                _buildDivider(),
                InkWell(
                  onTap: () => context.push('/vendor/settings/notifications'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_active_outlined,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Notification Settings',
                              style: AppTextStyles.bodyLarge),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // ── Logout ────────────────────────────────────────────
            TextButton.icon(
              onPressed: () async {
                await ref
                    .read(vendorAuthNotifierProvider.notifier)
                    .logout();
                if (context.mounted) context.go('/vendor/welcome');
              },
              icon: const Icon(Icons.logout, color: AppColors.error),
              label: Text('LOGOUT',
                  style: AppTextStyles.labelLarge.copyWith(
                      color: AppColors.error, letterSpacing: 1.2)),
              style: TextButton.styleFrom(
                minimumSize: const Size(double.infinity, 56),
                backgroundColor: AppColors.error.withValues(alpha: 0.05),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationBadge(bool isVerified, double avgRating) {
    // Healthy badge: verified + high rating
    final isHealthy = isVerified && avgRating >= 4.0;

    if (isHealthy) {
      return Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.green.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.eco, color: Colors.green.shade700, size: 16),
            const SizedBox(width: 6),
            Text('Healthy & Verified',
                style: TextStyle(
                    color: Colors.green.shade700,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
    } else if (isVerified) {
      return Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border:
              Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified, color: AppColors.primary, size: 16),
            const SizedBox(width: 6),
            Text('Active & Verified',
                style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
    } else {
      return Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.orange.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.hourglass_empty,
                color: Colors.orange.shade700, size: 16),
            const SizedBox(width: 6),
            Text('Under Review',
                style: TextStyle(
                    color: Colors.orange.shade700,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }
  }

  void _showCustomerPreview(
    BuildContext context,
    dynamic profile,
    String businessName,
    String? cuisine,
    String? description,
    double avgRating,
    int ratingCount,
    bool isVerified,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CustomerPreviewSheet(
        businessName: businessName,
        cuisine: cuisine,
        description: description,
        avgRating: avgRating,
        ratingCount: ratingCount,
        isVerified: isVerified,
        logoUrl: profile?.logoUrl,
        bannerUrl: profile?.bannerUrl,
      ),
    );
  }

  Widget _buildSection(
      {required String title,
      String? subtitle,
      required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child:
                      Text(title, style: AppTextStyles.headlineSmall)),
              if (subtitle != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(subtitle,
                      style: AppTextStyles.labelMedium.copyWith(
                          color: Colors.grey.shade500, fontSize: 10)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: AppTextStyles.bodyMedium
                .copyWith(color: Colors.grey.shade600)),
        const SizedBox(width: 16),
        Flexible(
            child: Text(value,
                style: AppTextStyles.bodyLarge.copyWith(color: valueColor),
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end)),
      ],
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Divider(color: Colors.grey.shade100, height: 1),
    );
  }
}

// ── Customer Preview Bottom Sheet ─────────────────────────────────────────────

class _CustomerPreviewSheet extends StatelessWidget {
  final String businessName;
  final String? cuisine;
  final String? description;
  final double avgRating;
  final int ratingCount;
  final bool isVerified;
  final String? logoUrl;
  final String? bannerUrl;

  const _CustomerPreviewSheet({
    required this.businessName,
    this.cuisine,
    this.description,
    required this.avgRating,
    required this.ratingCount,
    required this.isVerified,
    this.logoUrl,
    this.bannerUrl,
  });

  @override
  Widget build(BuildContext context) {
    final isHealthy = isVerified && avgRating >= 4.0;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Handle bar
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.visibility_outlined,
                              size: 14, color: Colors.blue.shade600),
                          const SizedBox(width: 4),
                          Text('Customer View',
                              style: TextStyle(
                                  color: Colors.blue.shade600,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close')),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollCtrl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Banner
                      Container(
                        height: 180,
                        width: double.infinity,
                        color: AppColors.primary.withValues(alpha: 0.1),
                        child: bannerUrl != null
                            ? Image.network(bannerUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    _bannerPlaceholder())
                            : _bannerPlaceholder(),
                      ),

                      // Vendor card
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Logo
                                Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 3),
                                    boxShadow: [
                                      BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.1),
                                          blurRadius: 8)
                                    ],
                                  ),
                                  child: CircleAvatar(
                                    radius: 32,
                                    backgroundColor:
                                        AppColors.primary.withValues(alpha: 0.15),
                                    backgroundImage: logoUrl != null
                                        ? NetworkImage(logoUrl!)
                                        : null,
                                    child: logoUrl == null
                                        ? Text(
                                            businessName.isNotEmpty
                                                ? businessName[0].toUpperCase()
                                                : 'V',
                                            style: const TextStyle(
                                                fontSize: 22,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.primary),
                                          )
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(businessName,
                                          style: GoogleFonts.plusJakartaSans(
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold)),
                                      if (cuisine != null) ...[
                                        const SizedBox(height: 4),
                                        Text(cuisine!,
                                            style:
                                                AppTextStyles.bodyMedium.copyWith(
                                                    color:
                                                        Colors.grey.shade600)),
                                      ],
                                      const SizedBox(height: 8),
                                      // Rating row
                                      Row(
                                        children: [
                                          Icon(Icons.star_rounded,
                                              color: Colors.amber.shade600,
                                              size: 16),
                                          const SizedBox(width: 4),
                                          Text(
                                            avgRating > 0
                                                ? '${avgRating.toStringAsFixed(1)} ($ratingCount+ ratings)'
                                                : 'No ratings yet',
                                            style: GoogleFonts.manrope(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                                color: Colors.grey.shade700),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            // Verification badge
                            const SizedBox(height: 16),
                            if (isHealthy)
                              _previewBadge(
                                  Icons.eco,
                                  'Healthy & Verified',
                                  Colors.green.shade700,
                                  Colors.green.shade50,
                                  Colors.green.shade200)
                            else if (isVerified)
                              _previewBadge(
                                  Icons.verified,
                                  'Verified Vendor',
                                  AppColors.primary,
                                  AppColors.primary.withValues(alpha: 0.08),
                                  AppColors.primary.withValues(alpha: 0.2))
                            else
                              _previewBadge(
                                  Icons.hourglass_empty,
                                  'Under Review',
                                  Colors.orange.shade700,
                                  Colors.orange.shade50,
                                  Colors.orange.shade200),

                            // Description
                            if (description != null &&
                                description!.isNotEmpty) ...[
                              const SizedBox(height: 20),
                              Text('About',
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Text(description!,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                      color: Colors.grey.shade700,
                                      height: 1.6)),
                            ],

                            // Mock CTA
                            const SizedBox(height: 24),
                            ElevatedButton(
                              onPressed: () {},
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                minimumSize:
                                    const Size(double.infinity, 52),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(12)),
                              ),
                              child: Text('View Menu',
                                  style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16)),
                            ),

                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _bannerPlaceholder() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.image_outlined, size: 40, color: Colors.grey.shade400),
          const SizedBox(height: 8),
          Text('No banner uploaded',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _previewBadge(IconData icon, String label, Color textColor,
      Color bgColor, Color borderColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: textColor, size: 16),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}