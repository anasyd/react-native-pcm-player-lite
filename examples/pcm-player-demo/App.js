import React, { useEffect, useRef, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import player from 'react-native-pcm-player-lite';
import { createPlayback } from './playback';

const actions = ['Start', 'Flush', 'Stop', 'Restart'];

export default function App() {
  const playback = useRef(null);
  const [ready, setReady] = useState(false);
  const [busy, setBusy] = useState(false);
  const [status, setStatus] = useState(null);
  const [events, setEvents] = useState([]);
  const [error, setError] = useState('');

  useEffect(() => {
    let mounted = true;
    let subscription;
    let timer;
    let reading = false;
    const refresh = async () => {
      if (reading) return;
      reading = true;
      try {
        const next = await player.getStatus();
        if (mounted) setStatus(next);
      } catch (cause) {
        if (mounted) setError(String(cause));
      } finally {
        reading = false;
      }
    };

    try {
      if (['start', 'enqueue', 'flush', 'stop', 'getStatus', 'addListener'].some(
        (method) => typeof player[method] !== 'function',
      )) {
        throw new Error('This demo requires the updated PCM Player API. See the demo README.');
      }

      subscription = player.addListener((event) => {
        if (mounted) {
          const entry = typeof event === 'string' ? event : JSON.stringify(event);
          setEvents((previous) => [entry, ...previous].slice(0, 20));
          void refresh();
        }
      });
      playback.current = createPlayback(player, setBusy);
      setBusy(false);
      setReady(true);
      void refresh();
      timer = setInterval(refresh, 250);
    } catch (cause) {
      setReady(false);
      setError(String(cause));
    }

    return () => {
      mounted = false;
      clearInterval(timer);
      subscription?.remove();
      const controller = playback.current;
      playback.current = null;
      controller?.dispose().catch((cause) => console.warn('PCM cleanup failed', cause));
    };
  }, []);

  async function run(action) {
    const controller = playback.current;
    if (!controller) return;
    setError('');
    try {
      await controller.run(action);
    } catch (cause) {
      if (playback.current === controller) setError(String(cause));
    }
  }

  return (
    <SafeAreaProvider>
      <SafeAreaView style={styles.screen}>
        <ScrollView contentContainerStyle={styles.content}>
          <Text accessibilityRole="header" style={styles.title}>PCM Player Demo</Text>
          <Text style={styles.body}>440 Hz test tone · 24 kHz mono PCM16</Text>

          <View style={styles.panel}>
            <Text style={styles.body}>Player state  {status?.state ?? 'Unavailable'}</Text>
            <Text style={styles.body}>Queue depth  {status?.queueDepth ?? '—'}</Text>
          </View>

          <View style={styles.actions}>
            {actions.map((action) => (
              <Pressable
                key={action}
                accessibilityRole="button"
                accessibilityState={{ disabled: !ready || busy }}
                disabled={!ready || busy}
                onPress={() => run(action)}
                style={({ pressed }) => [
                  styles.button,
                  action === 'Start' && styles.primary,
                  (pressed || !ready || busy) && styles.dimmed,
                ]}
              >
                <Text style={styles.buttonText}>{action}</Text>
              </Pressable>
            ))}
          </View>

          {error ? <Text accessibilityRole="alert" style={styles.error}>{error}</Text> : null}

          <Text accessibilityRole="header" style={styles.heading}>Player events</Text>
          <View style={styles.panel}>
            {events.length === 0
              ? <Text style={styles.body}>No player events yet.</Text>
              : events.map((entry, index) => (
                <Text key={index} style={styles.event} selectable>{entry}</Text>
              ))}
          </View>
        </ScrollView>
      </SafeAreaView>
    </SafeAreaProvider>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#101722' },
  content: { width: '100%', maxWidth: 600, alignSelf: 'center', padding: 24, gap: 16 },
  title: { color: '#F5F7FF', fontSize: 34, fontWeight: '700' },
  heading: { color: '#F5F7FF', fontSize: 20, fontWeight: '700', marginTop: 8 },
  body: { color: '#D5E1F4', fontSize: 16 },
  panel: { backgroundColor: '#1B283B', borderRadius: 12, padding: 16, gap: 8 },
  actions: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  button: {
    minWidth: 96,
    minHeight: 48,
    flexGrow: 1,
    justifyContent: 'center',
    alignItems: 'center',
    padding: 12,
    backgroundColor: '#D7E5FC',
    borderRadius: 8,
  },
  primary: { backgroundColor: '#7CE0C5' },
  dimmed: { opacity: 0.55 },
  buttonText: { color: '#101722', fontSize: 16, fontWeight: '700' },
  event: { color: '#D5E1F4', fontSize: 14, fontFamily: 'monospace' },
  error: { color: '#FFB4AA', fontSize: 16 },
});
