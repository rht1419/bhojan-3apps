-- AlterEnum
ALTER TYPE "AppModule" ADD VALUE 'SSO';

-- AlterEnum
ALTER TYPE "AuditAction" ADD VALUE 'SSO_LOGIN_INITIATED';
ALTER TYPE "AuditAction" ADD VALUE 'SSO_LOGIN_SUCCESS';
ALTER TYPE "AuditAction" ADD VALUE 'SSO_LOGIN_FAILED';
ALTER TYPE "AuditAction" ADD VALUE 'SSO_CONFIG_CREATED';
ALTER TYPE "AuditAction" ADD VALUE 'SSO_CONFIG_UPDATED';
ALTER TYPE "AuditAction" ADD VALUE 'SSO_CONFIG_DELETED';
ALTER TYPE "AuditAction" ADD VALUE 'ACCOUNT_DEACTIVATED_SSO';

-- AlterEnum
ALTER TYPE "AuditModule" ADD VALUE 'SSO';

-- AlterEnum
ALTER TYPE "SSOProvider" ADD VALUE 'AZURE_AD';
ALTER TYPE "SSOProvider" ADD VALUE 'OKTA';
ALTER TYPE "SSOProvider" ADD VALUE 'GOOGLE_WORKSPACE';
ALTER TYPE "SSOProvider" ADD VALUE 'OIDC_GENERIC';

-- CreateTable
CREATE TABLE "tenant_sso_configs" (
    "id" TEXT NOT NULL,
    "tenant_id" TEXT NOT NULL,
    "provider" "SSOProvider" NOT NULL,
    "client_id" TEXT NOT NULL,
    "client_secret" TEXT NOT NULL,
    "discovery_url" TEXT NOT NULL,
    "attribute_map" JSONB NOT NULL DEFAULT '{}',
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "tenant_sso_configs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sso_deactivation_events" (
    "id" TEXT NOT NULL,
    "user_id" TEXT NOT NULL,
    "tenant_id" TEXT NOT NULL,
    "trigger" TEXT NOT NULL,
    "idp_error" TEXT,
    "notified_admins" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "sso_deactivation_events_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "tenant_sso_configs_tenant_id_key" ON "tenant_sso_configs"("tenant_id");

-- AddForeignKey
ALTER TABLE "tenant_sso_configs" ADD CONSTRAINT "tenant_sso_configs_tenant_id_fkey" FOREIGN KEY ("tenant_id") REFERENCES "tenants"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sso_deactivation_events" ADD CONSTRAINT "sso_deactivation_events_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sso_deactivation_events" ADD CONSTRAINT "sso_deactivation_events_tenant_id_fkey" FOREIGN KEY ("tenant_id") REFERENCES "tenants"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
