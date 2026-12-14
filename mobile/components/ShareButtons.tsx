import { useState } from "react"
import { Linking, Pressable, StyleSheet, View } from "react-native"
import { Text } from "./Text"
import { useTranslation } from "react-i18next"
import { type MatchShareLink, telegramUrl, unwrapError, whatsappUrl } from "../lib/api"
import Glyph from "./Glyph"
import { usePalette, useStyles, type Palette } from "../lib/theme"
import { SHARE_MORE_KEY, shareLink } from "../lib/share"

// "Share", then WhatsApp, Telegram and the system sheet — for anything the API
// can make a share link for (a match, the year in numbers).
export default function ShareButtons({ load, onError }: { load: () => Promise<MatchShareLink>; onError: (e: string) => void }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const [link, setLink] = useState<MatchShareLink | null>(null)
  const [copied, setCopied] = useState(false)

  if (!link) {
    return (
      <Pressable
        style={[styles.secondary, { alignSelf: "flex-start", marginTop: 8 }]}
        onPress={async () => {
          try { setLink(await load()) } catch (e) { onError(unwrapError(e).message) }
        }}
      >
        <Text style={styles.secondaryText}><Glyph name="share-outline" size={15} color={colors.text} /> {t("matches.share")}</Text>
      </Pressable>
    )
  }
  return (
    <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 8, marginTop: 8 }}>
      <Pressable style={[styles.primary, { backgroundColor: "#25D366" }]} onPress={() => Linking.openURL(whatsappUrl(link))}>
        <Text style={styles.primaryText}>WhatsApp</Text>
      </Pressable>
      <Pressable style={[styles.primary, { backgroundColor: "#229ED9" }]} onPress={() => Linking.openURL(telegramUrl(link))}>
        <Text style={styles.primaryText}>Telegram</Text>
      </Pressable>
      {/* The phone's share sheet; in the web build, copy the link. */}
      <Pressable
        style={styles.secondary}
        onPress={async () => {
          try {
            if ((await shareLink(link.message, link.url)) === "copied") setCopied(true)
          } catch (e) { onError(unwrapError(e).message) }
        }}
      >
        <Text style={styles.secondaryText}>{copied ? t("matches.share_copied") : t(SHARE_MORE_KEY)}</Text>
      </Pressable>
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  primary: { paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6 },
  primaryText: { color: colors.hotInk, fontWeight: "600" },
  secondary: { backgroundColor: colors.surface2, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6 },
  secondaryText: { color: colors.text, fontWeight: "600" },
})
