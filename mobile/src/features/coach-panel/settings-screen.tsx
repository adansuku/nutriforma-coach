import { useFocusEffect } from 'expo-router';
import { useCallback, useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import type { MembershipRole } from '@/api/auth';
import {
  createMemberInvitation,
  listMemberInvitations,
  listMemberships,
  removeMembership,
  revokeMemberInvitation,
  updateMembershipRole,
  type InvitableRole,
  type MemberInvitation,
  type Membership,
} from '@/api/organizations';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Chip } from '@/components/ui/chip';
import { Field } from '@/components/ui/field';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { apiErrorMessage, formatDate, joinParts, roleLabel } from './format';
import { canManageMembers, useCurrentOrganization } from './organization';
import {
  Avatar,
  CenteredSpinner,
  ConfirmAction,
  LoadError,
  NoOrganization,
  Notice,
  PanelPage,
  SectionTitle,
  SelectableValue,
} from './ui';

const MEMBER_ROLES: MembershipRole[] = ['owner', 'coach', 'assistant'];
const INVITABLE_ROLES: InvitableRole[] = ['coach', 'assistant'];

/**
 * Coach panel «Ajustes»: organization, members and member invitations. The
 * owner manages them; everybody else gets a read-only list.
 */
export function SettingsScreen() {
  const c = useColors();
  const { user, refreshUser } = useAuth();
  const organization = useCurrentOrganization();
  const organizationId = organization?.id ?? null;
  const isOwner = canManageMembers(organization?.role);

  const [members, setMembers] = useState<Membership[] | null>(null);
  const [invitations, setInvitations] = useState<MemberInvitation[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(false);
  const [busyKey, setBusyKey] = useState<string | null>(null);
  const [rowError, setRowError] = useState<{ key: string; message: string } | null>(null);

  const [email, setEmail] = useState('');
  const [role, setRole] = useState<InvitableRole>('coach');
  const [inviteError, setInviteError] = useState<string | null>(null);
  const [created, setCreated] = useState<MemberInvitation | null>(null);

  const load = useCallback(async () => {
    if (!organizationId) {
      setLoading(false);
      return;
    }
    try {
      const [memberList, invitationList] = await Promise.all([
        listMemberships(organizationId),
        isOwner ? listMemberInvitations(organizationId) : Promise.resolve([]),
      ]);
      setMembers(memberList);
      setInvitations(invitationList);
      setError(false);
    } catch {
      setError(true);
    } finally {
      setLoading(false);
    }
  }, [organizationId, isOwner]);

  useFocusEffect(useCallback(() => { load(); }, [load]));

  // One write at a time; its error shows next to the row it belongs to.
  const run = async (key: string, action: () => Promise<void>) => {
    if (busyKey) return;
    setBusyKey(key);
    setRowError(null);
    try {
      await action();
    } catch (e) {
      setRowError({ key, message: apiErrorMessage(e, 'panel.settings.actionError') });
    } finally {
      setBusyKey(null);
    }
  };

  const changeRole = (member: Membership, next: MembershipRole) => {
    if (!organizationId || member.role === next) return;
    run(member.id, async () => {
      const updated = await updateMembershipRole(organizationId, member.id, next);
      setMembers((current) => current?.map((m) => (m.id === updated.id ? updated : m)) ?? null);
      // My own role drives the panel (owner-only actions): re-read the user.
      if (member.user.id === user?.id) await refreshUser().catch(() => {});
    });
  };

  const remove = (member: Membership) => {
    if (!organizationId) return;
    run(member.id, async () => {
      await removeMembership(organizationId, member.id);
      setMembers((current) => current?.filter((m) => m.id !== member.id) ?? null);
    });
  };

  const revoke = (invitation: MemberInvitation) => {
    if (!organizationId) return;
    run(invitation.id, async () => {
      await revokeMemberInvitation(organizationId, invitation.id);
      setInvitations((current) => current.filter((i) => i.id !== invitation.id));
      if (created?.id === invitation.id) setCreated(null);
    });
  };

  const invite = () => {
    if (!organizationId) return;
    const address = email.trim();
    if (!address) {
      setInviteError(t('panel.settings.emailRequired'));
      return;
    }
    setInviteError(null);
    run('invite', async () => {
      try {
        const invitation = await createMemberInvitation(organizationId, { email: address, role });
        // A new invitation for the same email revokes the previous one.
        setInvitations((current) => [invitation, ...current.filter((i) => i.email !== invitation.email)]);
        setCreated(invitation);
        setEmail('');
      } catch (e) {
        setInviteError(apiErrorMessage(e, 'panel.settings.actionError'));
      }
    });
  };

  if (loading) return <CenteredSpinner />;

  const errorFor = (key: string) =>
    rowError?.key === key ? (
      <Text style={[Type.secondaryStrong, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
        {rowError.message}
      </Text>
    ) : null;

  return (
    <PanelPage title={t('panel.settings.title')} maxWidth={880}>
      {!organization ? (
        <NoOrganization />
      ) : (
        <>
          <Card title={t('panel.settings.organization')}>
            <Text style={[Type.bodyStrong, { color: c.ink }]}>{organization.name}</Text>
            <Text style={[Type.secondary, { color: c.inkMuted }]}>
              {t('panel.settings.yourRole', { role: roleLabel(organization.role) })}
            </Text>
          </Card>

          {!members ? (
            error ? (
              <LoadError
                onRetry={() => {
                  setLoading(true);
                  load();
                }}
              />
            ) : null
          ) : (
            <View style={styles.section}>
              <SectionTitle>{t('panel.settings.members')}</SectionTitle>
              {!isOwner ? <Notice tone="neutral">{t('panel.settings.readOnly')}</Notice> : null}
              <View style={[styles.box, { borderColor: c.border }]}>
                {members.map((member) => {
                  const name = member.user.name?.trim() || member.user.email || t('panel.unnamedMember');
                  const isMe = member.user.id === user?.id;
                  return (
                    <View key={member.id} style={[styles.member, { borderColor: c.border }]}>
                      <View style={styles.memberHead}>
                        <Avatar name={name} />
                        <View style={styles.memberText}>
                          <Text style={[Type.bodyStrong, { color: c.ink }]}>
                            {isMe ? t('panel.settings.memberYou', { name }) : name}
                          </Text>
                          <Text style={[Type.secondary, { color: c.inkMuted }]}>{member.user.email}</Text>
                        </View>
                        {!isOwner ? (
                          <Text style={[Type.secondaryStrong, { color: c.ink }]}>{roleLabel(member.role)}</Text>
                        ) : null}
                      </View>
                      {isOwner ? (
                        <View style={styles.memberActions}>
                          <View
                            style={styles.chips}
                            role="radiogroup"
                            accessibilityLabel={t('panel.settings.roleOf', { name })}
                          >
                            {MEMBER_ROLES.map((option) => (
                              <Chip
                                key={option}
                                label={roleLabel(option)}
                                selected={member.role === option}
                                disabled={busyKey !== null}
                                onPress={() => changeRole(member, option)}
                              />
                            ))}
                          </View>
                          {!isMe ? (
                            <ConfirmAction
                              label={t('panel.settings.remove')}
                              title={t('panel.settings.removeConfirmTitle', { name })}
                              body={t('panel.settings.removeConfirmBody')}
                              confirmLabel={t('panel.settings.removeConfirm')}
                              onConfirm={() => remove(member)}
                              busy={busyKey === member.id}
                            />
                          ) : null}
                        </View>
                      ) : null}
                      {errorFor(member.id)}
                    </View>
                  );
                })}
              </View>
            </View>
          )}

          {isOwner && members ? (
            <>
              <View style={styles.section}>
                <SectionTitle>{t('panel.settings.invitations')}</SectionTitle>
                {invitations.length === 0 ? (
                  <Text style={[Type.secondary, { color: c.inkMuted }]}>{t('panel.settings.invitationsEmpty')}</Text>
                ) : (
                  <View style={[styles.box, { borderColor: c.border }]}>
                    {invitations.map((invitation) => (
                      <View key={invitation.id} style={[styles.member, { borderColor: c.border }]}>
                        <View style={styles.memberHead}>
                          <View style={styles.memberText}>
                            <Text style={[Type.bodyStrong, { color: c.ink }]}>{invitation.email}</Text>
                            <Text style={[Type.secondary, { color: c.inkMuted }]}>
                              {joinParts([
                                roleLabel(invitation.role),
                                t('panel.settings.invitationExpires', { date: formatDate(invitation.expires_at) }),
                              ])}
                            </Text>
                          </View>
                          <TextButton
                            label={t('panel.settings.revoke')}
                            tone="danger"
                            disabled={busyKey !== null}
                            onPress={() => revoke(invitation)}
                          />
                        </View>
                        {errorFor(invitation.id)}
                      </View>
                    ))}
                  </View>
                )}
              </View>

              <Card title={t('panel.settings.inviteTitle')}>
                <Field
                  label={t('panel.settings.inviteEmail')}
                  value={email}
                  onChangeText={setEmail}
                  autoCapitalize="none"
                  autoComplete="email"
                  keyboardType="email-address"
                  placeholder={t('panel.settings.inviteEmailPlaceholder')}
                />
                <Text style={[Type.secondaryStrong, { color: c.ink }]}>{t('panel.settings.inviteRole')}</Text>
                <View style={styles.chips} role="radiogroup" accessibilityLabel={t('panel.settings.inviteRole')}>
                  {INVITABLE_ROLES.map((option) => (
                    <Chip key={option} label={roleLabel(option)} selected={role === option} onPress={() => setRole(option)} />
                  ))}
                </View>
                {inviteError ? (
                  <Text style={[Type.secondaryStrong, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
                    {inviteError}
                  </Text>
                ) : null}
                <View style={styles.inline}>
                  <Button label={t('panel.settings.inviteSubmit')} onPress={invite} loading={busyKey === 'invite'} />
                </View>
                {created ? (
                  <View style={styles.created}>
                    <Notice>{t('panel.settings.inviteDone', { email: created.email })}</Notice>
                    <SelectableValue label={t('panel.settings.token')} value={created.token} />
                  </View>
                ) : null}
              </Card>
            </>
          ) : null}
        </>
      )}
    </PanelPage>
  );
}

const styles = StyleSheet.create({
  section: { gap: Spacing.two },
  box: { borderWidth: 1, borderRadius: Radius.lg, overflow: 'hidden' },
  member: { padding: Spacing.three, gap: Spacing.two, borderBottomWidth: StyleSheet.hairlineWidth },
  memberHead: { flexDirection: 'row', alignItems: 'center', gap: Spacing.three },
  memberText: { flex: 1, gap: Spacing.half },
  memberActions: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', justifyContent: 'space-between', gap: Spacing.two },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
  inline: { flexDirection: 'row' },
  created: { gap: Spacing.two },
});
