import { useState } from "react"
import { Linking, Platform, Pressable, Share, StyleSheet, Text, View } from "react-native"
import { useTranslation } from "react-i18next"
import { type MatchShareLink, telegramUrl, unwrapError, whatsappUrl } from "../lib/api"
import Glyph from "./Glyph"

// "Share", then WhatsApp, Telegram and the system sheet — for anything the API
// can make a share link for (a match, the year in numbers).
export default function ShareButtons({ load, onError }: { load: () => Promise<MatchShareLink>; onError: (e: string) => void }) {
  const { t } = useTranslation()
  const [link, setLink] = useState<MatchShareLink | null>(null)

  if (!link) {
    return (
      <Pressable
        style={[styles.secondary, { alignSelf: "flex-start", marginTop: 8 }]}
        onPress={async () => {
          try { setLink(await load()) } catch (e) { onError(unwrapError(e).message) }
        }}
      >
        <Text style={styles.secondaryText}><Glyph name="share-outline" size={15} color="#18181b" /> {t("matches.share")}</Text>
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
      {Platform.OS !== "web" && (
        <Pressable style={styles.secondary} onPress={() => Share.share({ message: `${link.message}\n${link.url}` })}>
          <Text style={styles.secondaryText}>{t("matches.share_more")}</Text>
        </Pressable>
      )}
    </View>
  )
}

const styles = StyleSheet.create({
  primary: { paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6 },
  primaryText: { color: "#fff", fontWeight: "600" },
  secondary: { backgroundColor: "#f4f4f5", paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6 },
  secondaryText: { color: "#18181b", fontWeight: "600" },
})
