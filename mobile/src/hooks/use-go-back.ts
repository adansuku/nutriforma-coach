import { useRouter, type Href } from 'expo-router';

// Back that never dead-ends: a screen opened directly (web reload, deep link)
// has no history, so it goes to the screen it hangs from instead.
export function useGoBack(fallback: Href = '/(app)/profile') {
  const router = useRouter();

  return () => {
    if (router.canGoBack()) router.back();
    else router.replace(fallback);
  };
}
