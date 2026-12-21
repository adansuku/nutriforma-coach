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
import { errorMessage } from '@/api/client';
import { MESSAGE_MAX_LENGTH, type Message } from '@/api/messages';
import { EmptyState } from '@/components/ui/empty-state';
import { ErrorState } from '@/components/ui/error-state';
import { InlineNotice } from '@/components/ui/inline-notice';
import { MessageBubble } from '@/components/ui/message-bubble';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { Pressed, Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { composerKeyProps } from './composer-keys';
import { anchorHref, anchorLabel, dayHeading, timeOf } from './messages';
import { useThread } from './use-thread';

// Thread with the coach (NUTRI-060): chronological bubbles, anchored messages
// that open the plan day they talk about, and the composer.
export function MessagesScreen() {
  const c = useColors();
  const router = useRouter();
  const reduceMotion = useReducedMotion();
  const { messages, initialCount, status, kind, readOnly, send, reload } = useThread();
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
    } catch (e) {
      setError(errorMessage(e));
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
    if (status === 'loading') return <ThreadSkeleton />;
    if (status === 'no-coach') {
      return <EmptyState icon="people-outline" title={t('messages.noCoachTitle')} message={t('messages.noCoachBody')} />;
    }
    if (status === 'error') return <ErrorState kind={kind} onRetry={reload} />;
    if (messages.length === 0) {
      return <EmptyState icon="chatbubbles-outline" title={t('messages.emptyTitle')} message={t('messages.emptyBody')} />;
    }
    return messages.map((message, index) => {
      const previous = messages[index - 1];
      const heading = dayHeading(message.created_at);
      const showHeading = !previous || dayHeading(previous.created_at) !== heading;
      // Bubbles of the first load do not animate in.
      const fresh = initialCount !== null && index >= initialCount;
      const bubble = (
        <MessageBubble
          body={message.body}
          time={timeOf(message.created_at)}
          mine={message.mine}
          author={message.sender.name?.trim() || undefined}
        >
          {message.anchor ? (
            <Pressable
              onPress={() => openAnchor(message)}
              accessibilityRole="button"
              accessibilityLabel={t('messages.anchorOpen', { label: anchorLabel(message.anchor) })}
              style={({ pressed }) => [styles.anchor, { backgroundColor: c.background }, pressed && styles.pressed]}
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
        </MessageBubble>
      );
      return (
        <View key={message.id} style={styles.message}>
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

  // Only a loaded thread can be answered: never while loading, without a
  // coach or after a failed load (C31).
  const showComposer = status === 'ready';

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
        {anchorNote ? <InlineNotice message={anchorNote} /> : null}
        {body()}
      </ScrollView>

      {showComposer ? (
        readOnly ? (
          <View style={[styles.composer, { borderColor: c.border }]}>
            <Text style={[styles.text, { color: c.inkMuted }]}>{t('messages.readOnly')}</Text>
          </View>
        ) : (
          <View style={[styles.composer, { borderColor: c.border }]}>
            {error ? <InlineNotice tone="danger" title={t('messages.sendError')} message={error} /> : null}
            {tooLong ? (
              <Text style={[styles.error, { color: c.dangerText }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
                {t('messages.tooLong', { max: MESSAGE_MAX_LENGTH })}
              </Text>
            ) : null}
            <View style={styles.inputRow}>
              <TextInput
                value={draft}
                onChangeText={setDraft}
                multiline
                // Web: Enter sends, Shift+Enter breaks the line (C34).
                {...composerKeyProps(submit)}
                accessibilityLabel={t('messages.composerLabel')}
                placeholder={t('messages.composerPlaceholder')}
                placeholderTextColor={c.inkMuted}
                style={[styles.input, { backgroundColor: c.surface, color: c.ink }, tooLong && { borderColor: c.dangerText }]}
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
                  pressed && styles.pressed,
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
              <Text style={[styles.counter, { color: tooLong ? c.dangerText : c.inkMuted }]}>
                {t('messages.counter', { count: draft.length, max: MESSAGE_MAX_LENGTH })}
              </Text>
            ) : null}
          </View>
        )
      ) : null}
    </KeyboardAvoidingView>
  );
}

// Bubbles in loading (C32): theirs on the left, mine on the right, so the
// shape of a thread is there before the text.
function ThreadSkeleton() {
  return (
    <Skeleton style={styles.skeleton}>
      {(['theirs', 'mine', 'theirs', 'mine'] as const).map((side, index) => (
        <SkeletonBlock
          key={index}
          width={index % 3 === 0 ? '70%' : '55%'}
          height={index === 2 ? 72 : 48}
          radius={Radius.lg}
          onBackground
          style={side === 'mine' ? styles.skeletonMine : null}
        />
      ))}
    </Skeleton>
  );
}

// The root column already caps the width at AppMaxWidth (C33).
const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: {
    paddingHorizontal: Spacing.screen,
    paddingTop: Spacing.two,
    paddingBottom: Spacing.four,
    gap: Spacing.two,
    flexGrow: 1,
  },
  skeleton: { gap: Spacing.three },
  skeletonMine: { alignSelf: 'flex-end' },
  message: { gap: Spacing.two },
  dayHeading: { ...Type.secondaryStrong, textAlign: 'center', marginTop: Spacing.two },
  anchor: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    // A full 48 px target inside the bubble (C30).
    minHeight: TouchTarget,
    borderRadius: Radius.sm,
    paddingHorizontal: Spacing.two,
    paddingVertical: Spacing.one,
  },
  anchorText: { ...Type.secondaryStrong, flex: 1 },
  composer: {
    borderTopWidth: 1,
    paddingHorizontal: Spacing.screen,
    paddingVertical: Spacing.three,
    gap: Spacing.two,
  },
  text: Type.body,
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
  pressed: Pressed,
});
