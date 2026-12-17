import { CoachWebScreen } from '@/features/coach-web/coach-web-screen';

// Coach accounts land here (NUTRI-074): their panel lives in the web /admin.
// Outside the (app) group so the athlete gate never bounces it.
export default function CoachWeb() {
  return <CoachWebScreen />;
}
