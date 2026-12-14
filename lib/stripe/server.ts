import Stripe from 'stripe';

export const stripe = new Stripe(process.env.STRIPE_SECRET_KEY!, {
  apiVersion: '2024-06-20',
  typescript: true,
});

// Le paiement par carte n'est proposé que si Stripe est entièrement
// configuré : sans le secret du webhook, un paiement réussi ne serait
// jamais confirmé côté site.
export function isCardPaymentEnabled() {
  return Boolean(process.env.STRIPE_SECRET_KEY && process.env.STRIPE_WEBHOOK_SECRET);
}
