import { Ionicons } from '@expo/vector-icons';
import { useRouter } from 'expo-router';
import { useRef, useState } from 'react';
import {
  ActivityIndicator,
  KeyboardAvoidingView,
  Platform,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { useReducedMotion } from 'react-native-reanimated';
import { MESSAGE_MAX_LENGTH, type Message } from '@/api/messages';
import { Button } from '@/components/ui/button';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { anchorHref, anchorLabel, dayHeading, timeOf } from './messages';
import { useThread } from './use-thread';

// Thread with the coach (NUTRI-060): chronological bubbles, anchored messages
// that open the plan day they talk about, and the composer.
export function MessagesScreen() {
  const c = useColors();
  const router = useRouter();
  const reduceMotion = useReducedMotion();
  const { messages, initialCount, status, readOnly, send, reload } = useThread();
  const [draft, setDraft] = useState('');
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [anchorNote, setAnchorNote] = useState<string | null>(null);
  const scroller = useRef<ScrollView>(null);

  const trimmed = draft.trim();
  const tooLong = draft.length > MESSAGE_MAX_LENGTH;
  const canSend = trimmed.length > 0 && !tooLong && !sending;

  const submit = async () => {
    if (!canSend) return;
    setSending(true);
    setError(null);
    try {
      await send(trimmed);
      setDraft('');
    } catch {
      setError(t('messages.sendError'));
    } finally {
      setSending(false);
    }
  };

  const openAnchor = async (message: Message) => {
    if (!message.anchor) return;
    setAnchorNote(null);
    const href = await anchorHref(message.anchor);
    if (href) {
      router.push(href);
    } else {
      setAnchorNote(t('messages.anchorMissing'));
      router.push('/(app)/plan');
    }
  };

  const body = () => {
    if (status === 'loading') return <ActivityIndicator color={c.green} style={styles.loader} />;
    if (status === 'no-coach') {
      return (
        <Reveal style={styles.empty}>
          <Ionicons name="people-outline" size={40} color={c.inkMuted} />
          <Text style={[styles.emptyTitle, { color: c.ink }]}>{t('messages.noCoachTitle')}</Text>
          <Text style={[styles.text, styles.center, { color: c.inkMuted }]}>{t('messages.noCoachBody')}</Text>
        </Reveal>
      );
    }
    if (status === 'error' && messages.length === 0) {
      return (
        <View style={styles.empty}>
          <Text style={[styles.text, styles.center, { color: c.inkMuted }]} accessibilityRole="alert">
            {t('messages.loadError')}
          </Text>
          <Button label={t('messages.retry')} variant="tertiary" onPress={reload} fullWidth />
        </View>
      );
    }
    if (messages.length === 0) {
      return (
        <Reveal style={styles.empty}>
          <Ionicons name="chatbubbles-outline" size={40} color={c.inkMuted} />
          <Text style={[styles.emptyTitle, { color: c.ink }]}>{t('messages.emptyTitle')}</Text>
          <Text style={[styles.text, styles.center, { color: c.inkMuted }]}>{t('messages.emptyBody')}</Text>
        </Reveal>
      );
    }
    return messages.map((message, index) => {
      const previous = messages[index - 1];
      const heading = dayHeading(message.created_at);
      const showHeading = !previous || dayHeading(previous.created_at) !== heading;
      const mine = message.mine;
      const time = timeOf(message.created_at);
      // Bubbles of the first load do not animate in.
      const fresh = initialCount !== null && index >= initialCount;
      const name = message.sender.name?.trim() || t('messages.fromCoach');
      const bubble = (
        <View style={[styles.row, mine ? styles.rowMine : styles.rowTheirs]}>
          <View
            style={[styles.bubble, { backgroundColor: mine ? c.greenSoftStrong : c.surface }]}
            accessible
            accessibilityLabel={
              mine
                ? t('messages.bubbleLabelMine', { body: message.body, time })
                : t('messages.bubbleLabelCoach', { name, body: message.body, time })
            }
          >
            {message.anchor ? (
              <Pressable
                onPress={() => openAnchor(message)}
                accessibilityRole="button"
                accessibilityLabel={t('messages.anchorOpen', { label: anchorLabel(message.anchor) })}
                style={({ pressed }) => [styles.anchor, { backgroundColor: c.background }, pressed && styles.dimmed]}
              >
                <Ionicons
                  name={message.anchor.type === 'session' ? 'barbell-outline' : 'restaurant-outline'}
                  size={18}
                  color={c.greenText}
                />
                <Text style={[styles.anchorText, { color: c.greenText }]} numberOfLines={2}>
                  {anchorLabel(message.anchor)}
                </Text>
                <Ionicons name="chevron-forward" size={16} color={c.greenText} />
              </Pressable>
            ) : null}
            <Text style={[styles.text, { color: c.ink }]} selectable>
              {message.body}
            </Text>
            <Text style={[styles.time, { color: c.inkMuted }]}>{time}</Text>
          </View>
        </View>
      );
      return (
        <View key={message.id}>
          {showHeading ? (
            <Text style={[styles.dayHeading, { color: c.inkMuted }]} accessibilityRole="header">
              {heading}
            </Text>
          ) : null}
          {fresh ? <Reveal>{bubble}</Reveal> : bubble}
        </View>
      );
    });
  };

  const showComposer = status !== 'no-coach' && status !== 'loading';

  return (
    <KeyboardAvoidingView
      style={[styles.screen, { backgroundColor: c.background }]}
      behavior={Platform.OS === 'ios' ? 'padding' : undefined}
    >
      <ScreenHeader title={t('messages.title')} fallback="/(app)/plan" />
      <ScrollView
        ref={scroller}
        contentContainerStyle={styles.container}
        keyboardShouldPersistTaps="handled"
        onContentSizeChange={() => scroller.current?.scrollToEnd({ animated: !reduceMotion })}
      >
        {anchorNote ? (
          <Text style={[styles.text, { color: c.inkMuted }]} accessibilityLiveRegion="polite">
            {anchorNote}
          </Text>
        ) : null}
        {body()}
      </ScrollView>

      {showComposer ? (
        readOnly ? (
          <View style={[styles.composer, { borderColor: c.border }]}>
            <Text style={[styles.text, { color: c.inkMuted }]}>{t('messages.readOnly')}</Text>
          </View>
        ) : (
          <View style={[styles.composer, { borderColor: c.border }]}>
            {error || tooLong ? (
              <Text style={[styles.error, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
                {tooLong ? t('messages.tooLong', { max: MESSAGE_MAX_LENGTH }) : error}
              </Text>
            ) : null}
            <View style={styles.inputRow}>
              <TextInput
                value={draft}
                onChangeText={setDraft}
                multiline
                accessibilityLabel={t('messages.composerLabel')}
                placeholder={t('messages.composerPlaceholder')}
                placeholderTextColor={c.inkMuted}
                style={[styles.input, { backgroundColor: c.surface, color: c.ink }, tooLong && { borderColor: c.danger }]}
              />
              <Pressable
                onPress={submit}
                disabled={!canSend}
                accessibilityRole="button"
                accessibilityLabel={sending ? t('messages.sending') : t('messages.send')}
                accessibilityState={{ disabled: !canSend, busy: sending }}
                style={({ pressed }) => [
                  styles.send,
                  { backgroundColor: canSend ? c.green : c.track },
                  pressed && styles.dimmed,
                ]}
              >
                {sending ? (
                  <ActivityIndicator color={c.onGreen} />
                ) : (
                  <Ionicons name="send" size={22} color={canSend ? c.onGreen : c.inkMuted} />
                )}
              </Pressable>
            </View>
            {draft.length > MESSAGE_MAX_LENGTH * 0.9 ? (
              <Text style={[styles.counter, { color: tooLong ? c.danger : c.inkMuted }]}>
                {t('messages.counter', { count: draft.length, max: MESSAGE_MAX_LENGTH })}
              </Text>
            ) : null}
          </View>
        )
      ) : null}
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: {
    padding: Spacing.three,
    gap: Spacing.two,
    paddingBottom: Spacing.four,
    maxWidth: 640,
    width: '100%',
    alignSelf: 'center',
    flexGrow: 1,
  },
  loader: { marginTop: Spacing.five },
  empty: { alignItems: 'center', gap: Spacing.two, paddingVertical: Spacing.five },
  emptyTitle: Type.subtitle,
  center: { textAlign: 'center' },
  text: Type.body,
  dayHeading: { ...Type.secondaryStrong, textAlign: 'center', marginVertical: Spacing.two },
  row: { flexDirection: 'row', marginBottom: Spacing.two },
  rowMine: { justifyContent: 'flex-end' },
  rowTheirs: { justifyContent: 'flex-start' },
  bubble: { maxWidth: '85%', borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  anchor: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    minHeight: TouchTarget - 8,
    borderRadius: Radius.sm,
    paddingHorizontal: Spacing.two,
    paddingVertical: Spacing.one,
  },
  anchorText: { ...Type.secondaryStrong, flex: 1 },
  time: { ...Type.secondary, alignSelf: 'flex-end' },
  composer: {
    borderTopWidth: 1,
    padding: Spacing.three,
    gap: Spacing.two,
    maxWidth: 640,
    width: '100%',
    alignSelf: 'center',
  },
  inputRow: { flexDirection: 'row', alignItems: 'flex-end', gap: Spacing.two },
  input: {
    flex: 1,
    minHeight: TouchTarget,
    maxHeight: 140,
    borderRadius: Radius.md,
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two,
    borderWidth: 1,
    borderColor: 'transparent',
    ...Type.body,
  },
  send: {
    width: TouchTarget,
    height: TouchTarget,
    borderRadius: Radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  error: Type.secondaryStrong,
  counter: { ...Type.secondary, textAlign: 'right' },
  dimmed: { opacity: 0.7 },
});
