import { useState } from 'react';
import { AccessibilityInfo, Pressable, StyleSheet, Text, View } from 'react-native';
import type { SessionFeedback } from '@/api/plans';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { Field } from '@/components/ui/field';
import { Reveal } from '@/components/ui/reveal';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

const RPE_VALUES = Array.from({ length: 10 }, (_, index) => index + 1);
const COMMENT_MAX = 1000;

type FocusProps = { onFocus: () => void; onBlur: () => void };

function CommentField({
  value,
  onChange,
  onFocus,
  onBlur,
}: FocusProps & { value: string; onChange: (value: string) => void }) {
  return (
    <Field
      label={t('feedback.comment')}
      value={value}
      onChangeText={onChange}
      onFocus={onFocus}
      onBlur={onBlur}
      placeholder={t('feedback.commentPlaceholder')}
      maxLength={COMMENT_MAX}
      multiline
      numberOfLines={3}
      onSurface
    />
  );
}

function ErrorText({ message }: { message: string | null }) {
  const c = useColors();
  if (!message) return null;

  return (
    <Text style={[styles.strong, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
      {message}
    </Text>
  );
}

// One tap picks the effort, a second tap on it clears it (RPE is optional).
function RpeSelector({ value, onChange }: { value: number | null; onChange: (value: number | null) => void }) {
  const c = useColors();

  return (
    <View style={styles.group}>
      <Text style={[styles.strong, { color: c.ink }]}>{t('feedback.effort')}</Text>
      <View style={styles.scale} accessibilityRole="radiogroup" accessibilityLabel={t('feedback.effort')}>
        {RPE_VALUES.map((level) => {
          const selected = value === level;
          return (
            <Pressable
              key={level}
              onPress={() => onChange(selected ? null : level)}
              accessibilityRole="radio"
              accessibilityLabel={t('training.effortSingle', { value: level })}
              accessibilityState={{ checked: selected }}
              style={({ pressed }) => [
                styles.level,
                { backgroundColor: selected ? c.green : c.background },
                pressed && styles.pressed,
              ]}
            >
              <Text style={[styles.levelLabel, { color: selected ? c.onGreen : c.ink }]}>{level}</Text>
            </Pressable>
          );
        })}
      </View>
      <Text style={[styles.hint, { color: c.inkMuted }]}>{t('feedback.effortHint')}</Text>
    </View>
  );
}

type FeedbackProps = FocusProps & {
  saved: SessionFeedback | null | undefined;
  busy: boolean;
  /** Resolves to the error to show, or null once saved. */
  onSave: (input: SessionFeedback) => Promise<string | null>;
};

// RPE and comment of a session already done.
export function FeedbackForm({ saved, busy, onSave, onFocus, onBlur }: FeedbackProps) {
  const [rpe, setRpe] = useState(saved?.rpe ?? null);
  const [comment, setComment] = useState(saved?.comment ?? '');
  const [status, setStatus] = useState<{ saved: boolean; error: string | null }>({ saved: false, error: null });
  const c = useColors();

  const edit = () => setStatus({ saved: false, error: null });

  const save = async () => {
    edit();
    const error = await onSave({ rpe, comment: comment.trim() || null });
    setStatus({ saved: error === null, error });
    if (error === null) AccessibilityInfo.announceForAccessibility(t('feedback.saved'));
  };

  return (
    <Reveal>
      <Card title={t('feedback.title')}>
        <RpeSelector
          value={rpe}
          onChange={(value) => {
            setRpe(value);
            edit();
          }}
        />
        <CommentField
          value={comment}
          onChange={(value) => {
            setComment(value);
            edit();
          }}
          onFocus={onFocus}
          onBlur={onBlur}
        />
        <ErrorText message={status.error} />
        {status.saved ? (
          <Reveal>
            <Text style={[styles.strong, { color: c.greenText }]} accessibilityLiveRegion="polite">
              {t('feedback.saved')}
            </Text>
          </Reveal>
        ) : null}
        <Button label={t('feedback.save')} variant="secondary" loading={busy} onPress={save} fullWidth />
      </Card>
    </Reveal>
  );
}

type SkipProps = FocusProps & {
  comment: string;
  error: string | null;
  busy: boolean;
  onChange: (value: string) => void;
  onConfirm: () => void;
  onCancel: () => void;
};

// «No la he hecho»: an optional reason before marking the session as skipped.
export function SkipForm({ comment, error, busy, onChange, onConfirm, onCancel, onFocus, onBlur }: SkipProps) {
  return (
    <Reveal>
      <Card title={t('feedback.skipTitle')}>
        <CommentField value={comment} onChange={onChange} onFocus={onFocus} onBlur={onBlur} />
        <ErrorText message={error} />
        <Button label={t('feedback.skipConfirm')} variant="secondary" loading={busy} onPress={onConfirm} fullWidth />
        <TextButton label={t('common.cancel')} tone="muted" onPress={onCancel} />
      </Card>
    </Reveal>
  );
}

const styles = StyleSheet.create({
  group: { gap: Spacing.two },
  strong: Type.secondaryStrong,
  hint: Type.secondary,
  scale: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
  level: {
    width: TouchTarget,
    height: TouchTarget,
    borderRadius: Radius.sm,
    alignItems: 'center',
    justifyContent: 'center',
  },
  levelLabel: Type.bodyStrong,
  pressed: { opacity: 0.8 },
});
