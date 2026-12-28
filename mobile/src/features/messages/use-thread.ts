import { useFocusEffect } from 'expo-router';
import { useCallback, useRef, useState } from 'react';
import { AppState } from 'react-native';
import { errorKind, isNotFound, type ErrorKind } from '@/api/client';
import * as messagesApi from '@/api/messages';
import { cursorOf, mergeMessages } from './messages';

export type ThreadStatus = 'loading' | 'ready' | 'error' | 'no-coach';

const DEFAULT_POLL_SECONDS = 15;
const INITIAL_LIMIT = 50;

// Loads the client's conversation and keeps it fresh by polling `after` the
// last message every `poll_interval_seconds`. Polling only runs while the
// screen is focused AND the app is in the foreground (NUTRI-060); coming back
// triggers an immediate poll. Opening the thread marks it read.
export function useThread() {
  const [messages, setMessages] = useState<messagesApi.Message[]>([]);
  const [status, setStatus] = useState<ThreadStatus>('loading');
  // Why the last load failed (ErrorState picks the offline / timeout copy).
  const [kind, setKind] = useState<ErrorKind | null>(null);
  const [readOnly, setReadOnly] = useState(false);
  const [unread, setUnread] = useState(0);
  // How many messages the first load brought: later ones animate in.
  const [initialCount, setInitialCount] = useState<number | null>(null);
  const messagesRef = useRef<messagesApi.Message[]>([]);
  const intervalMs = useRef(DEFAULT_POLL_SECONDS * 1000);
  // The thread answered at least once (even empty): later failures are quiet.
  const loaded = useRef(false);

  const apply = useCallback((incoming: messagesApi.Message[]) => {
    const merged = mergeMessages(messagesRef.current, incoming);
    messagesRef.current = merged;
    setMessages(merged);
  }, []);

  const markRead = useCallback(() => {
    messagesApi.markConversationRead().then(() => setUnread(0)).catch(() => undefined);
  }, []);

  const handleList = useCallback(
    (list: messagesApi.MessageList, markIfUnread: boolean) => {
      intervalMs.current = Math.max(1, list.poll_interval_seconds || DEFAULT_POLL_SECONDS) * 1000;
      setReadOnly(list.read_only);
      apply(list.messages);
      setUnread(list.unread_count);
      if (markIfUnread && list.unread_count > 0) markRead();
    },
    [apply, markRead],
  );

  const load = useCallback(async () => {
    if (!loaded.current) setStatus('loading');
    try {
      const list = await messagesApi.listMessages({ limit: INITIAL_LIMIT });
      handleList(list, true);
      setInitialCount((previous) => previous ?? messagesRef.current.length);
      loaded.current = true;
      setKind(null);
      setStatus('ready');
    } catch (e) {
      if (isNotFound(e)) {
        setStatus('no-coach');
        return;
      }
      // A thread already on screen stays usable (polling keeps retrying);
      // only a thread that never loaded turns into the error state (C31).
      if (loaded.current) return;
      setKind(errorKind(e));
      setStatus('error');
    }
  }, [handleList]);

  const poll = useCallback(async () => {
    // Nothing to keep fresh until the thread loads (Reintentar does that).
    if (!loaded.current) return;
    try {
      handleList(await messagesApi.listMessages({ after: cursorOf(messagesRef.current) }), true);
    } catch {
      // A failed poll is silent; the next tick retries.
    }
  }, [handleList]);

  useFocusEffect(
    useCallback(() => {
      let timer: ReturnType<typeof setInterval> | null = null;
      const stop = () => {
        if (timer) clearInterval(timer);
        timer = null;
      };
      const start = () => {
        stop();
        timer = setInterval(poll, intervalMs.current);
      };

      let focused = true;
      load().then(() => {
        if (focused && AppState.currentState === 'active') start();
      });
      const sub = AppState.addEventListener('change', (state) => {
        if (state === 'active') {
          poll();
          start();
        } else {
          stop();
        }
      });
      return () => {
        focused = false;
        stop();
        sub.remove();
      };
    }, [load, poll]),
  );

  const send = useCallback(
    async (body: string) => {
      const message = await messagesApi.sendMessage(body);
      apply([message]);
      return message;
    },
    [apply],
  );

  return { messages, initialCount, status, kind, readOnly, unread, send, reload: load };
}
