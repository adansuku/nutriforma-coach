import { Ionicons } from '@expo/vector-icons';
import { useCallback, useContext, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaInsetsContext } from 'react-native-safe-area-context';
import { useFocusEffect, useLocalSearchParams, useRouter } from 'expo-router';
import * as checkinsApi from '@/api/checkins';
import { ApiError } from '@/api/client';
import * as measurementsApi from '@/api/measurements';
import * as messagesApi from '@/api/messages';
import * as noticesApi from '@/api/notices';
import * as plansApi from '@/api/plans';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { PhotoCard } from '@/components/ui/photo-card';
import { ProgressRing } from '@/components/ui/progress-ring';
import { Radius, Spacing, Type } from '@/constants/theme';
import { Reveal } from '@/components/ui/reveal';
import {
  formatNumber,
  intakeForDay,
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
  sessionTitle,
  weekdayAndDay,
  weekOverview,
  workoutMeta,
} from '@/features/hoy/hoy';
import { isCoachManaged } from '@/features/coach/invitation';
import { MessagesButton } from '@/features/messages/messages-button';
import { NoticeBell } from '@/features/notices/notice-bell';
import { StreakBlock } from '@/features/progress/compliance';
import { CoachTag } from '@/features/plan/coach-tag';
import { isDone, isSkipped } from '@/features/plan/completion';
import { WeekPdfButton } from '@/features/plan/week-pdf-button';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// One step of «Tu día»: label (and the recipe below it) on the left, state on
// the right (done = green check, pending = track dot), per canvas §3.4.
// The row opens its session or the meals of its day (B5).
type DayStepProps = {
  label: string;
  detail?: string;
  done: boolean;
  skipped?: boolean;
  hint: string;
  onPress: () => void;
};

function DayStep({ label, detail, done, skipped, hint, onPress }: DayStepProps) {
  const c = useColors();
  const spoken = detail ? t('hoy.stepLabel', { label, detail }) : label;

  return (
    <Pressable
      onPress={onPress}
      style={({ pressed }) => [styles.step, pressed && styles.dimmed]}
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
        <Ionicons name="checkmark-circle" size={24} color={c.green} testID="step-done" />
      ) : skipped ? (
        <Ionicons name="close-circle-outline" size={24} color={c.inkMuted} />
      ) : (
        <View style={styles.dotSlot}>
          <View style={[styles.dot, { backgroundColor: c.track }]} />
        </View>
      )}
      <Ionicons name="chevron-forward" size={16} color={c.inkMuted} />
    </Pressable>
  );
}

export default function Hoy() {
  const c = useColors();
  const router = useRouter();
  const { user } = useAuth();
  // Top safe area (T8); 0 without a provider (unit tests), like ScreenHeader.
  const insets = useContext(SafeAreaInsetsContext);

  const [training, setTraining] = useState<plansApi.TrainingPlan | null>(null);
  const [nutrition, setNutrition] = useState<plansApi.NutritionPlan | null>(null);
  const [lastCheckin, setLastCheckin] = useState<checkinsApi.Checkin | null>(null);
  const [unreadNotices, setUnreadNotices] = useState(0);
  // null = no coach link (the messages entry point is hidden).
  const [unreadMessages, setUnreadMessages] = useState<number | null>(null);
  const [loading, setLoading] = useState(true);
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

  const [compliance, setCompliance] = useState<measurementsApi.Compliance | undefined>();
  const hasCoach = Boolean(user?.coach);
  const load = useCallback(async () => {
    const [trainingPlan, nutritionPlan, checkins, notices, conversation, progress] = await Promise.all([
      plansApi.latestTrainingPlan().catch(() => null),
      plansApi.latestNutritionPlan().catch(() => null),
      checkinsApi.listCheckins().catch(() => []),
      // The count refreshes on every focus; a failure just keeps the last one.
      noticesApi.listNotices().catch(() => null),
      // 404 without a coach link: no entry point.
      hasCoach ? messagesApi.getConversation().catch(() => null) : null,
      // Streak only: a failure just hides the block.
      measurementsApi.getProgress().catch(() => null),
    ]);
    if (notices) setUnreadNotices(notices.unread_count);
    if (conversation) setUnreadMessages(conversation.unread_count);
    setCompliance(progress?.compliance);
    setTraining(trainingPlan);
    setNutrition(nutritionPlan);
    setLastCheckin(checkins[0] ?? null);
    setLoading(false);
  }, [hasCoach]);

  // Refetch whenever the screen regains focus: a substitution in the detail
  // must be reflected here without remounting. Every setState runs after an
  // await, so it is not a render-loop effect.
  useFocusEffect(useCallback(() => { load(); }, [load]));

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
      if (trainingResult.status === 'fulfilled') setTraining(trainingResult.value);
      setTrainingRefusal(refusal);
      setNutrition(nutritionResult.value);
      setHasUnfilledMeals((nutritionResult.value.unfilled_meals?.length ?? 0) > 0);
      // The new plan has its own week of planned days.
      const progress = await measurementsApi.getProgress().catch(() => null);
      setCompliance(progress?.compliance);
    } else {
      setError(t('hoy.generateError'));
    }
    setGenerating(false);
  };

  if (loading) {
    return (
      <View style={[styles.center, { backgroundColor: c.background }]}>
        <ActivityIndicator color={c.green} />
      </View>
    );
  }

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
    <ScrollView
      style={{ backgroundColor: c.background }}
      contentContainerStyle={[styles.container, { paddingTop: (insets?.top ?? 0) + Spacing.two }]}
    >
      <View style={styles.header}>
        <View style={styles.flex}>
          <Text style={[styles.greeting, { color: c.ink }]}>
            {user?.name ? t('hoy.greetingNamed', { name: user.name }) : t('hoy.greeting')}
          </Text>
          <Text style={[styles.date, { color: c.inkMuted }]}>{longDate(today)}</Text>
        </View>
        {hasCoach ? (
          <MessagesButton unreadCount={unreadMessages ?? 0} onPress={() => router.push('/(app)/messages')} />
        ) : null}
        <NoticeBell unreadCount={unreadNotices} onPress={() => router.push('/(app)/notices')} />
      </View>

      {hasPlan && <StreakBlock compliance={compliance} />}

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
          {error && <Text style={[styles.error, { color: c.danger }]}>{error}</Text>}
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
            sessions.map((session) => {
              const workoutDone = isDone(session);
              const action = workoutDone || isSkipped(session) ? t('hoy.viewWorkout') : t('hoy.startWorkout');

              return (
                <View key={session.id} style={styles.workout}>
                  {/* With two or more sessions each card is titled by its own
                      session only, not by a repeated «Entreno de hoy» (B10). */}
                  <PhotoCard
                    imageUrl={session.exercises[0]?.exercise.image_url ?? null}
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
            // Own Pressable instead of Card's: the button says where it leads.
            <Pressable
              onPress={() => openMeals()}
              accessibilityRole="button"
              accessibilityLabel={t('hoy.caloriesAction', { title: t('hoy.caloriesTitle') })}
              style={({ pressed }) => pressed && styles.dimmed}
            >
              <Card title={t('hoy.caloriesTitle')}>
                <View style={styles.calories}>
                  <ProgressRing
                    value={targetKcal > 0 ? kcal / targetKcal : 0}
                    size={120}
                    label={formatNumber(kcal)}
                    sublabel={t('hoy.caloriesTarget', { target: formatNumber(targetKcal) })}
                    accessibilityLabel={
                      intake
                        ? t('nutrition.kcalOf', { value: formatNumber(kcal), target: formatNumber(targetKcal) })
                        : undefined
                    }
                  />
                  <Text style={[styles.meta, { color: c.inkMuted }]}>
                    {intake ? t('hoy.caloriesConsumed') : t('hoy.caloriesPlanned')} · {t('common.kcal')}
                  </Text>
                </View>
                {/* Visible affordance (B5): the card opens the meals. */}
                <View style={styles.cardLink}>
                  <Text style={[styles.link, { color: c.greenText }]}>{t('hoy.viewMeals')}</Text>
                  <Ionicons name="chevron-forward" size={18} color={c.greenText} />
                </View>
              </Card>
            </Pressable>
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
                      title={meal.recipe.name}
                      chipLabel={mealHeading(meal)}
                      height={180}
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

          {needsCheckin(lastCheckin?.date ?? null, today) && (
            <Card title={t('hoy.checkinTitle')}>
              <Text style={[styles.body, { color: c.inkMuted }]}>{t('hoy.checkinBody')}</Text>
              <Button
                label={t('hoy.checkinCta')}
                variant="tertiary"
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
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: { padding: Spacing.three, gap: Spacing.three, paddingBottom: Spacing.five },
  header: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  greeting: Type.title,
  date: Type.secondary,
  workout: { gap: Spacing.two },
  meta: Type.secondary,
  body: Type.body,
  error: Type.secondaryStrong,
  coachManaged: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  notice: { flexDirection: 'row', alignItems: 'flex-start', gap: Spacing.two },
  flex: { flex: 1 },
  calories: { alignItems: 'center', gap: Spacing.one },
  section: { gap: Spacing.two },
  sectionTitle: Type.subtitle,
  dayList: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  step: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two, minHeight: 28 },
  dotSlot: { width: 24, alignItems: 'center' },
  dot: { width: 8, height: 8, borderRadius: Radius.pill },
  stepLabel: { ...Type.bodyMedium, flex: 1 },
  cardLink: { flexDirection: 'row', alignItems: 'center', justifyContent: 'flex-end', gap: Spacing.half },
  link: Type.secondaryStrong,
  dimmed: { opacity: 0.85 },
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
  carousel: { gap: Spacing.two, paddingRight: Spacing.three },
  mealCard: { width: 200, gap: Spacing.one },
});
