SELECT 'Vendor' as type, business_name as name FROM vendor_profiles WHERE id = '17fa9e6b-622d-4537-a725-2ae93409089c'
UNION ALL
SELECT 'Tenant' as type, name as name FROM tenants WHERE id = '17fa9e6b-622d-4537-a725-2ae93409089c';
