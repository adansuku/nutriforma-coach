import { Redirect } from 'expo-router';
import { ActivityIndicator, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Brand } from '@/constants/theme';

// Entry gate: send to the app if signed in, to login otherwise.
export default function Index() {
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', backgroundColor: '#fff' }}>
        <ActivityIndicator color={Brand.green} />
      </View>
    );
  }

  return <Redirect href={user ? '/(app)/plan' : '/login'} />;
}
