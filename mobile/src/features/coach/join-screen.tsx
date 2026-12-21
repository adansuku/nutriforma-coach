import { useRouter } from 'expo-router';
import { StyleSheet, Text } from 'react-native';
import { previewClientInvitation } from '@/api/coach';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { EmptyState } from '@/components/ui/empty-state';
import { ErrorState } from '@/components/ui/error-state';
import { Reveal } from '@/components/ui/reveal';
import { SkeletonCard } from '@/components/ui/skeleton';
import { TextButton } from '@/components/ui/text-button';
import { Spacing, Type } from '@/constants/theme';
import { AuthShell } from '@/features/auth/auth-shell';
import { useResource } from '@/hooks/use-resource';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { InvitationCard } from './invitation-card';
import { coachDisplayName, isValidInvitationCode } from './invitation';
import { useAcceptInvitation } from './use-accept-invitation';

// Landing of an invitation link. Logged in: preview + accept, then «Tu
// entrenador». Logged out: preview + create an account carrying the code (the
// backend accepts it inside registration). Same brand shell as the access
// screens (A30).
export function JoinScreen({ code }: { code: string }) {
  const c = useColors();
  const router = useRouter();
  const { user, hasProfile, loading: authLoading, refreshUser } = useAuth();

  // A malformed code or a 404 is «not found» (data null), never a load error.
  const invitation = useResource(
    () => (isValidInvitationCode(code) ? previewClientInvitation(code) : Promise.resolve(null)),
    [code],
    { notFoundAsEmpty: true },
  );
  const preview = invitation.data;

  const { accept, acceptingCode, errorFor } = useAcceptInvitation(async () => {
    await refreshUser().catch(() => {});
    // A brand-new account still needs its profile: let the entry gate route it.
    router.replace(hasProfile === false ? '/' : '/(app)/coach');
  });

  const goHome = () => router.replace('/');

  const renderBody = () => {
    // Announced as «Cargando…» (A31).
    if (invitation.status === 'loading' || authLoading) return <SkeletonCard lines={3} />;

    if (invitation.status === 'error') {
      // Offline and timeout keep their own title (what to check); otherwise
      // say what could not be done. The body always says what to do.
      const kind = invitation.kind;
      return (
        <ErrorState
          kind={kind}
          title={kind === 'offline' || kind === 'timeout' ? undefined : t('join.loadErrorTitle')}
          onRetry={invitation.reload}
        />
      );
    }

    if (!preview) {
      return (
        <EmptyState
          icon="link-outline"
          title={t('join.notFoundTitle')}
          message={t('join.notFoundBody')}
          actionLabel={t('join.goHome')}
          onAction={goHome}
        />
      );
    }

    const open = preview.status === 'invited';
    const card = {
      coachName: coachDisplayName(preview.coach_name),
      organizationName: preview.organization_name,
      email: preview.email,
      status: preview.status,
      viewerRelation: preview.viewer_relation,
      expiresAt: preview.expires_at,
    };

    if (!user) {
      return (
        <Reveal style={styles.stack}>
          <InvitationCard {...card} />
          {open ? (
            <>
              <Text style={[styles.body, styles.centered, { color: c.inkMuted }]}>
                {t('join.loggedOutBody', { name: coachDisplayName(preview.coach_name) })}
              </Text>
              <Button
                label={t('join.createAccount')}
                onPress={() => router.push({ pathname: '/login', params: { mode: 'register', code } })}
                fullWidth
              />
              <TextButton
                label={t('join.signIn')}
                onPress={() => router.push({ pathname: '/login', params: { code } })}
              />
            </>
          ) : (
            <TextButton label={t('join.goHome')} tone="muted" onPress={goHome} />
          )}
        </Reveal>
      );
    }

    // The sender (or a teammate) opened the link: nothing to accept.
    if (preview.viewer_relation) {
      return (
        <Reveal style={styles.stack}>
          <InvitationCard {...card} />
          <Button label={t('join.goHome')} onPress={goHome} fullWidth />
        </Reveal>
      );
    }

    if (user.coach) {
      return (
        <Reveal style={styles.stack}>
          <InvitationCard {...card}>
            <Text style={[styles.strong, { color: c.ink }]}>
              {t('coach.alreadyLinked', { name: coachDisplayName(user.coach.coach_name) })}
            </Text>
            <Button label={t('coach.viewCoach')} onPress={() => router.replace('/(app)/coach')} fullWidth />
          </InvitationCard>
        </Reveal>
      );
    }

    return (
      <Reveal style={styles.stack}>
        <InvitationCard
          {...card}
          userEmail={user.email}
          onAccept={() => accept(code)}
          accepting={acceptingCode === code}
          disabled={acceptingCode !== null}
          error={errorFor(code)}
        />
        <TextButton label={t('join.goHome')} tone="muted" onPress={goHome} disabled={acceptingCode !== null} />
      </Reveal>
    );
  };

  return (
    <AuthShell subtitle={t(user && preview?.viewer_relation ? 'join.teamTitle' : 'join.title')}>
      {renderBody()}
    </AuthShell>
  );
}

const styles = StyleSheet.create({
  stack: { gap: Spacing.three },
  body: Type.body,
  centered: { textAlign: 'center' },
  strong: Type.secondaryStrong,
});
