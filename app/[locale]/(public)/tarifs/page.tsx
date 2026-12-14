import { getTranslations, getLocale } from 'next-intl/server';
import { Link } from '@/i18n/navigation';
import { localeToPrefix } from '@/lib/utils/locale';
import { createClient } from '@/lib/supabase/server';
import { formatFCFA } from '@/lib/utils/format';
import SubscribeButtons from '@/components/pricing/SubscribeButtons';
import { isCardPaymentEnabled } from '@/lib/stripe/server';

export default async function TarifsPage() {
  const t = await getTranslations('PricingPage');
  const locale = await getLocale();
  // Après connexion, le visiteur revient ici pour choisir sa formule.
  const loginHref = `/login?next=${encodeURIComponent(`${localeToPrefix(locale)}/tarifs`)}`;
  const supabase = createClient();
  const { data: plans } = await supabase
    .from('plans')
    .select('*')
    .eq('is_active', true)
    .order('sort_order');

  const {
    data: { user },
  } = await supabase.auth.getUser();

  let photographerId: string | null = null;
  let activePlanId: string | null = null;

  if (user) {
    const { data: photographer } = await supabase
      .from('photographers')
      .select('id')
      .eq('profile_id', user.id)
      .single();

    if (photographer) {
      photographerId = photographer.id;
      const { data: subscription } = await supabase
        .from('subscriptions')
        .select('plan_id')
        .eq('photographer_id', photographer.id)
        .eq('status', 'active')
        .single();
      activePlanId = subscription?.plan_id ?? null;
    }
  }

  return (
    <div className="container-sn py-16">
      <h1 className="text-center text-3xl font-bold text-sn-slate dark:text-white">
        {t('title')}
      </h1>
      <div className="mt-10 grid gap-6 sm:grid-cols-3 lg:grid-cols-5">
        {(plans ?? []).map((plan) => (
          <div key={plan.id} className="card-hover surface-card rounded-2xl p-6 text-center shadow-sm">
            <p className="font-bold text-sn-teal">{plan.name}</p>
            <p className="mt-2 text-2xl font-extrabold text-sn-slate dark:text-white">
              {formatFCFA(plan.price_fcfa)}
              <span className="text-sm font-normal text-gray-400">{t('perMonth')}</span>
            </p>
            <ul className="mt-4 space-y-1 text-left text-xs text-gray-500 dark:text-gray-400">
              <li>{plan.max_events ? `${plan.max_events} ${t('events')}` : t('unlimitedEvents')}</li>
              <li>{plan.max_storage_gb ? `${plan.max_storage_gb} ${t('storage')}` : t('unlimitedStorage')}</li>
              <li>{plan.max_photos ? `${plan.max_photos} ${t('photos')}` : t('unlimitedPhotos')}</li>
            </ul>
            {plan.id === activePlanId ? (
              <p className="btn-secondary mt-6 w-full cursor-default text-sm opacity-70">
                {t('currentPlan')}
              </p>
            ) : photographerId ? (
              <SubscribeButtons planId={plan.id} cardEnabled={isCardPaymentEnabled()} />
            ) : (
              <Link href={user ? '/register' : loginHref} className="btn-primary mt-6 w-full text-sm">
                {t('choose')}
              </Link>
            )}
          </div>
        ))}
        {!plans?.length && (
          <p className="col-span-full text-center text-gray-400">{t('comingSoon')}</p>
        )}
      </div>

      {photographerId && !activePlanId && (
        <p className="mt-8 text-center text-sm">
          <Link href="/dashboard" className="text-gray-400 underline hover:text-sn-orange">
            {t('skipPlan')}
          </Link>
        </p>
      )}
    </div>
  );
}
