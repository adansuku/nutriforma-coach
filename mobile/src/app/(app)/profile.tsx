import { useRouter } from 'expo-router';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Brand } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

export default function Profile() {
  const c = useColors();
  const { user, signOut } = useAuth();
  const router = useRouter();

  const doSignOut = async () => {
    await signOut();
    router.replace('/login');
  };

  return (
    <ScrollView style={{ backgroundColor: c.background }} contentContainerStyle={styles.container}>
      <Text style={[styles.h1, { color: c.text }]}>Perfil</Text>

      <View style={[styles.card, { backgroundColor: c.backgroundElement }]}>
        <Text style={[styles.name, { color: c.text }]}>{user?.name || 'Usuario'}</Text>
        <Text style={[styles.email, { color: c.textSecondary }]}>{user?.email}</Text>
        <View style={styles.badge}>
          <Text style={styles.badgeText}>{user?.subscription?.toUpperCase()}</Text>
        </View>
      </View>

      <Button label="Editar perfil" onPress={() => router.push('/(app)/edit-profile')} />
      <Button label="Lesiones" variant="ghost" onPress={() => router.push('/(app)/injuries')} />
      <Button label="Cerrar sesión" variant="ghost" onPress={doSignOut} />
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { padding: 20, gap: 20, paddingTop: 60 },
  h1: { fontSize: 32, fontWeight: '800', letterSpacing: -0.5 },
  card: { borderRadius: 20, padding: 20, gap: 6, alignItems: 'flex-start' },
  name: { fontSize: 20, fontWeight: '700' },
  email: { fontSize: 14 },
  badge: { marginTop: 8, backgroundColor: Brand.greenSoft, paddingHorizontal: 12, paddingVertical: 5, borderRadius: 999 },
  badgeText: { color: Brand.greenDeep, fontSize: 12, fontWeight: '700' },
});
