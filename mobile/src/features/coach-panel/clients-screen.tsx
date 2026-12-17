import { Ionicons } from '@expo/vector-icons';
import { useFocusEffect, useRouter } from 'expo-router';
import { useCallback, useMemo, useState } from 'react';
import { StyleSheet, Text, TextInput, View } from 'react-native';
import { listClients, type ClientStatus, type CoachClient } from '@/api/clients';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Chip } from '@/components/ui/chip';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t, type Key } from '@/i18n';
import { clientMeta, clientName, filterClients, joinParts, statusLabel } from './format';
import { InviteClientSheet } from './invite-client-sheet';
import { canInviteClients, useCurrentOrganization } from './organization';
import { Avatar, CenteredSpinner, LoadError, NoOrganization, PanelPage, PanelRow, StatusBadge } from './ui';

const FILTERS: { status: ClientStatus; label: Key }[] = [
  { status: 'active', label: 'panel.clients.filter.active' },
  { status: 'invited', label: 'panel.clients.filter.invited' },
  { status: 'archived', label: 'panel.clients.filter.archived' },
];

const ALL_STATUSES: ClientStatus[] = ['invited', 'active', 'archived'];

/**
 * Coach panel «Clientes». Loads every link in reach once (archived included)
 * and filters on the client: the status chips and the search answer instantly.
 */
export function ClientsScreen() {
  const c = useColors();
  const router = useRouter();
  const { user } = useAuth();
  const organization = useCurrentOrganization();
  const organizationId = organization?.id ?? null;

  const [clients, setClients] = useState<CoachClient[] | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(false);
  const [refreshing, setRefreshing] = useState(false);
  const [statuses, setStatuses] = useState<ReadonlySet<ClientStatus>>(() => new Set<ClientStatus>(['active', 'invited']));
  const [query, setQuery] = useState('');
  const [inviting, setInviting] = useState(false);

  const load = useCallback(async () => {
    if (!organizationId) {
      setLoading(false);
      return;
    }
    try {
      setClients(await listClients(organizationId, ALL_STATUSES));
      setError(false);
    } catch {
      setError(true);
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  }, [organizationId]);

  useFocusEffect(useCallback(() => { load(); }, [load]));

  const visible = useMemo(() => filterClients(clients ?? [], statuses, query), [clients, statuses, query]);

  const toggle = (status: ClientStatus) => {
    setStatuses((current) => {
      const next = new Set(current);
      if (next.has(status)) {
        if (next.size === 1) return current; // keep at least one status selected
        next.delete(status);
      } else {
        next.add(status);
      }
      return next;
    });
  };

  if (loading) return <CenteredSpinner />;

  const canInvite = canInviteClients(organization?.role);
  const showCoach = organization?.role !== 'coach';
  const openInvite = () => setInviting(true);

  const actions = canInvite && organizationId ? <Button label={t('panel.clients.invite')} onPress={openInvite} /> : null;
  const total = clients?.length ?? 0;

  return (
    <PanelPage
      title={t('panel.clients.title')}
      subtitle={
        clients
          ? visible.length === 1
            ? t('panel.clients.countOne')
            : t('panel.clients.count', { count: visible.length })
          : undefined
      }
      actions={actions}
      refreshing={refreshing}
      onRefresh={() => {
        setRefreshing(true);
        load();
      }}
    >
      {!organizationId ? (
        <NoOrganization />
      ) : !clients ? (
        error ? (
          <LoadError
            onRetry={() => {
              setLoading(true);
              load();
            }}
          />
        ) : null
      ) : total === 0 ? (
        <Card title={t('panel.clients.emptyTitle')}>
          <Text style={[Type.body, { color: c.inkMuted }]}>{canInvite ? t('panel.clients.emptyBody') : t('panel.home.emptyBodyAssigned')}</Text>
          {canInvite ? (
            <View style={styles.inline}>
              <Button label={t('panel.clients.invite')} onPress={openInvite} />
            </View>
          ) : null}
        </Card>
      ) : (
        <View style={styles.list}>
          <View style={styles.toolbar}>
            <View style={[styles.search, { backgroundColor: c.surface }]}>
              <Ionicons name="search" size={20} color={c.inkMuted} />
              <TextInput
                value={query}
                onChangeText={setQuery}
                placeholder={t('panel.clients.searchPlaceholder')}
                placeholderTextColor={c.inkMuted}
                accessibilityLabel={t('panel.clients.search')}
                autoCapitalize="none"
                autoCorrect={false}
                style={[Type.body, styles.searchInput, { color: c.ink }]}
              />
            </View>
            <View style={styles.chips} accessibilityLabel={t('panel.clients.filterLabel')} role="group">
              {FILTERS.map((filter) => (
                <Chip
                  key={filter.status}
                  label={t(filter.label)}
                  selected={statuses.has(filter.status)}
                  onPress={() => toggle(filter.status)}
                />
              ))}
            </View>
          </View>

          {visible.length === 0 ? (
            <Text style={[Type.body, { color: c.inkMuted }]} accessibilityLiveRegion="polite">
              {query.trim() ? t('panel.clients.noResults', { query: query.trim() }) : t('panel.clients.emptyFilter')}
            </Text>
          ) : (
            <View style={[styles.rows, { borderColor: c.border }]}>
              {visible.map((link) => {
                const name = clientName(link);
                const status = statusLabel(link);
                const email = link.client?.email ?? link.email;
                const coach =
                  showCoach && link.coach.id !== user?.id
                    ? t('panel.clients.coachedBy', { name: link.coach.name?.trim() || link.coach.email })
                    : null;
                return (
                  <PanelRow
                    key={link.id}
                    leading={<Avatar name={name} />}
                    title={name}
                    detail={joinParts([email !== name ? email : null, link.status === 'invited' && !link.email ? t('panel.clients.codeOnly') : null])}
                    meta={joinParts([clientMeta(link), coach])}
                    right={<StatusBadge status={link.status} label={status} />}
                    onPress={() => router.push({ pathname: '/panel/clients/[id]', params: { id: link.id } })}
                    accessibilityLabel={t('panel.clients.rowAccessible', { name, status })}
                  />
                );
              })}
            </View>
          )}
        </View>
      )}

      {inviting && organizationId ? (
        <InviteClientSheet
          organizationId={organizationId}
          onClose={() => setInviting(false)}
          onCreated={(link) => setClients((current) => [link, ...(current ?? [])])}
        />
      ) : null}
    </PanelPage>
  );
}

const styles = StyleSheet.create({
  inline: { flexDirection: 'row' },
  list: { gap: Spacing.three },
  toolbar: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', gap: Spacing.three },
  search: {
    flexGrow: 1,
    flexBasis: 280,
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    borderRadius: Radius.pill,
    paddingHorizontal: Spacing.three,
    minHeight: 48,
  },
  searchInput: { flex: 1, minHeight: 48 },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
  rows: { borderWidth: 1, borderRadius: Radius.lg, overflow: 'hidden' },
});
