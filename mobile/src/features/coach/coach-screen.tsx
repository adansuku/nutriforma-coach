import { useFocusEffect, useRouter } from 'expo-router';
import { useCallback, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import { getCoach, unlinkCoach, type CoachLink, type CoachStatus } from '@/api/coach';
import { ApiError } from '@/api/client';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { CoachCard } from './coach-card';
import { CodeForm } from './code-form';
import { InvitationCard } from './invitation-card';
import { coachDisplayName } from './invitation';
import { useAcceptInvitation } from './use-accept-invitation';

// «Tu entrenador»: the active coach link (with unlink), or — without a coach —
// the code entry plus the invitations addressed to the user's email.
export function CoachScreen() {
  const c = useColors();
  const { user, refreshUser } = useAuth();
  const router = useRouter();

  const [status, setStatus] = useState<CoachStatus | null>(null);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);
  const [unlinking, setUnlinking] = useState(false);
  const [unlinkError, setUnlinkError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const load = useCallback(async () => {
    try {
      setStatus(await getCoach());
      setLoadError(false);
    } catch {
      setLoadError(true);
    } finally {
      setLoading(false);
    }
  }, []);

  // Refetch on focus: an invitation accepted from /join lands here.
  useFocusEffect(useCallback(() => { load(); }, [load]));

  // The user JSON carries `coach` too (profile row, plan gating): keep both in
  // step after any change. A failed user refresh must not hide the new state.
  const refreshAll = async () => {
    await Promise.all([load(), refreshUser().catch(() => {})]);
  };

  const { accept, acceptingCode, errorFor } = useAcceptInvitation(async (coach: CoachLink) => {
    setNotice(t('coach.accepted', { name: coachDisplayName(coach.coach_name) }));
    await refreshAll();
  });

  const unlink = async () => {
    if (unlinking) return;
    setUnlinking(true);
    setUnlinkError(null);
    try {
      await unlinkCoach();
      setNotice(t('coach.unlinked'));
      await refreshAll();
    } catch (e) {
      // 404: already unlinked elsewhere — just show the current state.
      if (e instanceof ApiError && e.status === 404) {
        await refreshAll();
      } else {
        setUnlinkError(t('coach.unlinkError'));
      }
    } finally {
      setUnlinking(false);
    }
  };

  // Loading keeps the header, so «back» is always there (A7).
  if (loading) {
    return (
      <View style={[styles.screen, { backgroundColor: c.background }]}>
        <ScreenHeader title={t('coach.title')} />
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      </View>
    );
  }

  const coach = status?.coach ?? null;
  const pending = status?.pending_invitations ?? [];

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('coach.title')} />
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        {loadError && !status ? (
          <Card title={t('coach.loadErrorTitle')}>
            <Text style={[styles.body, { color: c.inkMuted }]}>{t('coach.loadErrorBody')}</Text>
            <Button
              label={t('coach.retry')}
              onPress={() => {
                setLoading(true);
                load();
              }}
            />
          </Card>
        ) : (
          <>
            {notice ? (
              <Reveal style={[styles.notice, { backgroundColor: c.greenSoft }]}>
                <Text style={[styles.noticeText, { color: c.greenText }]} accessibilityLiveRegion="polite">
                  {notice}
                </Text>
              </Reveal>
            ) : null}

            {coach ? (
              <CoachCard
                coach={coach}
                onWrite={() => router.push('/(app)/messages')}
                onUnlink={unlink}
                unlinking={unlinking}
                error={unlinkError}
              />
            ) : (
              <>
                <Card title={t('coach.emptyTitle')}>
                  <Text style={[styles.body, { color: c.inkMuted }]}>{t('coach.emptyBody')}</Text>
                  <CodeForm
                    userEmail={user?.email}
                    accept={accept}
                    acceptingCode={acceptingCode}
                    errorFor={errorFor}
                  />
                </Card>

                {pending.length > 0 ? (
                  <View style={styles.section}>
                    <Text style={[styles.sectionTitle, { color: c.ink }]} accessibilityRole="header">
                      {t('coach.pendingTitle')}
                    </Text>
                    {pending.map((invitation) => (
                      <InvitationCard
                        key={invitation.code}
                        coachName={coachDisplayName(invitation.coach_name)}
                        organizationName={invitation.organization_name}
                        expiresAt={invitation.expires_at}
                        onAccept={() => accept(invitation.code)}
                        accepting={acceptingCode === invitation.code}
                        disabled={acceptingCode !== null}
                        error={errorFor(invitation.code)}
                      />
                    ))}
                  </View>
                ) : null}
              </>
            )}
          </>
        )}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  screen: { flex: 1 },
  container: {
    padding: 20,
    gap: Spacing.three,
    paddingBottom: 40,
    maxWidth: 640,
    width: '100%',
    alignSelf: 'center',
  },
  body: Type.body,
  section: { gap: Spacing.two },
  sectionTitle: Type.subtitle,
  notice: { borderRadius: Radius.md, padding: 14 },
  noticeText: Type.secondaryStrong,
});
