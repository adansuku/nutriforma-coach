import { useRouter } from 'expo-router';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Brand, Radius, Type } from '@/constants/theme';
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
      <Text style={[styles.h1, { color: c.ink }]}>Perfil</Text>

      <View style={[styles.card, { backgroundColor: c.surface }]}>
        <Text style={[styles.name, { color: c.ink }]}>{user?.name || 'Usuario'}</Text>
        <Text style={[styles.email, { color: c.inkMuted }]}>{user?.email}</Text>
        <View style={styles.badge}>
          <Text style={styles.badgeText}>{user?.subscription?.toUpperCase()}</Text>
        </View>
      </View>

      <Button label="Editar perfil" onPress={() => router.push('/(app)/edit-profile')} />
      <Button label="Lesiones" variant="tertiary" onPress={() => router.push('/(app)/injuries')} />
      <Button label="Cerrar sesión" variant="tertiary" onPress={doSignOut} />
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { padding: 20, gap: 20, paddingTop: 60 },
  h1: Type.title,
  card: { borderRadius: Radius.lg, padding: 20, gap: 6, alignItems: 'flex-start' },
  name: Type.subtitle,
  email: Type.secondary,
  badge: { marginTop: 8, backgroundColor: Brand.greenSoft, paddingHorizontal: 12, paddingVertical: 5, borderRadius: Radius.pill },
  badgeText: { ...Type.secondaryStrong, color: Brand.greenText },
});
