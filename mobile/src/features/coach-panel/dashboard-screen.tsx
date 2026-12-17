import { Ionicons } from '@expo/vector-icons';
import { useFocusEffect, useRouter } from 'expo-router';
import { useCallback, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import type { Dashboard } from '@/api/dashboard';
import { getDashboard } from '@/api/dashboard';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Radius, Spacing, Type } from '@/constants/theme';
import { sessionLabel } from '@/features/hoy/hoy';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { alertText, displayClientName, formatDate, joinParts } from './format';
import { canInviteClients, useCurrentOrganization } from './organization';
import { CenteredSpinner, LoadError, NoOrganization, PanelPage, PanelRow, SectionTitle } from './ui';

type Row = { key: string; linkId: string; name: string; detail: string };

/** Coach panel «Inicio»: counts and what needs attention this week. */
export function DashboardScreen() {
  const c = useColors();
  const router = useRouter();
  const { user } = useAuth();
  const organization = useCurrentOrganization();
  const organizationId = organization?.id ?? null;

  const [data, setData] = useState<Dashboard | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(false);
  const [refreshing, setRefreshing] = useState(false);

  const load = useCallback(async () => {
    if (!organizationId) {
      setLoading(false);
      return;
    }
    try {
      setData(await getDashboard(organizationId));
      setError(false);
    } catch {
      setError(true);
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  }, [organizationId]);

  // Refetch every time the coach comes back to Inicio.
  useFocusEffect(useCallback(() => { load(); }, [load]));

  const openClient = (linkId: string) => router.push({ pathname: '/panel/clients/[id]', params: { id: linkId } });

  const name = user?.name?.trim();
  const title = name ? t('panel.home.greetingNamed', { name }) : t('panel.home.greeting');

  if (loading) return <CenteredSpinner />;

  const page = (children: React.ReactNode) => (
    <PanelPage
      title={title}
      subtitle={t('panel.home.subtitle')}
      refreshing={refreshing}
      onRefresh={() => {
        setRefreshing(true);
        load();
      }}
    >
      {children}
    </PanelPage>
  );

  if (!organizationId) return page(<NoOrganization />);
  if (!data) {
    return page(
      error ? (
        <LoadError
          onRetry={() => {
            setLoading(true);
            load();
          }}
        />
      ) : null,
    );
  }

  const checkins: Row[] = data.pending_checkins.map((item) => ({
    key: item.checkin_id,
    linkId: item.coach_client_id,
    name: displayClientName(item.client_name),
    detail: joinParts([
      item.week != null ? t('panel.home.checkinWeek', { week: item.week }) : null,
      formatDate(item.date),
      item.adherence != null ? t('panel.home.checkinAdherence', { value: item.adherence }) : null,
      item.energy != null ? t('panel.home.checkinEnergy', { value: item.energy }) : null,
    ]),
  }));
  const sessions: Row[] = data.skipped_sessions.map((item) => ({
    key: item.session_id,
    linkId: item.coach_client_id,
    name: displayClientName(item.client_name),
    detail: joinParts([item.name?.trim() || sessionLabel(item.type), formatDate(item.date)]),
  }));
  const alerts: Row[] = data.alerts.map((item, index) => ({
    key: `${item.kind}-${item.coach_client_id}-${index}`,
    linkId: item.coach_client_id,
    name: displayClientName(item.client_name),
    detail: joinParts([alertText(item), formatDate(item.date)]),
  }));

  const noClients = data.counts.active_clients === 0 && data.counts.invited_clients === 0;

  return page(
    <>
      <View style={styles.stats}>
        <Stat
          label={t('panel.home.activeClients')}
          value={data.counts.active_clients}
          icon="people-outline"
          onPress={() => router.navigate('/panel/clients')}
        />
        <Stat
          label={t('panel.home.invitedClients')}
          value={data.counts.invited_clients}
          icon="mail-unread-outline"
          onPress={() => router.navigate('/panel/clients')}
        />
      </View>

      {noClients ? (
        <Card title={t('panel.home.emptyTitle')}>
          <Text style={[Type.body, { color: c.inkMuted }]}>{canInviteClients(organization?.role) ? t('panel.home.emptyBody') : t('panel.home.emptyBodyAssigned')}</Text>
          <View style={styles.inline}>
            <Button label={t('panel.home.emptyCta')} onPress={() => router.navigate('/panel/clients')} />
          </View>
        </Card>
      ) : null}

      <View style={styles.sections}>
        <Section title={t('panel.home.checkinsTitle')} empty={t('panel.home.checkinsEmpty')} rows={checkins} onOpen={openClient} />
        <Section title={t('panel.home.sessionsTitle')} empty={t('panel.home.sessionsEmpty')} rows={sessions} onOpen={openClient} />
        <Section title={t('panel.home.alertsTitle')} empty={t('panel.home.alertsEmpty')} rows={alerts} onOpen={openClient} />
      </View>
    </>,
  );
}

function Stat({
  label,
  value,
  icon,
  onPress,
}: {
  label: string;
  value: number;
  icon: React.ComponentProps<typeof Ionicons>['name'];
  onPress: () => void;
}) {
  const c = useColors();
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="link"
      accessibilityLabel={t('panel.home.count', { label, count: value })}
      style={({ pressed, hovered }: { pressed: boolean; hovered?: boolean }) => [
        styles.stat,
        { backgroundColor: pressed || hovered ? c.greenSoft : c.surface },
      ]}
    >
      <Ionicons name={icon} size={22} color={c.greenText} />
      <Text style={[Type.title, { color: c.ink }]}>{value}</Text>
      <Text style={[Type.secondaryStrong, { color: c.inkMuted }]}>{label}</Text>
    </Pressable>
  );
}

function Section({
  title,
  empty,
  rows,
  onOpen,
}: {
  title: string;
  empty: string;
  rows: Row[];
  onOpen: (linkId: string) => void;
}) {
  const c = useColors();
  return (
    <View style={[styles.section, { borderColor: c.border }]}>
      <SectionTitle>{title}</SectionTitle>
      {rows.length === 0 ? (
        <Text style={[Type.secondary, { color: c.inkMuted }]}>{empty}</Text>
      ) : (
        <View>
          {rows.map((row) => (
            <PanelRow
              key={row.key}
              title={row.name}
              detail={row.detail}
              onPress={() => onOpen(row.linkId)}
              accessibilityLabel={t('panel.home.rowAccessible', { name: row.name, detail: row.detail })}
            />
          ))}
        </View>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  stats: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.three },
  stat: {
    flexGrow: 1,
    flexBasis: 220,
    borderRadius: Radius.lg,
    padding: Spacing.four,
    gap: Spacing.one,
  },
  inline: { flexDirection: 'row' },
  sections: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.three, alignItems: 'flex-start' },
  section: {
    flexGrow: 1,
    flexBasis: 300,
    borderWidth: 1,
    borderRadius: Radius.lg,
    padding: Spacing.three,
    gap: Spacing.two,
  },
});
