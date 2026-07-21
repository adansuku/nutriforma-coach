import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { useColors } from '@/hooks/use-colors';

export default function Progress() {
  const c = useColors();
  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <Text style={[styles.h1, { color: c.text }]}>Progreso</Text>
      <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
        <Text style={[styles.muted, { color: c.textSecondary }]}>
          Tu evolución en gráficas: peso, adherencia, rendimiento y microbiota. Próximamente.
        </Text>
      </View>
    </ScrollView>
  );
}
const styles = StyleSheet.create({
  container: { padding: 20, gap: 16, paddingTop: 60 },
  h1: { fontSize: 32, fontWeight: '800', letterSpacing: -0.5 },
  card: { borderRadius: 20, padding: 18 },
  muted: { fontSize: 15, lineHeight: 22 },
});
