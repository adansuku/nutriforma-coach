import { StyleSheet, Text, View } from 'react-native';
import type { InvitationStatus, ViewerRelation } from '@/api/coach';
import { Button } from '@/components/ui/button';
import { Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { emailMismatch, formatExpires, invitationStatusMessage } from './invitation';

type Props = {
  coachName: string;
  organizationName: string;
  email?: string | null;
  status?: InvitationStatus;
  // Own or same-team invitation: explain it and offer no accept action.
  viewerRelation?: ViewerRelation | null;
  expiresAt?: string | null;
  // Signed-in user's email; enables the email-restriction check.
  userEmail?: string;
  // Omit to show the invitation without an accept action (logged out).
  onAccept?: () => void;
  accepting?: boolean;
  disabled?: boolean;
  error?: string | null;
  children?: React.ReactNode;
};

/** Initials avatar so the coach reads as a person, not a setting. */
export function CoachAvatar({ name }: { name: string }) {
  const c = useColors();
  const initial = name.trim().charAt(0).toUpperCase() || 'N';

  return (
    <View
      style={[styles.avatar, { backgroundColor: c.greenSoftStrong }]}
      accessibilityElementsHidden
      importantForAccessibility="no-hide-descendants"
    >
      <Text style={[styles.avatarText, { color: c.greenText }]}>{initial}</Text>
    </View>
  );
}

// One client invitation: who invites, from which organization, whether it is
// still open, and the accept action. Shared by «Tu entrenador» and /join.
export function InvitationCard({
  coachName,
  organizationName,
  email = null,
  status = 'invited',
  viewerRelation,
  expiresAt,
  userEmail,
  onAccept,
  accepting,
  disabled,
  error,
  children,
}: Props) {
  const c = useColors();
  const closedMessage = invitationStatusMessage(status);
  const wrongAccount = emailMismatch(email, userEmail);
  // It wins over status and email texts, which speak to an invitee.
  const relationMessage =
    viewerRelation === 'own'
      ? t('coach.ownInvitation')
      : viewerRelation === 'member'
        ? t('coach.memberInvitation', { organization: organizationName })
        : null;
  const open = closedMessage === null && relationMessage === null;
  const expires = open ? formatExpires(expiresAt) : null;

  return (
    <View style={[styles.card, { backgroundColor: c.surface }]}>
      <View style={styles.header}>
        <CoachAvatar name={coachName} />
        <View style={styles.headerText}>
          <Text style={[styles.title, { color: c.ink }]} accessibilityRole="header">
            {t('coach.invitationTitle', { name: coachName })}
          </Text>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{organizationName}</Text>
        </View>
      </View>

      {open ? (
        <Text style={[styles.body, { color: c.ink }]}>{t('coach.invitationBody', { name: coachName })}</Text>
      ) : (
        <Text style={[styles.strong, { color: c.ink }]}>{relationMessage ?? closedMessage}</Text>
      )}

      {open && email ? (
        <Text style={[styles.muted, { color: wrongAccount ? c.danger : c.inkMuted }]}>
          {wrongAccount ? t('coach.invitationWrongEmail', { email }) : t('coach.invitationFor', { email })}
        </Text>
      ) : null}

      {expires ? <Text style={[styles.muted, { color: c.inkMuted }]}>{expires}</Text> : null}

      {error ? (
        <Text style={[styles.strong, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
          {error}
        </Text>
      ) : null}

      {open && onAccept && !wrongAccount ? (
        <Button
          label={t('coach.accept')}
          onPress={onAccept}
          loading={accepting}
          disabled={disabled}
          fullWidth
        />
      ) : null}

      {children}
    </View>
  );
}

const styles = StyleSheet.create({
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  header: { flexDirection: 'row', alignItems: 'center', gap: Spacing.three },
  headerText: { flex: 1, gap: Spacing.half },
  avatar: {
    width: 52,
    height: 52,
    borderRadius: Radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  avatarText: Type.subtitle,
  title: Type.subtitle,
  body: Type.body,
  muted: Type.secondary,
  strong: Type.secondaryStrong,
});
