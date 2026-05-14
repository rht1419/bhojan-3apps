import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/models/tenant_model.dart';
import '../models/tenant_site_model.dart';
import '../providers/location_provider.dart';
import '../services/discovery_service.dart';

class LocationSelectionScreen extends ConsumerStatefulWidget {
  const LocationSelectionScreen({super.key});

  @override
  ConsumerState<LocationSelectionScreen> createState() =>
      _LocationSelectionScreenState();
}

class _LocationSelectionScreenState
    extends ConsumerState<LocationSelectionScreen>
    with SingleTickerProviderStateMixin {
  // ── State ───────────────────────────────────────────────────────────
  bool _isLoading = true;
  List<TenantSiteModel> _allSites = [];
  List<TenantModel> _tenants = [];

  // GUEST only
  TenantModel? _selectedCompany;
  final TextEditingController _guestCompanyCodeController =
      TextEditingController();
  bool _guestTenantsLoading = false;

  // Common
  String? _selectedCity;
  TenantSiteModel? _selectedSite;
  bool _setAsDefault = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));
    _loadData();
  }

  @override
  void dispose() {
    _guestCompanyCodeController.dispose();
    _animController.dispose();
    super.dispose();
  }

  bool get _isGuest {
    final user = ref.read(authNotifierProvider).user;
    return user?.role == 'GUEST' || user?.tenantId == null;
  }

  String? get _activeTenantId {
    if (_isGuest) return _selectedCompany?.id;
    return ref.read(authNotifierProvider).user?.tenantId;
  }

  /// EP-35 for guest company list; optional `?company_code=` when [companyCode] is non-empty.
  /// If the user searched by code and exactly one tenant is returned, that company is selected
  /// and sites load automatically (no extra tap on the dropdown).
  Future<void> _loadGuestTenants({String? companyCode}) async {
    setState(() {
      _guestTenantsLoading = true;
      _errorMessage = null;
    });
    try {
      final authService = ref.read(authServiceProvider);
      final raw = companyCode?.trim();
      final usedCode = raw != null && raw.isNotEmpty;
      final list = await authService.getTenants(
        companyCode: usedCode ? raw : null,
      );
      if (!mounted) return;

      final TenantModel? nextSelection;
      if (usedCode && list.length == 1) {
        nextSelection = list.first;
      } else if (_selectedCompany != null) {
        final match = list.where((t) => t.id == _selectedCompany!.id).toList();
        nextSelection = match.isEmpty ? null : match.first;
      } else {
        nextSelection = null;
      }

      final prevId = _selectedCompany?.id;
      final nextId = nextSelection?.id;
      final shouldReloadSites = nextSelection != null &&
          (prevId != nextId || (usedCode && list.length == 1));

      setState(() {
        _tenants = list;
        _guestTenantsLoading = false;
        _selectedCompany = nextSelection;
        if (nextSelection == null) {
          _allSites = [];
          _selectedCity = null;
          _selectedSite = null;
        } else if (shouldReloadSites) {
          _allSites = [];
          _selectedCity = null;
          _selectedSite = null;
        }
      });

      if (shouldReloadSites) {
        await _loadSites(nextSelection.id);
        if (mounted) setState(() {});
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _guestTenantsLoading = false;
        _errorMessage = 'Could not load companies. Try again.';
      });
    }
  }

  Future<void> _applyGuestCompanyCode() async {
    final raw = _guestCompanyCodeController.text.trim();
    await _loadGuestTenants(companyCode: raw.isEmpty ? null : raw);
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      if (_isGuest) {
        await _loadGuestTenants();
      }

      var tenantId = _activeTenantId;
      if (!_isGuest && (tenantId == null || tenantId.isEmpty)) {
        tenantId =
            await ref.read(discoveryServiceProvider).getDefaultTenantId();
      }
      if (tenantId != null && tenantId.isNotEmpty) {
        await _loadSites(tenantId);
      }
    } catch (e) {
      setState(() => _errorMessage = 'Failed to load data. Please try again.');
    } finally {
      setState(() => _isLoading = false);
      _animController.forward();
    }
  }

  Future<void> _loadSites(String tenantId) async {
    final discoveryService = ref.read(discoveryServiceProvider);
    _allSites = await discoveryService.getSites(tenantId: tenantId);
    final cities = _uniqueCityLabels();
    if (cities.length == 1) {
      _selectedCity = cities.first;
    } else {
      _selectedCity = null;
    }
    _selectedSite = null;
    setState(() {});
  }

  String _cityLabel(TenantSiteModel site) {
    final c = site.city?.trim();
    return (c != null && c.isNotEmpty) ? c : 'Other';
  }

  List<String> _uniqueCityLabels() {
    final labels = <String>{};
    for (final s in _allSites) {
      labels.add(_cityLabel(s));
    }
    final list = labels.toList()..sort();
    return list;
  }

  List<TenantSiteModel> _sitesForCity(String? city) {
    if (city == null) return [];
    return _allSites.where((s) => _cityLabel(s) == city).toList()
      ..sort((a, b) {
        final o = a.displayOrder.compareTo(b.displayOrder);
        if (o != 0) return o;
        return a.name.compareTo(b.name);
      });
  }

  bool get _canProceed {
    if (_isGuest && _selectedCompany == null) return false;
    return _selectedCity != null && _selectedSite != null;
  }

  Future<void> _onProceed() async {
    if (!_canProceed || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    final tenantName = _isGuest
        ? _selectedCompany!.name
        : (ref.read(authNotifierProvider).user?.fullName ?? 'Company');

    final location = LocationState(
      tenantId: _activeTenantId!,
      tenantName: tenantName,
      siteId: _selectedSite!.id,
      siteName: _selectedSite!.name,
      city: _selectedSite!.city ?? _selectedCity!,
    );

    await ref.read(locationNotifierProvider.notifier).setLocation(
          location: location,
          setAsDefault: _setAsDefault,
        );

    if (mounted) {
      setState(() => _isSubmitting = false);
      context.go('/home');
    }
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: SafeArea(
        child: _isLoading ? _buildLoadingSkeleton() : _buildContent(),
      ),
    );
  }

  // ── Loading Skeleton ──────────────────────────────────────────────

  Widget _buildLoadingSkeleton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: [
          const SizedBox(height: 40),
          // Illustration placeholder
          Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(100),
            ),
          ),
          const SizedBox(height: 32),
          // Title placeholder
          _shimmerBox(width: 260, height: 28),
          const SizedBox(height: 12),
          _shimmerBox(width: 200, height: 16),
          const SizedBox(height: 40),
          // Dropdown placeholders
          _shimmerBox(width: double.infinity, height: 56),
          const SizedBox(height: 20),
          _shimmerBox(width: double.infinity, height: 56),
        ],
      ),
    );
  }

  Widget _shimmerBox({required double width, required double height}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.3, end: 1.0),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeInOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value < 0.65 ? value : 1.3 - value,
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      },
      onEnd: () {},
    );
  }

  // ── Main Content ──────────────────────────────────────────────────

  Widget _buildContent() {
    return SlideTransition(
      position: _slideAnim,
      child: FadeTransition(
        opacity: _fadeAnim,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 16),
                    // ── Back Button Row ────────────────────
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        onPressed: () => context.pop(),
                        icon: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ── Illustration ───────────────────────
                    Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary.withValues(alpha: 0.06),
                      ),
                      child: Center(
                        child: ClipOval(
                          child: Image.asset(
                            'assets/images/location_illustration.png',
                            width: 140,
                            height: 140,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.location_on_rounded,
                              size: 80,
                              color: AppColors.primary.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Title (no "Welcome back" — same flow from home) ──
                    Text(
                      'Select your city & building',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.headlineMedium.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Choose where you usually order so we can show the right menus.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.grey.shade600,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ── Company Dropdown (GUEST only) ─────
                    if (_isGuest) ...[
                      _buildCompanyDropdown(),
                      const SizedBox(height: 20),
                    ],

                    if (_allSites.isNotEmpty)
                      _buildCityBuildingSelectors()
                    else if (!_isGuest || _selectedCompany != null)
                      _buildEmptyState(),

                    // ── Error Message ──────────────────────
                    if (_errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: AppColors.error, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: AppTextStyles.bodyMedium
                                      .copyWith(color: AppColors.error),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // ── Bottom Action Area ───────────────────────────────
            _buildBottomArea(),
          ],
        ),
      ),
    );
  }

  // ── City & building (matches site list / EP-96) ───────────────────

  Widget _buildCityBuildingSelectors() {
    final cities = _uniqueCityLabels();
    final cityValue =
        _selectedCity != null && cities.contains(_selectedCity!)
            ? _selectedCity
            : null;
    final buildings = _sitesForCity(cityValue);

    InputDecoration deco(String label) {
      return InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: AppColors.primary.withValues(alpha: 0.5),
            width: 1.5,
          ),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          value: cityValue,
          decoration: deco('City'),
          hint: const Text('Select city'),
          isExpanded: true,
          icon: Icon(Icons.keyboard_arrow_down_rounded,
              color: Colors.grey.shade400),
          items: cities
              .map(
                (c) => DropdownMenuItem<String>(
                  value: c,
                  child: Text(c, style: AppTextStyles.bodyMedium),
                ),
              )
              .toList(),
          onChanged: (c) {
            setState(() {
              _selectedCity = c;
              _selectedSite = null;
            });
          },
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<TenantSiteModel>(
          value: buildings.contains(_selectedSite) ? _selectedSite : null,
          decoration: deco('Building'),
          hint: Text(
            cityValue == null ? 'Select a city first' : 'Select building',
            style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade400),
          ),
          isExpanded: true,
          icon: Icon(Icons.keyboard_arrow_down_rounded,
              color: Colors.grey.shade400),
          items: buildings
              .map(
                (site) => DropdownMenuItem<TenantSiteModel>(
                  value: site,
                  child: Text(
                    site.name,
                    style: AppTextStyles.bodyMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: cityValue == null
              ? null
              : (site) => setState(() => _selectedSite = site),
        ),
        const SizedBox(height: 16),
        CheckboxListTile(
          value: _setAsDefault,
          onChanged: (v) => setState(() => _setAsDefault = v ?? false),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(
            'Set this location as your default location.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              height: 1.35,
            ),
          ),
          activeColor: AppColors.primary,
        ),
      ],
    );
  }

  // ── Company Dropdown (GUEST) ──────────────────────────────────────

  Widget _buildCompanyDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Company',
          style: AppTextStyles.labelLarge.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              'Have a company code?',
              style: AppTextStyles.labelLarge.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            subtitle: Text(
              'Optional — narrows the list (same as employee sign-up)',
              style: AppTextStyles.labelMedium.copyWith(
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w400,
              ),
            ),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            children: [
              TextField(
                controller: _guestCompanyCodeController,
                textCapitalization: TextCapitalization.characters,
                enabled: !_guestTenantsLoading,
                decoration: InputDecoration(
                  labelText: 'Company code',
                  hintText: 'e.g. CAPG, INFY',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Look up by code',
                    icon: const Icon(Icons.search),
                    onPressed:
                        _guestTenantsLoading ? null : _applyGuestCompanyCode,
                  ),
                ),
                onSubmitted: (_) => _applyGuestCompanyCode(),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _guestTenantsLoading
                      ? null
                      : () async {
                          _guestCompanyCodeController.clear();
                          await _loadGuestTenants();
                        },
                  child: const Text('Show all companies'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Stack(
          children: [
            Opacity(
              opacity: _guestTenantsLoading ? 0.45 : 1,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _selectedCompany != null
                        ? AppColors.primary.withValues(alpha: 0.3)
                        : Colors.grey.shade200,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: DropdownButtonFormField<TenantModel>(
                  value: _selectedCompany,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    border: InputBorder.none,
                    prefixIcon: Container(
                      margin: const EdgeInsets.only(left: 12, right: 8),
                      child: Icon(
                        Icons.business_rounded,
                        color: _selectedCompany != null
                            ? AppColors.primary
                            : Colors.grey.shade400,
                        size: 22,
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 40),
                  ),
                  hint: Text(
                    'Select your company',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: Colors.grey.shade400),
                  ),
                  isExpanded: true,
                  icon: Icon(Icons.keyboard_arrow_down_rounded,
                      color: Colors.grey.shade400),
                  dropdownColor: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  items: _tenants.map((tenant) {
                    return DropdownMenuItem<TenantModel>(
                      value: tenant,
                      child: Text(
                        tenant.name,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: _guestTenantsLoading
                      ? null
                      : (tenant) async {
                          setState(() {
                            _selectedCompany = tenant;
                            _allSites = [];
                            _selectedCity = null;
                            _selectedSite = null;
                          });
                          if (tenant != null) {
                            setState(() => _isLoading = true);
                            await _loadSites(tenant.id);
                            if (mounted) {
                              setState(() => _isLoading = false);
                            }
                          }
                        },
                ),
              ),
            ),
            if (_guestTenantsLoading)
              const Positioned.fill(
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  // ── Empty State ───────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(Icons.location_off_rounded,
              size: 48, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            'No locations found',
            style:
                AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }

  // ── Bottom Action Area ────────────────────────────────────────────

  Widget _buildBottomArea() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Proceed Button ────────────────────────
          SizedBox(
            width: double.infinity,
            height: 54,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              child: ElevatedButton(
                onPressed: _canProceed ? _onProceed : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      _canProceed ? AppColors.primary : Colors.grey.shade300,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade200,
                  disabledForegroundColor: Colors.grey.shade400,
                  elevation: _canProceed ? 2 : 0,
                  shadowColor: AppColors.primary.withValues(alpha: 0.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Proceed',
                            style: GoogleFonts.manrope(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'You can change your location anytime from\nyour profile.',
            textAlign: TextAlign.center,
            style: AppTextStyles.labelMedium.copyWith(
              color: Colors.grey.shade400,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
