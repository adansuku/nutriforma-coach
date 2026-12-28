import { Ionicons } from '@expo/vector-icons';
import { useContext, useEffect, useRef, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import Animated from 'react-native-reanimated';
import { SafeAreaInsetsContext } from 'react-native-safe-area-context';
import { useLocalSearchParams, useRouter } from 'expo-router';
import * as checkinsApi from '@/api/checkins';
import { ApiError, isNotFound } from '@/api/client';
import * as measurementsApi from '@/api/measurements';
import * as messagesApi from '@/api/messages';
import * as noticesApi from '@/api/notices';
import * as plansApi from '@/api/plans';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { ErrorState } from '@/components/ui/error-state';
import { InlineNotice } from '@/components/ui/inline-notice';
import { PhotoCard } from '@/components/ui/photo-card';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { TextButton } from '@/components/ui/text-button';
import { ProgressRing } from '@/components/ui/progress-ring';
import { ButtonHeight, Pressed, Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { Reveal } from '@/components/ui/reveal';
import {
  formatNumber,
  intakeForDay,
  joinList,
  longDate,
  mealHeading,
  mealsForDay,
  needsCheckin,
  nextSession,
  parseIsoDate,
  plannedKcal,
  planToday,
  mealKcal,
  sessionsForDay,
  sessionDate,
  sessionImages,
  sessionTitle,
  weekdayAndDay,
  weekOverview,
  workoutMeta,
} from '@/features/hoy/hoy';
import {
  diffDay,
  mealItemId,
  NO_FEEDBACK,
  sessionItemId,
  snapshotDay,
  type DayFeedback,
  type DaySnapshot,
} from '@/features/hoy/day-feedback';
import { useTweenedValue } from '@/features/hoy/use-tweened-value';
import { isCoachManaged } from '@/features/coach/invitation';
import { MessagesButton } from '@/features/messages/messages-button';
import { NoticeBell } from '@/features/notices/notice-bell';
import { StreakBlock } from '@/features/progress/compliance';
import { CoachTag } from '@/features/plan/coach-tag';
import { isDone, isSkipped } from '@/features/plan/completion';
import { WeekPdfButton } from '@/features/plan/week-pdf-button';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useMotion } from '@/hooks/use-motion';
import { useResource } from '@/hooks/use-resource';
import { hapticSuccess } from '@/lib/haptics';

// A part of Hoy that can fail on its own without hiding the rest (B3).
type Part = 'training' | 'nutrition' | 'streak' | 'notices' | 'messages';

const PART_KEYS: Record<Part, Key> = {
  training: 'hoy.part.training',
  nutrition: 'hoy.part.nutrition',
  streak: 'hoy.part.streak',
  notices: 'hoy.part.notices',
  messages: 'hoy.part.messages',
};

type Today = {
  training: plansApi.TrainingPlan | null;
  nutrition: plansApi.NutritionPlan | null;
  /** undefined = unknown (the check-ins did not load): no check-in nudge. */
  lastCheckin: checkinsApi.Checkin | null | undefined;
  unreadNotices: number | null;
  /** null = no coach link, or the count is unknown. */
  unreadMessages: number | null;
  compliance: measurementsApi.Compliance | undefined;
  /** Parts that did not load and have nothing older to show. */
  failed: Part[];
  /** What turned done since the last view of the day (B15, T3). */
  feedback: DayFeedback;
};

// One step of «Tu día»: label (and the recipe below it) on the left, state on
// the right (done = green check, pending = `control` dot, 3:1 on surface, B11),
// per canvas §3.4. The row opens its session or the meals of its day (B5).
// An item marked done in its detail since the last view pops its check (B15).
type DayStepProps = {
  label: string;
  detail?: string;
  done: boolean;
  /** Turned done since Hoy was last shown: the check pops in. */
  justDone?: boolean;
  skipped?: boolean;
  hint: string;
  onPress: () => void;
};

function DayStep({ label, detail, done, justDone = false, skipped, hint, onPress }: DayStepProps) {
  const c = useColors();
  const motion = useMotion();
  const spoken = detail ? t('hoy.stepLabel', { label, detail }) : label;

  return (
    <Pressable
      onPress={onPress}
      style={({ pressed }) => [styles.step, pressed && styles.pressed]}
      accessibilityRole="button"
      accessibilityLabel={t(done ? 'hoy.stepDone' : skipped ? 'hoy.stepSkipped' : 'hoy.stepPending', {
        label: spoken,
      })}
      accessibilityHint={hint}
    >
      <View style={styles.flex}>
        <Text style={[styles.stepLabel, { color: done ? c.inkMuted : c.ink }]}>{label}</Text>
        {detail ? (
          <Text style={[styles.meta, { color: c.inkMuted }]} numberOfLines={1}>
            {detail}
          </Text>
        ) : null}
      </View>
      {done ? (
        <Animated.View
          testID={justDone ? 'step-just-done' : undefined}
          entering={justDone ? motion.entering.pop : undefined}
        >
          <Ionicons name="checkmark-circle" size={24} color={c.green} testID="step-done" />
        </Animated.View>
      ) : skipped ? (
        <Ionicons name="close-circle-outline" size={24} color={c.inkMuted} />
      ) : (
        <View style={styles.dotSlot}>
          <View style={[styles.dot, { backgroundColor: c.control }]} testID="step-pending" />
        </View>
      )}
      <Ionicons name="chevron-forward" size={16} color={c.inkMuted} />
    </Pressable>
  );
}

type CaloriesCardProps = {
  kcal: number;
  target: number;
  /** The backend sent the consumed kcal; otherwise they are the planned ones. */
  consumed: boolean;
  onPress: () => void;
};

// Calories of the day: the ring fills smoothly when a meal turns done (none
// under Reduce Motion), and the card, read as one button, says the ring's
// numbers (B6) and where it leads.
function CaloriesCard({ kcal, target, consumed, onPress }: CaloriesCardProps) {
  const c = useColors();
  const fill = useTweenedValue(target > 0 ? kcal / target : 0);
  const value = formatNumber(kcal);
  const spoken = t(consumed ? 'nutrition.kcalOf' : 'hoy.caloriesPlannedOf', { value, target: formatNumber(target) });

  return (
    <Card
      title={t('hoy.caloriesTitle')}
      onPress={onPress}
      accessibilityLabel={t('hoy.caloriesCardLabel', { title: t('hoy.caloriesTitle'), value: spoken })}
      accessibilityHint={t('hoy.viewMeals')}
    >
      <View style={styles.calories}>
        <ProgressRing
          value={fill}
          size={120}
          label={value}
          sublabel={t('hoy.caloriesTarget', { target: formatNumber(target) })}
          accessibilityLabel={spoken}
        />
        <Text style={[styles.meta, { color: c.inkMuted }]}>
          {consumed ? t('hoy.caloriesConsumed') : t('hoy.caloriesPlanned')} · {t('common.kcal')}
        </Text>
      </View>
      {/* Visible affordance (B5): the card opens the meals. */}
      <View style={styles.cardLink}>
        <Text style={[styles.link, { color: c.greenText }]}>{t('hoy.viewMeals')}</Text>
        <Ionicons name="chevron-forward" size={18} color={c.greenText} />
      </View>
    </Card>
  );
}

export default function Hoy() {
  const c = useColors();
  const router = useRouter();
  const { user } = useAuth();
  // Top safe area (T8); 0 without a provider (unit tests), like ScreenHeader.
  const insets = useContext(SafeAreaInsetsContext);

  const [generating, setGenerating] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Set when the last generation left meal slots without a recipe that fits
  // the diet/allergies (NUTRI-022 `unfilled_meals`, only in that response).
  // Onboarding passes `?unfilled=1` when its first generation left some.
  const { unfilled } = useLocalSearchParams<{ unfilled?: string }>();
  const [hasUnfilledMeals, setHasUnfilledMeals] = useState(unfilled === '1');
  // Set when the engine refuses to generate (409): the coach owns the plans
  // even if the cached user did not say so yet.
  const [refusedByCoach, setRefusedByCoach] = useState(false);
  const coachManaged = isCoachManaged(user) || refusedByCoach;
  // Backend reason (translated) when nutrition was generated but the engine
  // refused the training plan (422, NUTRI-108).
  const [trainingRefusal, setTrainingRefusal] = useState<string | null>(null);

  const hasCoach = Boolean(user?.coach);
  // Last answer, so a failed refresh (back from a detail) keeps what was on
  // screen instead of blanking a part of it.
  const previous = useRef<Today | null>(null);
  // The day as Hoy last showed it, to tell what was marked done meanwhile.
  const seenDay = useRef<DaySnapshot | null>(null);

  // Every read at once and settled: one failing never hides the others. The
  // plans are the core: if one fails with no plan to show at all, the whole
  // screen is an error (B1) — never «Aún no tienes plan» and «Generar».
  const today$ = useResource<Today>(
    async () => {
      const [trainingResult, nutritionResult, checkinsResult, noticesResult, conversationResult, progressResult] =
        await Promise.allSettled([
          plansApi.latestTrainingPlan(),
          plansApi.latestNutritionPlan(),
          checkinsApi.listCheckins(),
          noticesApi.listNotices(),
          hasCoach ? messagesApi.getConversation() : Promise.resolve(null),
          measurementsApi.getProgress(),
        ]);
      const prev = previous.current;
      const failed: Part[] = [];
      const errors: unknown[] = [];

      // A 404 means «no plan», not a failure.
      const plan = <T,>(result: PromiseSettledResult<T | null>, part: Part, older: T | null | undefined): T | null => {
        if (result.status === 'fulfilled') return result.value;
        if (isNotFound(result.reason)) return null;
        if (older) return older;
        failed.push(part);
        errors.push(result.reason);
        return null;
      };
      const training = plan(trainingResult, 'training', prev?.training);
      const nutrition = plan(nutritionResult, 'nutrition', prev?.nutrition);
      if (errors.length > 0 && !training && !nutrition) throw errors[0];

      const unreadNotices =
        noticesResult.status === 'fulfilled' ? noticesResult.value.unread_count : (prev?.unreadNotices ?? null);
      if (unreadNotices === null) failed.push('notices');

      let unreadMessages: number | null = null;
      if (conversationResult.status === 'fulfilled') {
        unreadMessages = conversationResult.value?.unread_count ?? null;
      } else if (!isNotFound(conversationResult.reason)) {
        // 404: the coach link is gone, nothing to count.
        unreadMessages = prev?.unreadMessages ?? null;
        if (unreadMessages === null) failed.push('messages');
      }

      let compliance = progressResult.status === 'fulfilled' ? progressResult.value.compliance : undefined;
      if (progressResult.status === 'rejected') {
        compliance = prev?.compliance;
        if (!compliance) failed.push('streak');
      }

      const lastCheckin =
        checkinsResult.status === 'fulfilled' ? (checkinsResult.value[0] ?? null) : prev?.lastCheckin;

      // Compared with the last view of the same day: nothing on the first load.
      const trainingDay = planToday(training);
      const nutritionDay = planToday(nutrition);
      const day = snapshotDay({
        trainingId: training?.id,
        trainingDay,
        sessions: sessionsForDay(training, trainingDay),
        nutritionId: nutrition?.id,
        nutritionDay,
        meals: mealsForDay(nutrition, nutritionDay),
        streak: compliance?.streak,
      });
      const feedback = diffDay(seenDay.current, day);
      seenDay.current = day;

      const next = { training, nutrition, lastCheckin, unreadNotices, unreadMessages, compliance, failed, feedback };
      previous.current = next;
      return next;
    },
    [hasCoach],
    // Refetch on every focus: a substitution in the detail must show here.
    { onFocus: true },
  );

  const update = (patch: Partial<Today>) =>
    today$.setData((current) => {
      if (!current) return current;
      const next = { ...current, ...patch, feedback: NO_FEEDBACK };
      previous.current = next;
      return next;
    });

  const generate = async () => {
    setGenerating(true);
    setError(null);
    setTrainingRefusal(null);
    // Settled, not all: one refused plan must not hide the other one.
    const [trainingResult, nutritionResult] = await Promise.allSettled([
      plansApi.generateTrainingPlan(),
      plansApi.generateNutritionPlan(),
    ]);
    const failures = [trainingResult, nutritionResult].flatMap((result) =>
      result.status === 'rejected' ? [result.reason as unknown] : [],
    );
    const refusal =
      trainingResult.status === 'rejected' &&
      trainingResult.reason instanceof ApiError &&
      trainingResult.reason.status === 422
        ? trainingResult.reason.message
        : null;

    if (failures.some((e) => e instanceof ApiError && e.status === 409)) {
      setRefusedByCoach(true);
    } else if (nutritionResult.status === 'fulfilled' && (trainingResult.status === 'fulfilled' || refusal)) {
      setTrainingRefusal(refusal);
      setHasUnfilledMeals((nutritionResult.value.unfilled_meals?.length ?? 0) > 0);
      // The new plan has its own week of planned days.
      const progress = await measurementsApi.getProgress().catch(() => null);
      update({
        ...(trainingResult.status === 'fulfilled' ? { training: trainingResult.value } : {}),
        nutrition: nutritionResult.value,
        compliance: progress?.compliance,
        failed: (today$.data?.failed ?? []).filter((part) => part !== 'training' && part !== 'nutrition'),
      });
    } else {
      setError(t('hoy.generateError'));
    }
    setGenerating(false);
  };

  const header = (
    <View style={styles.header}>
      <View style={styles.flex}>
        <Text style={[styles.greeting, { color: c.ink }]}>
          {user?.name ? t('hoy.greetingNamed', { name: user.name }) : t('hoy.greeting')}
        </Text>
        <Text style={[styles.date, { color: c.inkMuted }]}>{longDate(new Date())}</Text>
      </View>
      {hasCoach ? (
        <MessagesButton
          unreadCount={today$.data?.unreadMessages ?? 0}
          onPress={() => router.push('/(app)/messages')}
        />
      ) : null}
      <NoticeBell unreadCount={today$.data?.unreadNotices ?? 0} onPress={() => router.push('/(app)/notices')} />
    </View>
  );
  const feedback = today$.data?.feedback ?? NO_FEEDBACK;
  // The whole day just turned done: a success tap along with the notice.
  useEffect(() => {
    if (feedback.dayCompleted) hapticSuccess();
  }, [feedback]);
  const containerStyle = [styles.container, { paddingTop: (insets?.top ?? 0) + Spacing.two }];
  // A failed refresh with no plan on screen is an error too, never the empty state.
  const failedWithoutPlan = today$.error != null && !today$.data?.training && !today$.data?.nutrition;

  // Loading (B2): the header stays and the content is a skeleton of the day.
  if (today$.status === 'loading') {
    return (
      <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={containerStyle}>
        {header}
        <View testID="hoy-skeleton">
          <Skeleton>
            <SkeletonBlock height={180} radius={Radius.lg} onBackground />
            <SkeletonBlock height={ButtonHeight} radius={Radius.pill} onBackground />
            <View style={[styles.skeletonCard, { backgroundColor: c.surface }]}>
              <SkeletonBlock width="40%" height={Type.subtitle.lineHeight} />
              <SkeletonBlock width={120} height={120} radius={Radius.pill} style={styles.centered} />
            </View>
            <View style={[styles.skeletonCard, { backgroundColor: c.surface }]}>
              <SkeletonBlock width="30%" height={Type.subtitle.lineHeight} />
              <SkeletonBlock />
              <SkeletonBlock />
              <SkeletonBlock width="70%" />
            </View>
          </Skeleton>
        </View>
      </ScrollView>
    );
  }

  // Error (B1): what happened and Reintentar; no «Generar» here.
  if (today$.status === 'error' || !today$.data || failedWithoutPlan) {
    return (
      <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={containerStyle}>
        {header}
        <ErrorState kind={today$.kind} onRetry={today$.reload} retrying={today$.refreshing} />
      </ScrollView>
    );
  }

  const { training, nutrition, lastCheckin, compliance, failed } = today$.data;
  const today = new Date();
  // The backend says which plan day is today (NUTRI-023); null = outside the
  // plan week, so nothing of an old week is ever shown.
  const overview = weekOverview([training, nutrition]);
  const trainingDay = planToday(training);
  const nutritionDay = planToday(nutrition);
  const sessions = sessionsForDay(training, trainingDay);
  const isRestDay = trainingDay !== null && sessions.length === 0;
  const meals = mealsForDay(nutrition, nutritionDay);
  // Consumed kcal come from the backend; older payloads show the planned sum.
  const intake = nutritionDay === null ? null : intakeForDay(nutrition, nutritionDay);
  const kcal = intake ? intake.consumed.kcal : plannedKcal(meals);
  const targetKcal = intake ? intake.target.kcal : (nutrition?.target_kcal ?? 0);
  const hasPlan = Boolean(training || nutrition);
  // Rest day (B54): the next session of the week, if any is left.
  const upcomingSession = isRestDay ? nextSession(training, trainingDay) : null;
  const upcomingDate = upcomingSession && training ? sessionDate(training, upcomingSession) : null;
  // A different photo per session card (B12).
  const sessionPhotos = sessionImages(sessions);

  // Plan ids read with `?.`: the React Compiler memoizes these callbacks and
  // evaluates their dependencies on every render, also when there is no plan
  // yet (coach-managed client waiting for one) — a `!` there crashed Hoy.
  const trainingId = training?.id;
  const nutritionId = nutrition?.id;
  const openSession = (session: plansApi.TrainingSession) => {
    if (!trainingId) return;
    router.push({ pathname: '/(app)/training/[id]', params: { id: trainingId, sessionId: session.id } });
  };
  // Comidas de la semana on the given plan day (the detail reads `day`).
  const openMeals = (day?: number) => {
    if (!nutritionId) return;
    router.push({
      pathname: '/(app)/nutrition/[id]',
      params: day === undefined ? { id: nutritionId } : { id: nutritionId, day: String(day) },
    });
  };

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={containerStyle}>
      {header}

      {failed.length > 0 ? (
        <View style={styles.partial}>
          <InlineNotice
            tone="danger"
            title={t('hoy.partialErrorTitle')}
            message={t('hoy.partialErrorBody', { items: joinList(failed.map((part) => t(PART_KEYS[part]))) })}
          />
          <View style={styles.retry}>
            <TextButton label={t('common.retry')} onPress={today$.reload} disabled={today$.refreshing} />
          </View>
        </View>
      ) : null}

      {/* Text feedback, also under Reduce Motion (B15). */}
      {feedback.dayCompleted ? (
        <InlineNotice tone="success" title={t('hoy.dayCompletedTitle')} message={t('hoy.dayCompletedBody')} />
      ) : null}

      {hasPlan && <StreakBlock compliance={compliance} celebrate={feedback.dayCompleted || feedback.streakGrew} />}

      {hasPlan && hasUnfilledMeals && (
        <Reveal>
          <Card title={t('hoy.unfilledMealsTitle')}>
            <View style={styles.notice} accessibilityRole="alert">
              <Ionicons name="alert-circle-outline" size={22} color={c.greenText} />
              <Text style={[styles.body, styles.flex, { color: c.inkMuted }]}>{t('hoy.unfilledMealsBody')}</Text>
            </View>
          </Card>
        </Reveal>
      )}

      {!training && trainingRefusal && (
        <Reveal>
          <Card title={t('hoy.trainingRefusedTitle')}>
            <View style={styles.notice} accessibilityRole="alert">
              <Ionicons name="alert-circle-outline" size={22} color={c.greenText} />
              <Text style={[styles.body, styles.flex, { color: c.inkMuted }]}>{trainingRefusal}</Text>
            </View>
          </Card>
        </Reveal>
      )}

      {!hasPlan && coachManaged ? (
        <Card title={t('hoy.coachManagedTitle')}>
          <View style={styles.coachManaged}>
            <Ionicons name="clipboard-outline" size={22} color={c.greenText} />
            <Text style={[styles.body, styles.flex, { color: c.inkMuted }]}>
              {user?.coach?.coach_name
                ? t('hoy.coachManagedBodyNamed', { name: user.coach.coach_name })
                : t('hoy.coachManagedBody')}
            </Text>
          </View>
        </Card>
      ) : !hasPlan ? (
        <Card title={t('hoy.emptyTitle')}>
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('hoy.emptyBody')}</Text>
          <Button
            label={t('hoy.emptyCta')}
            onPress={generate}
            loading={generating}
            fullWidth
          />
          {error && <InlineNotice tone="danger" message={error} />}
        </Card>
      ) : overview.period === 'finished' ? (
        <Reveal>
          <Card title={t('hoy.weekFinishedTitle')}>
            <View style={styles.notice}>
              <Ionicons name="flag-outline" size={22} color={c.greenText} />
              <Text style={[styles.body, styles.flex, { color: c.inkMuted }]}>{t('hoy.weekFinishedBody')}</Text>
            </View>
            <Button label={t('hoy.checkinCta')} onPress={() => router.push('/(app)/checkin')} fullWidth />
          </Card>
        </Reveal>
      ) : overview.period === 'upcoming' ? (
        <Reveal>
          <Card title={t('hoy.upcomingTitle', { date: longDate(parseIsoDate(overview.startsOn)) })}>
            <View style={styles.notice}>
              <Ionicons name="calendar-outline" size={22} color={c.greenText} />
              <Text style={[styles.body, styles.flex, { color: c.inkMuted }]}>{t('hoy.upcomingBody')}</Text>
            </View>
          </Card>
        </Reveal>
      ) : (
        <>
          {sessions.length > 0 ? (
            sessions.map((session, index) => {
              const workoutDone = isDone(session);
              const action = workoutDone || isSkipped(session) ? t('hoy.viewWorkout') : t('hoy.startWorkout');

              return (
                <View key={session.id} style={styles.workout}>
                  {/* With two or more sessions each card is titled by its own
                      session only, not by a repeated «Entreno de hoy» (B10). */}
                  <PhotoCard
                    imageUrl={sessionPhotos[index]}
                    kind="session"
                    title={sessionTitle(session)}
                    chipLabel={sessions.length > 1 ? undefined : t('hoy.workoutTitle')}
                    height={180}
                    onPress={() => openSession(session)}
                  />
                  {session.origin === 'coach' ? <CoachTag /> : null}
                  {session.duration_minutes != null || session.exercises.length > 0 ? (
                    <Text style={[styles.meta, { color: c.inkMuted }]}>
                      {workoutMeta(session.duration_minutes, session.exercises.length)}
                    </Text>
                  ) : null}
                  {workoutDone ? (
                    <View style={[styles.doneBadge, { backgroundColor: c.greenSoft }]}>
                      <Ionicons name="checkmark-circle" size={22} color={c.green} />
                      <Text style={[styles.doneLabel, { color: c.greenText }]}>{t('hoy.workoutDone')}</Text>
                    </View>
                  ) : isSkipped(session) ? (
                    <View style={[styles.doneBadge, { backgroundColor: c.surface }]}>
                      <Ionicons name="close-circle-outline" size={22} color={c.inkMuted} />
                      <Text style={[styles.doneLabel, { color: c.inkMuted }]}>{t('hoy.workoutSkipped')}</Text>
                    </View>
                  ) : null}
                  <Button
                    label={action}
                    accessibilityLabel={
                      sessions.length > 1
                        ? t('hoy.sessionAction', { action, name: sessionTitle(session) })
                        : undefined
                    }
                    variant={workoutDone || isSkipped(session) ? 'tertiary' : 'primary'}
                    onPress={() => openSession(session)}
                    fullWidth
                  />
                </View>
              );
            })
          ) : isRestDay ? (
            <Card title={t('hoy.restTitle')}>
              <View style={styles.notice}>
                <Ionicons name="moon-outline" size={22} color={c.greenText} />
                <Text style={[styles.body, styles.flex, { color: c.inkMuted }]}>{t('hoy.restBody')}</Text>
              </View>
              {upcomingSession ? (
                <>
                  {upcomingDate ? (
                    <Text style={[styles.meta, { color: c.inkMuted }]}>
                      {t('hoy.nextWorkoutOn', { day: weekdayAndDay(upcomingDate), title: sessionTitle(upcomingSession) })}
                    </Text>
                  ) : null}
                  <Button
                    label={t('hoy.nextWorkout')}
                    variant="secondary"
                    onPress={() => openSession(upcomingSession)}
                    fullWidth
                  />
                </>
              ) : null}
            </Card>
          ) : null}

          {nutrition && nutritionDay !== null && (
            <CaloriesCard kcal={kcal} target={targetKcal} consumed={intake !== null} onPress={() => openMeals()} />
          )}

          {(sessions.length > 0 || isRestDay || meals.length > 0) && (
            <View style={styles.section}>
              <Text style={[styles.sectionTitle, { color: c.ink }]}>{t('hoy.dayTitle')}</Text>
              <View style={[styles.dayList, { backgroundColor: c.surface }]}>
                {sessions.map((session) => (
                  <DayStep
                    key={session.id}
                    label={t('hoy.workoutTitle')}
                    detail={sessionTitle(session)}
                    done={isDone(session)}
                    justDone={feedback.newlyDone.includes(sessionItemId(session))}
                    skipped={isSkipped(session)}
                    hint={t('hoy.stepOpenSession')}
                    onPress={() => openSession(session)}
                  />
                ))}
                {isRestDay && (
                  <View style={styles.step} accessible accessibilityLabel={t('hoy.restStep')}>
                    <Text style={[styles.stepLabel, { color: c.ink }]}>{t('hoy.restStep')}</Text>
                    <Ionicons name="moon-outline" size={22} color={c.inkMuted} />
                  </View>
                )}
                {meals.map((meal) => (
                  <DayStep
                    key={meal.id}
                    label={mealHeading(meal)}
                    detail={meal.recipe.name}
                    done={isDone(meal)}
                    justDone={feedback.newlyDone.includes(mealItemId(meal))}
                    hint={t('hoy.stepOpenMeals')}
                    onPress={() => openMeals(meal.day)}
                  />
                ))}
              </View>
            </View>
          )}

          {meals.length > 0 && (
            <View style={styles.section}>
              <Text style={[styles.sectionTitle, { color: c.ink }]}>{t('hoy.mealsTitle')}</Text>
              <ScrollView
                horizontal
                showsHorizontalScrollIndicator={false}
                contentContainerStyle={styles.carousel}
              >
                {meals.map((meal) => (
                  <View key={meal.id} style={styles.mealCard}>
                    <PhotoCard
                      imageUrl={meal.recipe.image_url}
                      kind="recipe"
                      compact
                      title={meal.recipe.name}
                      chipLabel={mealHeading(meal)}
                      onPress={() => openMeals(meal.day)}
                    />
                    <Text style={[styles.meta, { color: isDone(meal) ? c.greenText : c.inkMuted }]}>
                      {isDone(meal) ? `${t('nutrition.mealDone')} · ` : ''}
                      {formatNumber(mealKcal(meal))} {t('common.kcal')}
                    </Text>
                    {meal.origin === 'coach' ? <CoachTag /> : null}
                  </View>
                ))}
              </ScrollView>
            </View>
          )}

          {lastCheckin !== undefined && needsCheckin(lastCheckin?.date ?? null, today) && (
            <Card title={t('hoy.checkinTitle')}>
              <Text style={[styles.body, { color: c.inkMuted }]}>{t('hoy.checkinBody')}</Text>
              <Button
                label={t('hoy.checkinCta')}
                variant="secondary"
                onPress={() => router.push('/(app)/checkin')}
                fullWidth
              />
            </Card>
          )}
        </>
      )}

      {hasPlan && overview.period !== 'finished' && <WeekPdfButton plans={[training, nutrition]} />}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { paddingHorizontal: Spacing.screen, gap: Spacing.three, paddingBottom: Spacing.five },
  header: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  greeting: Type.title,
  date: Type.secondary,
  workout: { gap: Spacing.two },
  meta: Type.secondary,
  body: Type.body,
  partial: { gap: Spacing.one },
  retry: { alignItems: 'flex-start' },
  skeletonCard: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  centered: { alignSelf: 'center' },
  coachManaged: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  notice: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  flex: { flex: 1 },
  calories: { alignItems: 'center', gap: Spacing.one },
  section: { gap: Spacing.two },
  sectionTitle: Type.subtitle,
  dayList: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  step: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two, minHeight: TouchTarget },
  dotSlot: { width: 24, alignItems: 'center' },
  dot: { width: 8, height: 8, borderRadius: Radius.pill },
  stepLabel: { ...Type.bodyMedium, flex: 1 },
  cardLink: { flexDirection: 'row', alignItems: 'center', justifyContent: 'flex-end', gap: Spacing.half },
  link: Type.secondaryStrong,
  pressed: Pressed,
  doneBadge: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    alignSelf: 'flex-start',
    borderRadius: Radius.pill,
    paddingVertical: Spacing.one,
    paddingHorizontal: Spacing.three,
  },
  doneLabel: Type.secondaryStrong,
  carousel: { gap: Spacing.two, paddingRight: Spacing.screen },
  // Wide enough for a three-line compact title over the shared photo ratio (B14).
  mealCard: { width: 232, gap: Spacing.one },
});
