import { useContext } from 'react';
import { Modal, Pressable, StyleSheet, Text, View } from 'react-native';
import Animated from 'react-native-reanimated';
import { SafeAreaInsetsContext } from 'react-native-safe-area-context';
import { AppMaxWidth, Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useMotion } from '@/hooks/use-motion';
import { t } from '@/i18n';

type Props = {
  visible: boolean;
  /** Back button (Android), Escape (web) and the veil all call it. */
  onClose: () => void;
  /** Announced as the sheet's header. */
  title?: string;
  children: React.ReactNode;
  testID?: string;
};

/**
 * Bottom sheet (NUTRI-113, C13, B32, T1, T5). The Modal itself does not
 * animate (`animationType="none"` ignored Reduce Motion): the `overlay` veil
 * fades in and the panel rises with `Motion.base`, and under Reduce Motion
 * both just appear. The veil is a «Cerrar» button for screen readers too.
 * `accessibilityViewIsModal` sits on the container of veil + panel, not on the
 * panel: on the panel it would hide its sibling veil from VoiceOver and leave
 * «Cerrar» unreachable; the iOS escape gesture also closes. The panel is
 * capped at `AppMaxWidth`, since a Modal renders outside the app's width cap
 * on web.
 */
export function Sheet({ visible, onClose, title, children, testID }: Props) {
  const c = useColors();
  const motion = useMotion();
  const insets = useContext(SafeAreaInsetsContext);

  return (
    <Modal visible={visible} transparent animationType="none" onRequestClose={onClose} statusBarTranslucent>
      <View style={styles.root} accessibilityViewIsModal onAccessibilityEscape={onClose} testID="sheet-root">
        <Animated.View
          entering={motion.entering.fade}
          style={[StyleSheet.absoluteFill, { backgroundColor: c.overlay }]}
          testID="sheet-overlay"
        >
          <Pressable
            style={StyleSheet.absoluteFill}
            onPress={onClose}
            accessibilityRole="button"
            accessibilityLabel={t('common.close')}
          />
        </Animated.View>
        <Animated.View
          entering={motion.entering.sheet}
          testID={testID ?? 'sheet-panel'}
          style={[
            styles.panel,
            { backgroundColor: c.background, paddingBottom: (insets?.bottom ?? 0) + Spacing.five },
          ]}
        >
          {title ? (
            <Text accessibilityRole="header" style={[styles.title, { color: c.ink }]}>
              {title}
            </Text>
          ) : null}
          {children}
        </Animated.View>
      </View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, justifyContent: 'flex-end' },
  panel: {
    width: '100%',
    maxWidth: AppMaxWidth,
    maxHeight: '90%',
    alignSelf: 'center',
    borderTopLeftRadius: Radius.lg,
    borderTopRightRadius: Radius.lg,
    paddingHorizontal: Spacing.screen,
    paddingTop: Spacing.four,
    gap: Spacing.three,
  },
  title: Type.subtitle,
});
