import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/interceptors/auth_interceptor.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../features/auth/models/tenant_model.dart';

class AdminTenantSwitchScreen extends StatefulWidget {
  const AdminTenantSwitchScreen({super.key});

  @override
  State<AdminTenantSwitchScreen> createState() => _AdminTenantSwitchScreenState();
}

class _AdminTenantSwitchScreenState extends State<AdminTenantSwitchScreen> {
  final _searchController = TextEditingController();
  String? _selectedTenantId;
  String? _selectedTenantName;
  List<TenantModel> _tenants = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchTenants();
  }

  Future<void> _fetchTenants() async {
    setState(() => _loading = true);
    try {
      final api = ApiClient();
      final storage = StorageService.instance;
      api.dio.interceptors.add(AuthInterceptor(storage, api.dio));
      
      final res = await api.get('/tenants');
      final list = (res.data['data']['tenants'] as List)
          .map((e) => TenantModel.fromJson(e))
          .toList();
      
      setState(() {
        _tenants = list;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error));
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _tenants.where((t) => 
      t.name.toLowerCase().contains(_searchController.text.toLowerCase())).toList();

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.tertiary,
        title: Text('Select Tenant', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search tenants...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                ),
              ),
              const SizedBox(height: 24),

              if (_loading) 
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else if (filtered.isEmpty)
                const Expanded(child: Center(child: Text('No tenants found')))
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final tenant = filtered[index];
                      final isSelected = _selectedTenantId == tenant.id;

                      return GestureDetector(
                        onTap: () => setState(() {
                          _selectedTenantId = tenant.id;
                          _selectedTenantName = tenant.name;
                        }),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: isSelected ? Border.all(color: AppColors.primary, width: 2) : Border.all(color: Colors.grey.shade200),
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2))],
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: isSelected ? AppColors.primary : Colors.blueGrey.shade700,
                                radius: 24,
                                child: Text(tenant.name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            tenant.name, 
                                            style: AppTextStyles.headlineSmall.copyWith(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isSelected) const Icon(Icons.check_circle, color: AppColors.primary, size: 20),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text('Code: ${tenant.companyCode ?? 'N/A'}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

              ElevatedButton(
                onPressed: _selectedTenantId == null ? null : () {
                  context.push('/admin/tenant-discovery', extra: {
                    'tenantId': _selectedTenantId,
                    'tenantName': _selectedTenantName,
                    'tab': 0,
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Manage Discovery', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

