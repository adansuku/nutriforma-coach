import { useRouter } from 'expo-router';
import { useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { getCoach, unlinkCoach, type CoachLink } from '@/api/coach';
import { ApiError } from '@/api/client';
import { useAuth } from '@/auth/context';
import { Card } from '@/components/ui/card';
import { ErrorState } from '@/components/ui/error-state';
import { InlineNotice } from '@/components/ui/inline-notice';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SkeletonCard } from '@/components/ui/skeleton';
import { Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';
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

  // Refetch on focus: an invitation accepted from /join lands here.
  const status = useResource(getCoach, [], { onFocus: true });
  const [unlinking, setUnlinking] = useState(false);
  const [unlinkError, setUnlinkError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  // The user JSON carries `coach` too (profile row, plan gating): keep both in
  // step after any change. A failed user refresh must not hide the new state.
  const refreshAll = async () => {
    await Promise.all([status.reload(), refreshUser().catch(() => {})]);
  };

  const { accept, acceptingCode, errorFor } = useAcceptInvitation(async (coach: CoachLink) => {
    setNotice(t('coach.accepted', { name: coachDisplayName(coach.coach_name) }));
    await refreshAll();
  });

  const unlink = async () => {
    if (unlinking) return;
    setUnlinking(true);
    setUnlinkError(null);
    setNotice(null);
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

  const coach = status.data?.coach ?? null;
  const pending = status.data?.pending_invitations ?? [];

  const content = () => {
    if (status.status === 'loading') return <SkeletonCard lines={3} />;
    if (status.status === 'error') return <ErrorState kind={status.kind} onRetry={status.reload} />;

    return (
      <>
        {notice ? <InlineNotice tone="success" message={notice} /> : null}

        {coach ? (
          <CoachCard
            coach={coach}
            onWrite={() => router.push('/(app)/messages')}
            onUnlink={unlink}
            onCancelUnlink={() => setUnlinkError(null)}
            unlinking={unlinking}
            error={unlinkError}
          />
        ) : (
          <>
            <Card title={t('coach.emptyTitle')}>
              <Text style={[styles.body, { color: c.inkMuted }]}>{t('coach.emptyBody')}</Text>
              <CodeForm userEmail={user?.email} accept={accept} acceptingCode={acceptingCode} errorFor={errorFor} />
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
    );
  };

  // The header stays in every state, so «back» is always there (A7). The root
  // column already caps the width at AppMaxWidth (A60).
  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('coach.title')} />
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        {content()}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two, paddingBottom: Spacing.five, gap: Spacing.three },
  body: Type.body,
  section: { gap: Spacing.two },
  sectionTitle: Type.subtitle,
});
