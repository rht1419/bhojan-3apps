
import { PrismaClient, PromotionEventType } from '@prisma/client';
const prisma = new PrismaClient();

async function main() {
  const vendorId = 'f4b1a93d-f11d-4179-9444-c94d48508837';
  const promos = await prisma.promotion.findMany({
    where: {
      target_id: vendorId,
      is_active: true
    },
    take: 1
  });

  if (promos.length === 0) {
    console.log(`No active promotions found targeting Vendor ID: ${vendorId}. Please create one in the Admin App first.`);
    return;
  }

  const promoId = promos[0].id;
  console.log(`Adding 4 impressions for Protein Bar Promo: ${promos[0].title} (${promoId})`);

  for (let i = 0; i < 4; i++) {
    await prisma.promotionEvent.create({
      data: {
        promotion_id: promoId,
        event_type: PromotionEventType.IMPRESSION,
      }
    });
  }
  
  console.log('Successfully added 4 impressions!');
}

main().catch(console.error).finally(() => prisma.$disconnect());
