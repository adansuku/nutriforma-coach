import { useRouter } from 'expo-router';
import { useCallback, useEffect, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import { ApiError } from '@/api/client';
import { previewClientInvitation, type InvitationPreview } from '@/api/coach';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Reveal } from '@/components/ui/reveal';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { InvitationCard } from './invitation-card';
import { coachDisplayName, isValidInvitationCode } from './invitation';
import { useAcceptInvitation } from './use-accept-invitation';

type LoadError = 'notFound' | 'network';

// Landing of an invitation link. Logged in: preview + accept, then «Tu
// entrenador». Logged out: preview + create an account carrying the code (the
// backend accepts it inside registration).
export function JoinScreen({ code }: { code: string }) {
  const c = useColors();
  const router = useRouter();
  const { user, hasProfile, loading: authLoading, refreshUser } = useAuth();

  const [preview, setPreview] = useState<InvitationPreview | null>(null);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState<LoadError | null>(null);

  const load = useCallback(async () => {
    if (!isValidInvitationCode(code)) {
      setLoadError('notFound');
      setLoading(false);
      return;
    }
    try {
      setPreview(await previewClientInvitation(code));
      setLoadError(null);
    } catch (e) {
      setLoadError(e instanceof ApiError && e.status === 404 ? 'notFound' : 'network');
    } finally {
      setLoading(false);
    }
  }, [code]);

  // Every setState in load runs after an await or for a malformed code once.
  // eslint-disable-next-line react-hooks/set-state-in-effect
  useEffect(() => { load(); }, [load]);

  const { accept, acceptingCode, errorFor } = useAcceptInvitation(async () => {
    await refreshUser().catch(() => {});
    // A brand-new account still needs its profile: let the entry gate route it.
    router.replace(hasProfile === false ? '/' : '/(app)/coach');
  });

  const goHome = () => router.replace('/');

  const renderBody = () => {
    if (loading || authLoading) {
      return <ActivityIndicator color={c.green} />;
    }

    if (loadError === 'notFound') {
      return (
        <Card title={t('join.notFoundTitle')}>
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('join.notFoundBody')}</Text>
          <Button label={t('join.goHome')} onPress={goHome} fullWidth />
        </Card>
      );
    }

    if (loadError === 'network' || !preview) {
      return (
        <Card title={t('coach.previewError')}>
          <Button
            label={t('coach.retry')}
            onPress={() => {
              setLoading(true);
              load();
            }}
            fullWidth
          />
        </Card>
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
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <View style={styles.brand}>
        <View style={[styles.mark, { backgroundColor: c.green }]}>
          <Text style={[styles.markText, { color: c.onGreen }]}>N</Text>
        </View>
        <Text style={[styles.title, { color: c.ink }]} accessibilityRole="header">
          {t(user && preview?.viewer_relation ? 'join.teamTitle' : 'join.title')}
        </Text>
      </View>
      {renderBody()}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: {
    flexGrow: 1,
    justifyContent: 'center',
    padding: 28,
    gap: Spacing.five,
    maxWidth: 460,
    width: '100%',
    alignSelf: 'center',
  },
  brand: { alignItems: 'center', gap: 10 },
  mark: { width: 56, height: 56, borderRadius: Radius.lg, alignItems: 'center', justifyContent: 'center' },
  markText: Type.subtitle,
  title: { ...Type.title, textAlign: 'center' },
  stack: { gap: Spacing.three },
  body: Type.body,
  centered: { textAlign: 'center' },
  strong: Type.secondaryStrong,
});
