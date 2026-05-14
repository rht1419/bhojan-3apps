-- AlterTable
ALTER TABLE "tenants" ADD COLUMN "company_code" TEXT;

-- CreateIndex
CREATE UNIQUE INDEX "tenants_company_code_key" ON "tenants"("company_code");
