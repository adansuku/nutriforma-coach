import { Ionicons } from '@expo/vector-icons';
import { useCallback, useEffect, useRef, useState } from 'react';
import {
  AccessibilityInfo,
  KeyboardAvoidingView,
  Platform,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import { useReducedMotion } from 'react-native-reanimated';
import { useFocusEffect, useLocalSearchParams, useRouter } from 'expo-router';
import { ApiError, errorKind, type ErrorKind } from '@/api/client';
import * as completionsApi from '@/api/completions';
import * as exercisesApi from '@/api/exercises';
import * as feedbackApi from '@/api/feedback';
import * as plansApi from '@/api/plans';
import * as substitutionsApi from '@/api/substitutions';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { CheckButton } from '@/components/ui/check-button';
import { Chip } from '@/components/ui/chip';
import { ConfirmBlock } from '@/components/ui/confirm-block';
import { EmptyState } from '@/components/ui/empty-state';
import { ErrorState } from '@/components/ui/error-state';
import { InlineNotice } from '@/components/ui/inline-notice';
import { MetricRow, MetricTile } from '@/components/ui/metric-tile';
import { PhotoCard } from '@/components/ui/photo-card';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { TextButton } from '@/components/ui/text-button';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { takeChange } from '@/features/plan/change-notice';
import { CoachTag } from '@/features/plan/coach-tag';
import {
  isDone,
  isSkipped,
  pendingExercises,
  withExerciseState,
  withSessionState,
} from '@/features/plan/completion';
import { useInFlight } from '@/features/plan/use-in-flight';
import { EXERCISE_REASONS } from '@/features/plan/substitution-reasons';
import { equipmentLabel, intensityLabel } from '@/features/plan/labels';
import { countsExercises, describeDose, encodeDose, sessionTotals } from '@/features/plan/prescription';
import { FeedbackForm, SkipForm } from '@/features/plan/session-feedback';
import { SessionGuide } from '@/features/plan/session-guide';
import { Alternative, SubstitutionSheet } from '@/features/plan/substitution-sheet';
import { isSessionToday, sessionDate, sessionTitle, trainingTitle, weekdayAndDay, weekSessions } from '@/features/hoy/hoy';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';

type RowProps = {
  item: plansApi.PlannedExercise;
  index: number;
  isCurrent: boolean;
  busy: boolean;
  canChange: boolean;
  /** The session is done or skipped (B19): the check only shows the state. */
  closed: boolean;
  checked: boolean;
  notesTitle: string;
  onChange: () => void;
  onToggle: () => void;
  onLayoutY: (y: number) => void;
};

// Read-only twin of CheckButton for a closed session: same circle, announced
// as a disabled checkbox. (CheckButton has no `disabled` state.)
function DoneMark({ checked, label }: { checked: boolean; label: string }) {
  const c = useColors();

  return (
    <View
      accessible
      accessibilityRole="checkbox"
      accessibilityLabel={label}
      accessibilityState={{ checked, disabled: true }}
      style={styles.mark}
    >
      <View
        style={[
          styles.circle,
          checked
            ? { backgroundColor: c.green, borderColor: c.green }
            : { backgroundColor: c.background, borderColor: c.control },
        ]}
      >
        {checked ? <Ionicons name="checkmark" size={22} color={c.onGreen} /> : null}
      </View>
    </View>
  );
}

// One numbered exercise: name, its prescription in plain language (the volume
// and load big, the rest in a line), «Cambiar» and the done check on the
// right. The exercise in progress is tinted and tagged «Ahora».
function ExerciseRow(props: RowProps) {
  const { item, index, isCurrent, busy, canChange, closed, checked, notesTitle, onChange, onToggle, onLayoutY } = props;
  const c = useColors();
  const router = useRouter();
  const notes = item.notes?.trim();
  const { main, details } = describeDose(item);

  return (
    <View
      style={[styles.row, isCurrent && { backgroundColor: c.greenSoft }]}
      onLayout={(event) => onLayoutY(event.nativeEvent.layout.y)}
    >
      <Text style={[styles.number, { color: c.greenText }]}>{index + 1}</Text>
      <View style={styles.rowBody}>
        {isCurrent ? <Chip label={t('training.now')} selected /> : null}
        <Text style={[styles.rowTitle, { color: checked ? c.inkMuted : c.ink }]}>{item.exercise.name}</Text>
        {main ? <Text style={[styles.dose, { color: c.ink }]}>{main}</Text> : null}
        {details.length > 0 ? (
          <Text style={[styles.muted, { color: c.inkMuted }]}>{details.map((detail) => detail.text).join(' · ')}</Text>
        ) : null}
        {notes ? (
          <Text style={[styles.muted, { color: c.ink }]}>
            <Text style={styles.link}>{notesTitle}: </Text>
            {notes}
          </Text>
        ) : null}
        <Pressable
          onPress={() =>
            router.push({
              pathname: '/(app)/exercise/[id]',
              params: {
                id: item.exercise.id,
                sessionExerciseId: item.session_exercise_id,
                dose: encodeDose(item),
                allowChange: String(canChange),
              },
            })
          }
          accessibilityRole="link"
          accessibilityLabel={`${t('training.viewHow')}: ${item.exercise.name}`}
          style={styles.linkTarget}
        >
          <Text style={[styles.link, { color: c.greenText }]}>{t('training.viewHow')}</Text>
        </Pressable>
      </View>
      {canChange ? (
        // Named after its exercise: seven «Cambiar» must not sound the same (B24).
        <TextButton
          label={t('common.change')}
          accessibilityLabel={t('training.changeExercise', { name: item.exercise.name })}
          onPress={onChange}
        />
      ) : null}
      {closed ? (
        <DoneMark checked={checked} label={item.exercise.name} />
      ) : (
        <CheckButton checked={checked} label={item.exercise.name} busy={busy} onPress={onToggle} />
      )}
    </View>
  );
}

// Loading keeps the header: photo, tiles and exercise rows as grey shapes.
function TrainingSkeleton() {
  return (
    <View style={styles.container}>
      <Skeleton style={styles.skeleton}>
        <SkeletonBlock height={180} radius={Radius.lg} onBackground />
        <View style={styles.skeletonTiles}>
          <SkeletonBlock height={72} radius={Radius.md} onBackground style={styles.skeletonTile} />
          <SkeletonBlock height={72} radius={Radius.md} onBackground style={styles.skeletonTile} />
        </View>
        {[0, 1, 2].map((row) => (
          <SkeletonBlock key={row} height={88} radius={Radius.md} onBackground />
        ))}
      </Skeleton>
    </View>
  );
}

// The fields a session write may change, to roll it back.
function snapshot(session: plansApi.TrainingSession) {
  return {
    completed: isDone(session),
    completed_at: session.completed_at ?? null,
    skipped: session.skipped,
    feedback: session.feedback,
  };
}

type SelectorProps = {
  plan: plansApi.TrainingPlan;
  selectedId: string;
  onSelect: (sessionId: string) => void;
};

// Sessions of the plan week (B54), like the day selector of the meals: one
// chip per session with its day and its name or type; today's says «Hoy».
function SessionSelector({ plan, selectedId, onSelect }: SelectorProps) {
  const sessions = weekSessions(plan);
  const scrollRef = useRef<ScrollView>(null);
  const offsets = useRef<Record<string, number>>({});
  const scrolledTo = useRef<string | null>(null);
  const today = new Date();

  // Bring the selected chip into view: a late-week session would otherwise sit
  // off-screen behind Monday's chips. Done once per selection, when its
  // position is known.
  const reveal = (id: string) => {
    const x = offsets.current[id];
    if (x === undefined || scrolledTo.current === id) return;
    scrolledTo.current = id;
    scrollRef.current?.scrollTo({ x: Math.max(0, x - Spacing.three), animated: false });
  };

  useEffect(() => {
    if (selectedId) reveal(selectedId);
  });

  if (sessions.length < 2) return null;

  return (
    <View accessibilityLabel={t('training.sessionSelector')}>
      <ScrollView ref={scrollRef} horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.selector}>
        {sessions.map((item) => {
          const iso = sessionDate(plan, item);
          const day = isSessionToday(plan, item, today)
            ? t('training.sessionChipToday')
            : iso
              ? weekdayAndDay(iso)
              : null;
          const title = sessionTitle(item);

          return (
            <View
              key={item.id}
              onLayout={(event) => {
                offsets.current[item.id] = event.nativeEvent.layout.x;
                if (item.id === selectedId) reveal(item.id);
              }}
            >
              <Chip
                label={day ? t('training.sessionChip', { day, title }) : title}
                selected={item.id === selectedId}
                onPress={() => onSelect(item.id)}
              />
            </View>
          );
        })}
      </ScrollView>
    </View>
  );
}

export default function TrainingDetail() {
  const c = useColors();
  const router = useRouter();
  const { id, sessionId } = useLocalSearchParams<{ id: string; sessionId: string }>();

  // The route stays mounted in the Tabs: refetch on every focus so a change
  // made from the exercise detail shows up when coming back. A 404 is «this
  // session does not exist»; any other failure is an error with Reintentar (B16).
  const resource = useResource(() => plansApi.getTrainingPlan(String(id)), [id], {
    onFocus: true,
    notFoundAsEmpty: true,
  });
  const plan = resource.data;
  const setPlan = resource.setData;
  const [sheetOpen, setSheetOpen] = useState(false);
  const [active, setActive] = useState<plansApi.PlannedExercise | null>(null);
  const [alternatives, setAlternatives] = useState<Alternative[] | null>(null);
  const [alternativesError, setAlternativesError] = useState<ErrorKind | null>(null);
  const alternativesRequest = useRef(0);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [completionError, setCompletionError] = useState<string | null>(null);
  // Session whose «Desmarcar entreno» waits for confirmation (B29).
  const [confirmUnmark, setConfirmUnmark] = useState<string | null>(null);
  // A substitution just went through, here or in the exercise detail (B37).
  const [changed, setChanged] = useState(false);
  useFocusEffect(
    useCallback(() => {
      setChanged(takeChange('exercise'));
    }, []),
  );
  const { busy: inFlight, start, finish } = useInFlight();
  const reduceMotion = useReducedMotion();
  const scrollRef = useRef<ScrollView>(null);
  const listOffset = useRef(0);
  const rowOffsets = useRef<Record<string, number>>({});
  // Feedback (NUTRI-054). Keyed by session: the route stays mounted.
  const [skip, setSkip] = useState<{ sessionId: string; comment: string; open: boolean; error: string | null }>({
    sessionId: '',
    comment: '',
    open: false,
    error: null,
  });
  const [commentFocused, setCommentFocused] = useState(false);
  // Set when a card appears out of view and must be scrolled to: the status
  // block near the top (done / skipped, B21) or the skip form at the end.
  const reveal = useRef<'status' | 'end' | null>(null);
  const statusOffset = useRef(0);
  // Bottom edge of the feedback form and the visible height of the list, to
  // keep its comment field above the keyboard.
  const feedbackBottom = useRef(0);

  const session = plan?.sessions.find((item) => item.id === String(sessionId)) ?? null;
  const exercises = session?.exercises ?? [];
  const totals = sessionTotals(exercises);
  const rpes = exercises.map((item) => item.rpe).filter((value): value is number => value !== null);
  const averageRpe = rpes.length ? rpes.reduce((total, value) => total + value, 0) / rpes.length : null;
  const equipment = exercises[0]?.exercise.equipment ?? null;
  const pending = pendingExercises(exercises);
  const current = pending[0] ?? null;
  const upcoming = pending[1] ?? null;
  const sessionDone = isDone(session);
  const sessionKey = session ? `session:${session.id}` : '';
  const guide = session?.guide ?? null;
  const notes = session?.notes?.trim() || null;
  const sessionSkipped = isSkipped(session);
  // Done or skipped (B19): no «Ahora», no «Cambiar», the checks only show the state.
  const closed = sessionDone || sessionSkipped;
  const canChange = session?.allow_substitutions !== false;
  const changeable = canChange && !closed;
  // Gym-like sessions count exercises; a run or a match counts parts (B52).
  const exerciseWords = countsExercises(exercises);
  const doneCount = exercises.length - pending.length;
  const notesTitle = session?.origin === 'coach' ? t('plan.coachNotes') : t('training.notes');
  const skipping = skip.open && skip.sessionId === session?.id && !sessionDone;
  // Only tiles with data: an unknown value is left out, never painted as «—».
  // Without a session duration, it comes from the exercises when all have one (B50, B51).
  const minutes = session?.duration_minutes ?? totals.minutes;
  const metrics = [
    minutes != null ? { label: t('training.duration'), value: t('training.minutes', { minutes }) } : null,
    totals.elevation !== null
      ? { label: t('training.elevation'), value: t('training.meters', { meters: totals.elevation }) }
      : null,
    guide
      ? { label: t('training.intensity'), value: `${guide.intensity.label} · ${guide.intensity.zone}` }
      : averageRpe !== null
        ? { label: t('training.intensity'), value: intensityLabel(averageRpe) }
        : null,
    equipment ? { label: t('training.material'), value: equipmentLabel(equipment) } : null,
  ].filter((metric) => metric !== null);

  // Optimistic: the check flips at once and the API answer (exercise and
  // session state) replaces the guess; on failure only this exercise rolls
  // back, so other checks in flight are not clobbered.
  const toggleExercise = async (item: plansApi.PlannedExercise, next: boolean) => {
    const itemId = item.session_exercise_id;
    if (!start(`exercise:${itemId}`)) return;
    const previous = { completed: isDone(item), completed_at: item.completed_at ?? null };
    setCompletionError(null);
    setPlan((value) => value && withExerciseState(value, itemId, { completed: next, completed_at: null }));
    try {
      const result = next
        ? await completionsApi.completeExercise(itemId)
        : await completionsApi.uncompleteExercise(itemId);
      // Finishing the last exercise opens the feedback card: bring it in view.
      if (result.session.completed && !sessionDone) reveal.current = 'status';
      setPlan((value) => {
        if (!value) return value;
        const updated = withExerciseState(value, itemId, {
          completed: result.completed,
          completed_at: result.completed_at,
        });

        return withSessionState(updated, result.session.id, {
          completed: result.session.completed,
          completed_at: result.session.completed_at,
        });
      });
    } catch {
      setPlan((value) => value && withExerciseState(value, itemId, previous));
      setCompletionError(t('common.completionError'));
    } finally {
      finish(`exercise:${itemId}`);
    }
  };

  const toggleSession = async (next: boolean) => {
    if (!session || !start(sessionKey)) return;
    const sessionId = session.id;
    const previous = snapshot(session);
    if (next) reveal.current = 'status';
    setCompletionError(null);
    setPlan((value) => value && withSessionState(value, sessionId, { completed: next, completed_at: null }));
    try {
      const result = next
        ? await completionsApi.completeSession(sessionId)
        : await completionsApi.uncompleteSession(sessionId);
      setPlan((value) =>
        value && withSessionState(value, sessionId, { completed: result.completed, completed_at: result.completed_at }),
      );
    } catch {
      setPlan((value) => value && withSessionState(value, sessionId, previous));
      setCompletionError(t('common.completionError'));
    } finally {
      finish(sessionKey);
    }
  };

  const failureMessage = (e: unknown) =>
    e instanceof ApiError && e.status === 422 ? e.message : t('common.completionError');

  // Optimistic write of the session state; rolls back and reports on failure.
  const writeFeedback = async (
    optimistic: { completed: boolean; skipped: boolean; feedback: plansApi.SessionFeedback | null },
    send: (sessionId: string) => Promise<feedbackApi.SessionFeedbackState>,
  ): Promise<string | null> => {
    if (!session || !start(sessionKey)) return t('common.completionError');
    const sessionId = session.id;
    const previous = snapshot(session);
    setCompletionError(null);
    setPlan(
      (value) =>
        value && withSessionState(value, sessionId, { completed_at: previous.completed_at, ...optimistic }),
    );
    try {
      const { completed, completed_at, skipped, feedback } = await send(sessionId);
      setPlan((value) => value && withSessionState(value, sessionId, { completed, completed_at, skipped, feedback }));
      return null;
    } catch (e) {
      setPlan((value) => value && withSessionState(value, sessionId, previous));
      return failureMessage(e);
    } finally {
      finish(sessionKey);
    }
  };

  const saveFeedback = (feedback: plansApi.SessionFeedback) =>
    writeFeedback({ completed: true, skipped: false, feedback }, (target) =>
      feedbackApi.saveSessionFeedback(target, { status: 'done', ...feedback }),
    );

  const confirmSkip = async () => {
    if (!session) return;
    const comment = skip.comment.trim() || null;
    setCommentFocused(false);
    setSkip((value) => ({ ...value, open: false, error: null }));
    reveal.current = 'status';
    const failure = await writeFeedback(
      { completed: false, skipped: true, feedback: { rpe: null, comment } },
      (target) => feedbackApi.saveSessionFeedback(target, { status: 'skipped', comment }),
    );
    if (failure) setSkip((value) => ({ ...value, open: true, error: failure }));
  };

  const undoSkip = async () => {
    const failure = await writeFeedback(
      { completed: false, skipped: false, feedback: null },
      feedbackApi.deleteSessionFeedback,
    );
    if (failure) setCompletionError(failure);
  };

  const scrollToEnd = () => scrollRef.current?.scrollToEnd({ animated: !reduceMotion });
  const scrollToStatus = () =>
    scrollRef.current?.scrollTo({ y: Math.max(0, statusOffset.current - Spacing.three), animated: !reduceMotion });

  // Another session of the week replaces this one in place: no new history entry.
  const selectSession = (nextId: string) => {
    if (nextId === session?.id) return;
    setCommentFocused(false);
    reveal.current = null;
    router.setParams({ sessionId: nextId });
    scrollRef.current?.scrollTo({ y: 0, animated: false });
  };
  const commentFocus = {
    onFocus: () => setCommentFocused(true),
    onBlur: () => setCommentFocused(false),
  };

  // Brings the next pending exercise into view and tells screen readers.
  const focusExercise = (item: plansApi.PlannedExercise) => {
    const y = rowOffsets.current[item.session_exercise_id];
    if (y !== undefined) {
      scrollRef.current?.scrollTo({
        y: Math.max(0, listOffset.current + y - Spacing.three),
        animated: !reduceMotion,
      });
    }
    AccessibilityInfo.announceForAccessibility(t('training.nowAnnouncement', { name: item.exercise.name }));
  };

  // «Siguiente»: marks the exercise in progress and moves on to the next one.
  const advance = () => {
    if (!current) return;
    if (upcoming) focusExercise(upcoming);
    toggleExercise(current, true);
  };

  // Failing alternatives are an error with Reintentar, never «No hay alternativas» (B31).
  const loadAlternatives = async (exercise: plansApi.PlannedExercise) => {
    const request = ++alternativesRequest.current;
    setAlternatives(null);
    setAlternativesError(null);
    try {
      const list = await exercisesApi.listExercises({ alternative_to: exercise.exercise.id });
      if (request !== alternativesRequest.current) return;
      setAlternatives(
        list
          .filter((item) => item.id !== exercise.exercise.id)
          .map((item) => ({
            id: item.id,
            title: item.name,
            subtitle: equipmentLabel(item.equipment),
            imageUrl: item.image_url,
          })),
      );
    } catch (e) {
      if (request === alternativesRequest.current) setAlternativesError(errorKind(e));
    }
  };

  const openChange = (exercise: plansApi.PlannedExercise) => {
    setChanged(false);
    setActive(exercise);
    setSheetOpen(true);
    setError(null);
    loadAlternatives(exercise);
  };

  const confirm = async (exerciseId: string, reason: string | null) => {
    if (!active) return;
    setBusy(true);
    setError(null);
    try {
      await substitutionsApi.substituteExercise(active.session_exercise_id, {
        exercise_id: exerciseId,
        reason: (reason as substitutionsApi.SubstitutionReason) || undefined,
      });
      await resource.reload();
      setSheetOpen(false);
      setActive(null);
      setChanged(true);
    } catch (e) {
      // A locked session answers 422 with the reason, already translated.
      setError(e instanceof ApiError && e.status === 422 ? e.message : t('common.changeError'));
    } finally {
      setBusy(false);
    }
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader
        title={plan && session ? trainingTitle(plan, session, new Date()) : t('training.title')}
        fallback="/(app)/plan"
      />
      {resource.status === 'loading' ? (
        <TrainingSkeleton />
      ) : resource.status === 'error' ? (
        <ErrorState kind={resource.kind} onRetry={resource.reload} />
      ) : !session ? (
        <EmptyState icon="barbell-outline" title={t('training.notFound')} message={t('training.notFoundBody')} />
      ) : (
        <KeyboardAvoidingView style={styles.screen} behavior={Platform.OS === 'web' ? undefined : 'padding'}>
          <ScrollView
            ref={scrollRef}
            contentContainerStyle={styles.container}
            keyboardShouldPersistTaps="handled"
            // The keyboard shrinks the list: keep the comment field in view.
            onLayout={(event) => {
              if (!commentFocused) return;
              if (!sessionDone) {
                scrollToEnd();
                return;
              }
              const height = event.nativeEvent.layout.height;
              scrollRef.current?.scrollTo({
                y: Math.max(0, feedbackBottom.current - height + Spacing.three),
                animated: !reduceMotion,
              });
            }}
            onContentSizeChange={() => {
              const target = reveal.current;
              if (!target) return;
              reveal.current = null;
              if (target === 'status') scrollToStatus();
              else scrollToEnd();
            }}
          >
            {plan ? <SessionSelector plan={plan} selectedId={session.id} onSelect={selectSession} /> : null}

            <PhotoCard
              imageUrl={exercises[0]?.exercise.image_url ?? null}
              title={sessionTitle(session)}
              height={180}
            />

            {session.origin === 'coach' ? <CoachTag /> : null}

            {/* Done or skipped (B21): the state, the rating and the undo live in
                the flow near the top; the footer only keeps pending actions. */}
            {sessionDone || sessionSkipped ? (
              <View
                style={styles.status}
                onLayout={(event) => {
                  statusOffset.current = event.nativeEvent.layout.y;
                }}
              >
                {sessionDone ? (
                  // Fades in when the session is completed (B30); just there under Reduce Motion.
                  <Reveal>
                    <View style={[styles.done, { backgroundColor: c.greenSoft }]} accessible accessibilityRole="summary">
                      <Ionicons name="checkmark-circle" size={28} color={c.green} />
                      <View style={styles.rowBody}>
                        <Text style={[styles.rowTitle, { color: c.greenText }]}>{t('training.sessionDone')}</Text>
                        <Text style={[styles.muted, { color: c.inkMuted }]}>{t('training.sessionDoneBody')}</Text>
                      </View>
                    </View>
                  </Reveal>
                ) : (
                  <View style={[styles.done, { backgroundColor: c.surface }]} accessible accessibilityRole="summary">
                    <Ionicons name="close-circle-outline" size={28} color={c.inkMuted} />
                    <View style={styles.rowBody}>
                      <Text style={[styles.rowTitle, { color: c.ink }]}>{t('feedback.skippedTitle')}</Text>
                      {session.feedback?.comment ? (
                        <Text style={[styles.muted, { color: c.inkMuted }]}>{session.feedback.comment}</Text>
                      ) : null}
                    </View>
                  </View>
                )}
                {sessionDone ? (
                  <View
                    onLayout={(event) => {
                      const { y, height } = event.nativeEvent.layout;
                      feedbackBottom.current = statusOffset.current + y + height;
                    }}
                  >
                    <FeedbackForm
                      key={session.id}
                      saved={session.feedback}
                      busy={inFlight.has(sessionKey)}
                      onSave={saveFeedback}
                      {...commentFocus}
                    />
                  </View>
                ) : null}
                {completionError ? <InlineNotice tone="danger" message={completionError} /> : null}
                {/* Unmarking clears the saved effort rating: ask first (B29). */}
                {sessionDone && confirmUnmark === session.id ? (
                  <ConfirmBlock
                    title={t('training.unmarkConfirmTitle')}
                    message={t('training.unmarkConfirmBody')}
                    confirmLabel={t('training.unmarkConfirm')}
                    busy={inFlight.has(sessionKey)}
                    onConfirm={() => {
                      setConfirmUnmark(null);
                      toggleSession(false);
                    }}
                    onCancel={() => setConfirmUnmark(null)}
                  />
                ) : (
                  <Button
                    label={sessionDone ? t('training.unmarkSession') : t('feedback.undo')}
                    variant="tertiary"
                    loading={inFlight.has(sessionKey)}
                    onPress={
                      sessionDone
                        ? () => (session.feedback?.rpe != null ? setConfirmUnmark(session.id) : toggleSession(false))
                        : undoSkip
                    }
                    fullWidth
                  />
                )}
              </View>
            ) : null}

            {metrics.length > 0 ? (
              <MetricRow>
                {metrics.map((metric) => (
                  <MetricTile key={metric.label} label={metric.label} value={metric.value} />
                ))}
              </MetricRow>
            ) : null}

            {guide ? <SessionGuide guide={guide} /> : null}

            {notes ? (
              <Card title={notesTitle}>
                <Text style={[styles.body, { color: c.inkMuted }]}>{notes}</Text>
              </Card>
            ) : null}

            {exercises.length > 0 ? (
              <View
                style={styles.list}
                onLayout={(event) => {
                  listOffset.current = event.nativeEvent.layout.y;
                }}
              >
                <Text style={[styles.sectionTitle, { color: c.ink }]} accessibilityRole="header">
                  {exerciseWords ? t('training.exercises') : t('training.parts')}
                </Text>
                {/* Completing the session does not mark its exercises (B20):
                    a done session says so instead of «0 de N». */}
                {sessionDone ? (
                  <Text style={[styles.link, { color: c.greenText }]}>{t('training.sessionCompleted')}</Text>
                ) : sessionSkipped ? null : exerciseWords ? (
                  <Text style={[styles.muted, { color: c.inkMuted }]}>
                    {exercises.length === 1
                      ? t('training.progressOne', { done: doneCount })
                      : t('training.progress', { done: doneCount, total: exercises.length })}
                  </Text>
                ) : exercises.length > 1 ? (
                  <Text style={[styles.muted, { color: c.inkMuted }]}>
                    {t('training.partsProgress', { done: doneCount, total: exercises.length })}
                  </Text>
                ) : null}
                {changed ? <InlineNotice tone="success" message={t('substitution.exerciseChanged')} /> : null}
                {exercises.map((item, index) => (
                  <ExerciseRow
                    key={item.session_exercise_id}
                    item={item}
                    index={index}
                    isCurrent={!closed && current?.session_exercise_id === item.session_exercise_id}
                    busy={inFlight.has(`exercise:${item.session_exercise_id}`)}
                    canChange={changeable}
                    closed={closed}
                    checked={sessionDone || isDone(item)}
                    notesTitle={notesTitle}
                    onChange={() => openChange(item)}
                    onToggle={() => toggleExercise(item, !isDone(item))}
                    onLayoutY={(y) => {
                      rowOffsets.current[item.session_exercise_id] = y;
                    }}
                  />
                ))}
                {/* Only while «Cambiar» can apply (B52). */}
                {closed ? null : (
                  <Text style={[styles.tip, { color: c.inkMuted }]}>
                    {canChange ? t(exerciseWords ? 'training.tip' : 'training.tipParts') : t('training.locked')}
                  </Text>
                )}
              </View>
            ) : !guide && !notes ? (
              <Text style={[styles.body, { color: c.inkMuted }]}>{t('training.noExercises')}</Text>
            ) : null}

            {skipping ? (
              <SkipForm
                comment={skip.comment}
                error={skip.error}
                busy={inFlight.has(sessionKey)}
                onChange={(comment) => setSkip((value) => ({ ...value, comment }))}
                onConfirm={confirmSkip}
                onCancel={() => {
                  setCommentFocused(false);
                  setSkip((value) => ({ ...value, open: false, error: null }));
                }}
                {...commentFocus}
              />
            ) : null}
          </ScrollView>

          {/* Sticky footer: the pending action stays in reach while the list
              scrolls. Hidden once the session is done or skipped (its state is
              in the flow) and while a form needs the room. */}
          {sessionDone || sessionSkipped || skipping || (commentFocused && Platform.OS !== 'web') ? null : (
            <View style={[styles.footer, { backgroundColor: c.background, borderTopColor: c.border }]}>
              {completionError ? <InlineNotice tone="danger" message={completionError} /> : null}
              {current ? (
                <Button
                  label={
                    upcoming
                      ? t('training.next', { name: upcoming.exercise.name })
                      : t('training.finish', { name: current.exercise.name })
                  }
                  loading={inFlight.has(`exercise:${current.session_exercise_id}`)}
                  onPress={advance}
                  fullWidth
                />
              ) : (
                <Button
                  label={t('training.markSession')}
                  loading={inFlight.has(sessionKey)}
                  onPress={() => toggleSession(true)}
                  fullWidth
                />
              )}
              <TextButton
                label={t('feedback.skip')}
                tone="muted"
                disabled={inFlight.has(sessionKey)}
                onPress={() => {
                  reveal.current = 'end';
                  // Seeded from the saved comment, never from an old draft: sending a
                  // stale one would erase or bring back a comment.
                  setSkip({ sessionId: session.id, comment: session.feedback?.comment ?? '', open: true, error: null });
                }}
              />
            </View>
          )}
        </KeyboardAvoidingView>
      )}

      <SubstitutionSheet
        key={active?.session_exercise_id ?? 'closed'}
        visible={sheetOpen}
        title={t('change.exerciseTitle')}
        kind="exercise"
        alternatives={alternatives}
        loadError={alternativesError}
        onRetry={() => active && loadAlternatives(active)}
        reasons={EXERCISE_REASONS}
        busy={busy}
        error={error}
        onClose={() => setSheetOpen(false)}
        onConfirm={confirm}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: {
    paddingHorizontal: Spacing.screen,
    paddingTop: Spacing.three,
    paddingBottom: Spacing.five,
    gap: Spacing.three,
  },
  skeleton: { gap: Spacing.three },
  skeletonTiles: { flexDirection: 'row', gap: Spacing.two },
  skeletonTile: { flex: 1 },
  muted: Type.secondary,
  body: Type.body,
  list: { gap: Spacing.two },
  sectionTitle: Type.subtitle,
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    borderRadius: Radius.md,
    paddingVertical: Spacing.two,
    paddingLeft: Spacing.two,
  },
  number: { ...Type.subtitle, width: 28 },
  rowBody: { flex: 1, gap: Spacing.one, alignItems: 'flex-start' },
  rowTitle: Type.bodyStrong,
  // The volume and load read first and big (B23): «4 × 5-6 · 60 kg».
  dose: Type.subtitle,
  link: Type.secondaryStrong,
  linkTarget: { minHeight: TouchTarget, justifyContent: 'center' },
  tip: Type.secondary,
  footer: {
    paddingHorizontal: Spacing.screen,
    paddingVertical: Spacing.three,
    gap: Spacing.two,
    borderTopWidth: StyleSheet.hairlineWidth,
  },
  done: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two, borderRadius: Radius.md, padding: Spacing.three },
  status: { gap: Spacing.three },
  selector: { gap: Spacing.one },
  mark: { width: TouchTarget, height: TouchTarget, alignItems: 'center', justifyContent: 'center' },
  circle: {
    width: 36,
    height: 36,
    borderRadius: Radius.pill,
    borderWidth: 2,
    alignItems: 'center',
    justifyContent: 'center',
  },
});
