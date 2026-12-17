import { useFocusEffect, useLocalSearchParams, useRouter } from 'expo-router';
import { useCallback, useState } from 'react';
import { StyleSheet, Text, View, useWindowDimensions } from 'react-native';
import { ApiError } from '@/api/client';
import { archiveClient, getClientOverview, type ClientOverview, type PlanSummary } from '@/api/clients';
import { Card } from '@/components/ui/card';
import { Chip } from '@/components/ui/chip';
import { TextButton } from '@/components/ui/text-button';
import { Brand, Spacing, Type } from '@/constants/theme';
import { ALLERGIES, DIET_PREFS, EQUIPMENT, GOAL, LEVEL, SPORT } from '@/constants/profile-options';
import { formatWeight } from '@/features/checkin/format';
import { goalEventLabel } from '@/features/progress/labels';
import { LineChart } from '@/features/progress/line-chart';
import { useColors } from '@/hooks/use-colors';
import { t, type Key } from '@/i18n';
import {
  apiErrorMessage,
  clientMeta,
  clientName,
  formatDate,
  i18nOptionLabel,
  injuryAreaLabel,
  joinParts,
  optionLabel,
  statusLabel,
} from './format';
import { InviteLinks } from './invite-client-sheet';
import { canManageClients, useCurrentOrganization } from './organization';
import { Avatar, CenteredSpinner, ConfirmAction, LoadError, NoOrganization, Notice, PanelPage, StatusBadge } from './ui';

const ORIGIN_KEYS: Record<string, Key> = {
  engine: 'panel.client.planOrigin.engine',
  coach: 'panel.client.planOrigin.coach',
  ai: 'panel.client.planOrigin.ai',
};

/** Client file: everything the coach needs to know about one client. */
export function ClientFileScreen() {
  const c = useColors();
  const router = useRouter();
  const { id } = useLocalSearchParams<{ id: string }>();
  const linkId = String(id ?? '');
  const organization = useCurrentOrganization();
  const organizationId = organization?.id ?? null;
  const { width } = useWindowDimensions();

  const [overview, setOverview] = useState<ClientOverview | null>(null);
  const [loading, setLoading] = useState(true);
  const [notFound, setNotFound] = useState(false);
  const [error, setError] = useState(false);
  const [acting, setActing] = useState(false);
  const [actionError, setActionError] = useState<string | null>(null);

  const load = useCallback(async () => {
    if (!organizationId || !linkId) {
      setLoading(false);
      return;
    }
    try {
      setOverview(await getClientOverview(organizationId, linkId));
      setNotFound(false);
      setError(false);
    } catch (e) {
      if (e instanceof ApiError && e.status === 404) setNotFound(true);
      else setError(true);
    } finally {
      setLoading(false);
    }
  }, [organizationId, linkId]);

  useFocusEffect(useCallback(() => { load(); }, [load]));

  const archive = async () => {
    if (!organizationId || acting) return;
    setActing(true);
    setActionError(null);
    try {
      const updated = await archiveClient(organizationId, linkId);
      setOverview((current) => (current ? { ...current, client: updated } : current));
    } catch (e) {
      setActionError(apiErrorMessage(e, 'panel.client.actionError'));
    } finally {
      setActing(false);
    }
  };

  const back = (
    <View style={styles.back}>
      <TextButton label={t('panel.client.back')} onPress={() => router.navigate('/panel/clients')} />
    </View>
  );

  if (loading) return <CenteredSpinner />;

  if (!organizationId) {
    return (
      <PanelPage title={t('panel.nav.clients')} top={back}>
        <NoOrganization />
      </PanelPage>
    );
  }

  if (notFound || (!overview && !error)) {
    return (
      <PanelPage title={t('panel.client.notFoundTitle')} top={back} maxWidth={760}>
        <Text style={[Type.body, { color: c.inkMuted }]}>{t('panel.client.notFoundBody')}</Text>
      </PanelPage>
    );
  }

  if (!overview) {
    return (
      <PanelPage title={t('panel.nav.clients')} top={back}>
        <LoadError
          onRetry={() => {
            setLoading(true);
            load();
          }}
        />
      </PanelPage>
    );
  }

  const link = overview.client;
  const name = clientName(link);
  const email = link.client?.email ?? link.email;
  const canManage = canManageClients(organization?.role);
  const twoColumns = width >= 1100;
  const coachName = link.coach.name?.trim() || link.coach.email;

  const header = (
    <View style={styles.identity}>
      <Avatar name={name} size={56} />
      <View style={styles.identityText}>
        <View style={styles.identityRow}>
          <StatusBadge status={link.status} label={statusLabel(link)} />
        </View>
        <Text style={[Type.secondary, { color: c.inkMuted }]}>
          {joinParts([email !== name ? email : null, clientMeta(link), t('panel.client.coach', { name: coachName })])}
        </Text>
      </View>
    </View>
  );

  if (link.status === 'invited') {
    return (
      <PanelPage title={name} top={back} maxWidth={760}>
        {header}
        <Card title={t('panel.client.pendingTitle')}>
          <Text style={[Type.body, { color: c.inkMuted }]}>
            {link.expired ? t('panel.client.pendingExpired') : t('panel.client.pendingBody')}
          </Text>
          <InviteLinks link={link} />
          {canManage ? (
            <ConfirmAction
              label={t('panel.client.revoke')}
              title={t('panel.client.revokeConfirmTitle')}
              body={t('panel.client.revokeConfirmBody')}
              confirmLabel={t('panel.client.revokeConfirm')}
              onConfirm={archive}
              busy={acting}
              error={actionError}
            />
          ) : null}
        </Card>
      </PanelPage>
    );
  }

  const { profile } = overview;
  const weight = overview.progress.weight;
  const lastWeight = weight[weight.length - 1] ?? null;

  const left = (
    <View style={[styles.column, twoColumns && styles.columnWide]}>
      {!profile ? <Notice tone="neutral">{t('panel.client.noProfile')}</Notice> : null}

      <Card title={t('panel.client.objective')}>
        {profile?.goal ? <Text style={[Type.bodyStrong, { color: c.ink }]}>{optionLabel(GOAL, profile.goal)}</Text> : null}
        {overview.goals.length > 0 ? (
          overview.goals.map((goal) => (
            <Text key={goal.id} style={[Type.body, { color: c.ink }]}>
              {t('panel.client.goalTarget', { event: goalEventLabel(goal.event_type), date: formatDate(goal.target_date) })}
            </Text>
          ))
        ) : !profile?.goal ? (
          <Text style={[Type.secondary, { color: c.inkMuted }]}>{t('panel.client.goalNone')}</Text>
        ) : null}
      </Card>

      {profile ? (
        <Card title={t('panel.client.training')}>
          <Fact label={t('panel.client.sport')} value={optionLabel(SPORT, profile.sport)} />
          <Fact label={t('panel.client.level')} value={optionLabel(LEVEL, profile.level)} />
          <Fact
            label={t('panel.client.days')}
            value={profile.days_per_week != null ? t('panel.client.daysValue', { count: profile.days_per_week }) : t('common.unknown')}
          />
          <Fact
            label={t('panel.client.minutes')}
            value={
              profile.session_minutes != null
                ? t('panel.client.minutesValue', { minutes: profile.session_minutes })
                : t('common.unknown')
            }
          />
          <Fact label={t('panel.client.equipment')} value={optionLabel(EQUIPMENT, profile.equipment)} />
        </Card>
      ) : null}

      <Card title={t('panel.client.injuries')}>
        {overview.injuries.length === 0 ? (
          <Text style={[Type.secondary, { color: c.inkMuted }]}>{t('panel.client.injuriesNone')}</Text>
        ) : (
          overview.injuries.map((injury) => (
            <Text key={injury.id} style={[Type.body, { color: c.ink }]}>
              {joinParts([injuryAreaLabel(injury.area), injury.note?.trim()])}
            </Text>
          ))
        )}
      </Card>

      {profile ? (
        <Card title={t('panel.client.diet')}>
          <ChipList label={t('panel.client.dietLabel')} values={profile.diet_prefs.map((v) => i18nOptionLabel(DIET_PREFS, v))} />
          <ChipList label={t('panel.client.allergiesLabel')} values={profile.allergies.map((v) => i18nOptionLabel(ALLERGIES, v))} />
        </Card>
      ) : null}
    </View>
  );

  const right = (
    <View style={[styles.column, twoColumns && styles.columnWide]}>
      <Card title={t('panel.client.weight')}>
        {weight.length === 0 ? (
          <Text style={[Type.secondary, { color: c.inkMuted }]}>{t('panel.client.weightEmpty')}</Text>
        ) : (
          <>
            <Text style={[Type.secondaryStrong, { color: c.ink }]}>
              {t('panel.client.weightLast', { value: formatWeight(lastWeight!.value), date: formatDate(lastWeight!.date) })}
            </Text>
            <View accessibilityLabel={t('panel.client.weight')}>
              <LineChart data={weight} color={Brand.green} height={140} />
            </View>
          </>
        )}
      </Card>

      <Card title={t('panel.client.checkins')}>
        {overview.checkins.length === 0 ? (
          <Text style={[Type.secondary, { color: c.inkMuted }]}>{t('panel.client.checkinsEmpty')}</Text>
        ) : (
          overview.checkins.map((checkin) => (
            <View key={checkin.id} style={[styles.checkin, { borderColor: c.border }]}>
              <Text style={[Type.bodyStrong, { color: c.ink }]}>
                {joinParts([t('panel.home.checkinWeek', { week: checkin.week }), formatDate(checkin.date)])}
              </Text>
              <Text style={[Type.secondary, { color: c.inkMuted }]}>
                {joinParts([
                  checkin.weight != null ? t('panel.client.checkinWeight', { value: formatWeight(checkin.weight) }) : null,
                  checkin.adherence != null ? t('panel.home.checkinAdherence', { value: checkin.adherence }) : null,
                  checkin.energy != null ? t('panel.home.checkinEnergy', { value: checkin.energy }) : null,
                ]) || t('common.unknown')}
              </Text>
            </View>
          ))
        )}
      </Card>

      <Card title={t('panel.client.plans')}>
        <PlanFact label={t('panel.client.planTraining')} plan={overview.plans.training} />
        <PlanFact
          label={t('panel.client.planNutrition')}
          plan={overview.plans.nutrition}
          extra={
            overview.plans.nutrition?.target_kcal != null
              ? t('panel.client.planKcal', { kcal: overview.plans.nutrition.target_kcal })
              : null
          }
        />
      </Card>
    </View>
  );

  return (
    <PanelPage title={name} top={back}>
      {header}
      {link.status === 'archived' ? <Notice tone="neutral">{t('panel.client.archivedNotice')}</Notice> : null}

      <View style={[styles.columns, twoColumns && styles.columnsWide]}>
        {left}
        {right}
      </View>

      {link.status === 'active' && canManage ? (
        <ConfirmAction
          label={t('panel.client.archive')}
          title={t('panel.client.archiveConfirmTitle', { name })}
          body={t('panel.client.archiveConfirmBody')}
          confirmLabel={t('panel.client.archiveConfirm')}
          onConfirm={archive}
          busy={acting}
          error={actionError}
        />
      ) : null}
    </PanelPage>
  );
}

function Fact({ label, value }: { label: string; value: string }) {
  const c = useColors();
  return (
    <View style={styles.fact}>
      <Text style={[Type.secondary, { color: c.inkMuted }]}>{label}</Text>
      <Text style={[Type.bodyStrong, { color: c.ink }]}>{value}</Text>
    </View>
  );
}

function ChipList({ label, values }: { label: string; values: string[] }) {
  const c = useColors();
  return (
    <View style={styles.chipBlock}>
      <Text style={[Type.secondary, { color: c.inkMuted }]}>{label}</Text>
      {values.length === 0 ? (
        <Text style={[Type.bodyStrong, { color: c.ink }]}>{t('panel.client.none')}</Text>
      ) : (
        <View style={styles.chips}>
          {values.map((value) => (
            <Chip key={value} label={value} />
          ))}
        </View>
      )}
    </View>
  );
}

function PlanFact({ label, plan, extra }: { label: string; plan: PlanSummary | null; extra?: string | null }) {
  const origin = plan ? (ORIGIN_KEYS[plan.origin] ? t(ORIGIN_KEYS[plan.origin]) : plan.origin) : null;
  return (
    <Fact
      label={label}
      value={
        plan
          ? joinParts([
              origin,
              t('panel.client.planRange', { from: formatDate(plan.starts_on), to: formatDate(plan.ends_on) }),
              extra,
            ])
          : t('panel.client.planNone')
      }
    />
  );
}

const styles = StyleSheet.create({
  back: { flexDirection: 'row', marginLeft: -Spacing.three, marginBottom: -Spacing.three },
  identity: { flexDirection: 'row', alignItems: 'center', gap: Spacing.three },
  identityText: { flex: 1, gap: Spacing.one },
  identityRow: { flexDirection: 'row' },
  columns: { gap: Spacing.three },
  columnsWide: { flexDirection: 'row', alignItems: 'flex-start' },
  column: { gap: Spacing.three },
  columnWide: { flex: 1, minWidth: 0 },
  fact: { flexDirection: 'row', justifyContent: 'space-between', gap: Spacing.three, flexWrap: 'wrap' },
  chipBlock: { gap: Spacing.one },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
  checkin: { gap: Spacing.half, paddingVertical: Spacing.two, borderBottomWidth: StyleSheet.hairlineWidth },
});
