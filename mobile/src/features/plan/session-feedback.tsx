import { useState } from 'react';
import { AccessibilityInfo, StyleSheet, Text, View } from 'react-native';
import type { SessionFeedback } from '@/api/plans';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { EffortScale } from '@/components/ui/effort-scale';
import { Field } from '@/components/ui/field';
import { Reveal } from '@/components/ui/reveal';
import { TextButton } from '@/components/ui/text-button';
import { Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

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
    <Text style={[styles.strong, { color: c.dangerText }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
      {message}
    </Text>
  );
}

// Session effort with the shared scale (B22): words and level bars, never a
// bare number. Optional: a second tap on the chosen level clears it.
function EffortField({ value, onChange }: { value: number | null; onChange: (value: number | null) => void }) {
  const c = useColors();

  return (
    <View style={styles.group}>
      <Text style={[styles.strong, { color: c.ink }]}>{t('feedback.effort')}</Text>
      <EffortScale
        value={value}
        label={t('feedback.effort')}
        onChange={(level) => onChange(level === value ? null : level)}
      />
      {value !== null ? <Text style={[styles.hint, { color: c.inkMuted }]}>{t('feedback.effortHint')}</Text> : null}
    </View>
  );
}

type FeedbackProps = FocusProps & {
  saved: SessionFeedback | null | undefined;
  busy: boolean;
  /** Resolves to the error to show, or null once saved. */
  onSave: (input: SessionFeedback) => Promise<string | null>;
};

// Effort (RPE) and comment of a session already done.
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
        <EffortField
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
});
