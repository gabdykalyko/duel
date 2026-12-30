import { useCallback, useEffect, useState } from "react"
import { ScrollView, StyleSheet, Switch, View } from "react-native"
import { Pressable } from "../components/Pressable"
import { Text, TextInput } from "../components/Text"
import * as ImagePicker from "expo-image-picker"
import { router, Stack, useFocusEffect, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import Avatar from "../components/Avatar"
import { useAuth } from "../lib/auth"
import { deletePhoto, getChangelog, getRecap, getSupport, type Recap, shareRecap, type Locale, openSupportConversation, unwrapError, updateMe, uploadPhotoFromAsset, type User } from "../lib/api"
import { confirmDestructive, notify } from "../lib/confirm"
import { changelogSeenId } from "../lib/changelog"
import ShareButtons from "../components/ShareButtons"
import { shareLink } from "../lib/share"
import { rememberLanguage } from "../lib/language"
import { siteUrl } from "../lib/config"
import MyCourts from "../components/MyCourts"
import CourtRegularBadge from "../components/CourtRegularBadge"
import { ntrpText, fmtDelta, fmtRating } from "../lib/ntrp"
import { fonts, usePalette, useStyles, type Palette } from "../lib/theme"

// Read out by the screen reader in place of "RU", "KK", "EN".
const LANGUAGE_NAMES: Record<Locale, string> = { ru: "Русский", kk: "Қазақша", en: "English" }

export default function Me() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const { user, logout, deleteAccount, refresh } = useAuth()
  // Whether somebody is set up to answer "Write to the developer".
  const [support, setSupport] = useState(false)
  const [inviteCopied, setInviteCopied] = useState(false)
  useEffect(() => {
    getSupport().then((s) => setSupport(s.available)).catch(() => setSupport(false))
  }, [])
  // The year in numbers; nothing before the first match.
  const [recap, setRecap] = useState<Recap | null>(null)
  useFocusEffect(useCallback(() => {
    getRecap().then(setRecap).catch(() => setRecap(null))
  }, []))

  // A dot on "What's new" until its newest entry has been opened here;
  // re-checked whenever the profile comes back into view.
  const [changelogUnseen, setChangelogUnseen] = useState(false)
  useFocusEffect(useCallback(() => {
    Promise.all([getChangelog(), changelogSeenId()])
      .then(([entries, seen]) => setChangelogUnseen((entries[0]?.id ?? 0) > seen))
      .catch(() => setChangelogUnseen(false))
  }, []))
  const [editing, setEditing] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [form, setForm] = useState({
    first_name: user?.first_name || "",
    last_name: user?.last_name || "",
    city: user?.city || "",
    district: user?.district || "",
    phone: user?.phone || "",
    bio: user?.bio || "",
  })

  if (!user) return null

  const onPickPhoto = async () => {
    const perm = await ImagePicker.requestMediaLibraryPermissionsAsync()
    if (!perm.granted) return
    const result = await ImagePicker.launchImageLibraryAsync({
      mediaTypes: ["images"],
      allowsEditing: true,
      aspect: [1, 1],
      quality: 0.85,
    })
    if (result.canceled) return
    try {
      await uploadPhotoFromAsset(result.assets[0] as any)
      await refresh()
    } catch (err) {
      setError(unwrapError(err).message)
    }
  }

  const onSave = async () => {
    setError(null)
    try {
      await updateMe(form)
      await refresh()
      setEditing(false)
    } catch (err) {
      setError(unwrapError(err).message)
    }
  }

  const togglePrivacy = async (field: keyof User, value: boolean) => {
    try {
      await updateMe({ [field]: value } as Partial<User>)
      await refresh()
    } catch (err) {
      setError(unwrapError(err).message)
    }
  }

  const switchLanguage = (lng: Locale) => {
    i18n.changeLanguage(lng)
    rememberLanguage(lng)
    updateMe({ locale: lng }).then(refresh).catch(() => {})
  }

  return (
    <ScrollView automaticallyAdjustKeyboardInsets contentInsetAdjustmentBehavior="automatic" style={{ backgroundColor: colors.bg, flex: 1 }} contentContainerStyle={{ padding: 16, gap: 16, paddingBottom: 40 }} keyboardShouldPersistTaps="handled">
      {/* Set from the screen, so it changes with the language at once. */}
      <Stack.Screen options={{ title: t("sections.profile") }} />
      <View style={styles.card}>
        <View style={{ flexDirection: "row", gap: 16, alignItems: "center" }}>
          <Avatar user={user} size={72} />
          <View style={{ flex: 1 }}>
            <Text style={styles.name}>{user.full_name || (user.telegram_username ? `@${user.telegram_username}` : "—")}</Text>
            {user.telegram_username ? <Text style={styles.email}>Telegram: @{user.telegram_username}</Text> : null}
            {user.city && <Text style={styles.city}>{user.city}{user.district && `, ${user.district}`}</Text>}
          </View>
        </View>

        <View style={{ flexDirection: "row", gap: 8, marginTop: 12, flexWrap: "wrap" }}>
          <Pressable style={styles.smallBtn} onPress={onPickPhoto}>
            <Text style={styles.smallBtnText}>{t("me.upload_photo")}</Text>
          </Pressable>
          {user.photo_url && (
            <Pressable style={styles.smallBtn} onPress={async () => { await deletePhoto(); await refresh() }}>
              <Text style={styles.smallBtnText}>{t("me.remove_photo")}</Text>
            </Pressable>
          )}
          <Pressable style={styles.smallBtn} onPress={() => setEditing(!editing)}>
            <Text style={styles.smallBtnText}>{editing ? t("me.cancel") : t("me.edit")}</Text>
          </Pressable>
        </View>
        {error && <Text style={{ color: colors.loss, marginTop: 8 }}>{error}</Text>}
      </View>

      {editing && (
        <View style={styles.card}>
          <Field label={t("auth.first_name")} value={form.first_name} onChangeText={(v) => setForm({ ...form, first_name: v })} />
          <Field label={t("auth.last_name")} value={form.last_name} onChangeText={(v) => setForm({ ...form, last_name: v })} />
          <Field label={t("auth.city")} value={form.city} onChangeText={(v) => setForm({ ...form, city: v })} />
          <Field label={t("me.district")} value={form.district} onChangeText={(v) => setForm({ ...form, district: v })} />
          <Field label={t("me.phone")} value={form.phone} onChangeText={(v) => setForm({ ...form, phone: v })} />
          <Field label={t("me.bio")} value={form.bio} onChangeText={(v) => setForm({ ...form, bio: v })} multiline />
          <Pressable style={[styles.saveBtn, { marginTop: 8 }]} onPress={onSave}>
            <Text style={styles.saveBtnText}>{t("me.save")}</Text>
          </Pressable>
        </View>
      )}

      <View style={styles.card}>
        <Text style={styles.sectionTitle}>{t("privacy.title")}</Text>
        <PrivacyRow user={user} field="show_in_leaderboard" label={t("privacy.show_in_leaderboard")} onToggle={togglePrivacy} />
        <PrivacyRow user={user} field="show_full_name"      label={t("privacy.show_full_name")}      onToggle={togglePrivacy} />
        <PrivacyRow user={user} field="show_city"           label={t("privacy.show_city")}           onToggle={togglePrivacy} />
        <PrivacyRow user={user} field="show_district"       label={t("privacy.show_district")}       onToggle={togglePrivacy} />
        <PrivacyRow user={user} field="show_phone_to_opponents" label={t("privacy.show_phone_to_opponents")} onToggle={togglePrivacy} />
      </View>

      <View style={styles.card}>
        <Text style={styles.sectionTitle}>{t("me.language")}</Text>
        <View style={{ flexDirection: "row", gap: 8, marginTop: 8 }} accessibilityRole="radiogroup" accessibilityLabel={t("me.language")}>
          {(["ru", "kk", "en"] as Locale[]).map((lng) => (
            <Pressable
              key={lng}
              style={[styles.langBtn, i18n.resolvedLanguage === lng && styles.langBtnActive]}
              onPress={() => switchLanguage(lng)}
              accessibilityRole="radio"
              accessibilityState={{ checked: i18n.resolvedLanguage === lng }}
              accessibilityLabel={LANGUAGE_NAMES[lng]}
            >
              <Text style={i18n.resolvedLanguage === lng ? styles.langBtnActiveText : styles.langBtnText}>{lng.toUpperCase()}</Text>
            </Pressable>
          ))}
        </View>
      </View>

      {/* The player's public card (/i/<token> on the site): the one page about
          them anybody can open, and only with this link. */}
      <Pressable
        style={[styles.card, { flexDirection: "row", alignItems: "center", justifyContent: "space-between" }]}
        accessibilityRole="button"
        onPress={async () => {
          const prefix = i18n.resolvedLanguage === "kk" ? "/kk" : ""
          try {
            const how = await shareLink(t("invite.copy"), `${siteUrl()}${prefix}/i/${user.invite_token}`)
            if (how === "copied") setInviteCopied(true)
          } catch (e) { notify(unwrapError(e).message) }
        }}
      >
        <Text style={{ color: colors.hotText, fontWeight: "600" }}>{inviteCopied ? t("invite.copied") : t("invite.copy")}</Text>
      </Pressable>

      <View style={styles.card}>
        <Text style={styles.sectionTitle}>{t("me.ratings")}</Text>
        {user.turnout.attended + user.turnout.missed > 0 && (
          <Text style={{ color: colors.muted, fontSize: 12, marginTop: 4 }}>
            {t("players.turnout", { attended: user.turnout.attended, total: user.turnout.attended + user.turnout.missed })}
          </Text>
        )}
        {user.regular_at.length > 0 && (
          <View style={{ marginTop: 4, gap: 2 }}>
            {user.regular_at.map((r) => <CourtRegularBadge key={r.court_id} regular={r} />)}
          </View>
        )}
        {user.ratings.length === 0 ? (
          <Text style={{ color: colors.muted, marginTop: 8 }}>{t("me.no_ratings")}</Text>
        ) : (
          user.ratings.map((r) => (
            <View key={r.id} style={styles.ratingRow}>
              <View>
                <Text style={{ fontWeight: "600" }}>{r.sport_name}</Text>
                <Text style={{ color: colors.muted, fontSize: 12 }}>{t("leaderboard.matches_count", { count: r.matches_played })}</Text>
                {r.matches_played > 0 && (
                  <Text style={{ color: colors.muted, fontSize: 12 }}>{t("players.reliability", { pct: r.reliability })}</Text>
                )}
              </View>
              {r.provisional ? (
                // The hint is a sentence; it wraps under the label instead of
                // pushing "Calibrating" off the card.
                <View style={{ alignItems: "flex-end", flexShrink: 1, marginLeft: 12 }}>
                  <Text style={[ styles.score, { color: colors.muted, fontSize: 14, fontWeight: "500" } ]}>{t("rating.calibrating", { defaultValue: "Calibrating" })}</Text>
                  <Text style={{ fontSize: 11, color: colors.muted, textAlign: "right" }}>
                    {t("rating.calibrating_hint_self", { count: r.matches_to_calibrate, defaultValue: `${r.matches_to_calibrate} more matches` })}
                  </Text>
                  {r.ntrp && <Text style={styles.ntrp}>{ntrpText(t, r.ntrp, true)}</Text>}
                </View>
              ) : (
                <View style={{ alignItems: "flex-end" }}>
                  <Text style={styles.score}>{fmtRating(r.score)}</Text>
                </View>
              )}
            </View>
          ))
        )}
      </View>

      {recap && recap.matches > 0 && (
        <View style={styles.card}>
          <Text style={styles.sectionTitle}>{t("recap.title", { year: recap.year })}</Text>
          <View style={{ flexDirection: "row", flexWrap: "wrap", marginTop: 10, rowGap: 12 }}>
            {[
              [String(recap.matches), t("recap.matches")],
              [`${recap.wins}–${recap.losses}`, t("recap.wins_losses")],
              ...(recap.rating ? [[fmtDelta(recap.rating.delta), t("recap.rating", { from: fmtRating(recap.rating.from), to: fmtRating(recap.rating.to) })]] : []),
              ...(recap.courts ? [[String(recap.courts), t("recap.courts")]] : []),
            ].map(([value, label]) => (
              <View key={label} style={{ width: "50%" }}>
                <Text style={{ fontSize: 22, fontWeight: "700" }}>{value}</Text>
                <Text style={{ fontSize: 12, color: colors.muted }}>{label}</Text>
              </View>
            ))}
          </View>
          {recap.top_opponent && <Text style={styles.recapLine}>{t("recap.top_opponent", { name: recap.top_opponent.user.full_name, count: recap.top_opponent.matches })}</Text>}
          {recap.longest && <Text style={styles.recapLine}>{t("recap.longest", { score: recap.longest.score, name: recap.longest.opponent.full_name })}</Text>}
          {recap.best_win && <Text style={styles.recapLine}>{t("recap.best_win", { gap: recap.best_win.gap, name: recap.best_win.opponent.full_name })}</Text>}
          <ShareButtons load={() => shareRecap(recap.year)} onError={notify} />
        </View>
      )}

      <MyCourts city={user.city} />

      {support && (
        <View style={styles.card}>
          <Text style={styles.sectionTitle}>{t("support.title")}</Text>
          <Text style={{ color: colors.muted, fontSize: 13, marginTop: 4, lineHeight: 19 }}>{t("support.lead")}</Text>
          <Pressable
            style={{ backgroundColor: colors.hot, padding: 12, borderRadius: 8, alignItems: "center", marginTop: 12 }}
            onPress={async () => {
              try {
                router.push(`/chat/${await openSupportConversation()}` as Href)
              } catch (err) {
                notify(unwrapError(err).message)
              }
            }}
          >
            <Text style={{ color: colors.hotInk, fontWeight: "600" }}>{t("support.button")}</Text>
          </Pressable>
        </View>
      )}

      <Pressable style={[styles.card, { flexDirection: "row", alignItems: "center" }]} onPress={() => router.push("/faq" as Href)}>
        <Text style={[styles.sectionTitle, { flex: 1 }]}>{t("faq.title")}</Text>
        <Text style={{ color: colors.muted, fontSize: 18 }}>›</Text>
      </Pressable>

      <Pressable style={[styles.card, { flexDirection: "row", alignItems: "center" }]} onPress={() => router.push("/whats-new" as Href)}>
        <Text style={[styles.sectionTitle, { flex: 1 }]}>{t("whats_new.title")}</Text>
        {changelogUnseen && <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: colors.hot, marginRight: 8 }} />}
        <Text style={{ color: colors.muted, fontSize: 18 }}>›</Text>
      </Pressable>

      <Pressable style={styles.logoutBtn} onPress={logout}>
        <Text style={styles.logoutText}>{t("me.logout")}</Text>
      </Pressable>

      {/* The stores require deletion inside the app; it stays out of the way
          at the bottom, behind a confirm. */}
      <View style={styles.dangerZone}>
        <Text style={styles.dangerTitle}>{t("me.delete_title")}</Text>
        <Text style={styles.dangerLead}>{t("me.delete_lead")}</Text>
        <Pressable
          onPress={async () => {
            const ok = await confirmDestructive({
              title: t("me.delete_title"),
              message: t("me.delete_confirm"),
              confirmLabel: t("me.delete_button"),
              cancelLabel: t("common.cancel"),
            })
            if (!ok) return
            try {
              await deleteAccount()
            } catch (err) {
              notify(unwrapError(err).message)
            }
          }}
        >
          <Text style={styles.dangerLink}>{t("me.delete_button")}</Text>
        </Pressable>
      </View>

      <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 16, justifyContent: "center", paddingVertical: 8 }}>
        <Pressable onPress={() => router.push("/legal/terms" as Href)}><Text style={{ color: colors.muted, fontSize: 13 }}>{t("legal.terms")}</Text></Pressable>
        <Pressable onPress={() => router.push("/legal/privacy" as Href)}><Text style={{ color: colors.muted, fontSize: 13 }}>{t("legal.privacy")}</Text></Pressable>
      </View>
    </ScrollView>
  )
}

function Field({ label, multiline, ...rest }: { label: string; value: string; onChangeText: (v: string) => void; multiline?: boolean }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  return (
    <View style={{ marginBottom: 8 }}>
      <Text style={{ fontSize: 13, fontWeight: "600", color: colors.muted, marginBottom: 4 }}>{label}</Text>
      <TextInput
        style={[styles.input, multiline && { minHeight: 80, textAlignVertical: "top" }]}
        multiline={multiline}
        {...rest}
      />
    </View>
  )
}

function PrivacyRow({ user, field, label, onToggle }: { user: User; field: keyof User; label: string; onToggle: (f: keyof User, v: boolean) => void }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  return (
    <View style={styles.privacyRow}>
      <Text style={{ flex: 1, fontSize: 14 }}>{label}</Text>
      <Switch accessibilityLabel={label} value={Boolean(user[field])} onValueChange={(v) => onToggle(field, v)} trackColor={{ true: colors.hot, false: colors.line }} thumbColor={colors.surface} />
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  ntrp: { fontSize: 12, fontWeight: "700", color: colors.hotText, textAlign: "right" },
  card: { backgroundColor: colors.surface, borderRadius: 12, padding: 16, borderWidth: 1, borderColor: colors.line },
  name: { fontSize: 20, fontWeight: "700" },
  email: { fontSize: 14, color: colors.muted },
  city: { fontSize: 13, color: colors.muted, marginTop: 2 },
  sectionTitle: { fontSize: 16, fontWeight: "700" },
  ratingRow: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", paddingVertical: 8, borderTopWidth: 1, borderTopColor: colors.line, marginTop: 8 },
  score: { fontSize: 22, fontFamily: fonts.displayHeavy },
  logoutBtn: { backgroundColor: colors.surface, padding: 14, borderRadius: 8, alignItems: "center", borderWidth: 1, borderColor: colors.line },
  logoutText: { color: colors.loss, fontWeight: "600" },
  dangerZone: { marginTop: 24, gap: 6 },
  recapLine: { fontSize: 13, color: colors.text, marginTop: 8 },
  dangerTitle: { fontSize: 14, fontWeight: "600", color: colors.text },
  dangerLead: { fontSize: 12, color: colors.muted, lineHeight: 17 },
  dangerLink: { color: colors.loss, fontSize: 13, fontWeight: "600", paddingVertical: 6 },
  smallBtn: { backgroundColor: colors.surface2, paddingHorizontal: 12, paddingVertical: 8, borderRadius: 6 },
  smallBtnText: { color: colors.text, fontSize: 13, fontWeight: "600" },
  saveBtn: { backgroundColor: colors.hot, padding: 12, borderRadius: 8, alignItems: "center" },
  saveBtnText: { color: colors.hotInk, fontWeight: "600" },
  input: { backgroundColor: colors.surface, borderWidth: 1, borderColor: colors.line, borderRadius: 8, padding: 10, fontSize: 14 },
  privacyRow: { flexDirection: "row", alignItems: "center", paddingVertical: 8, borderTopWidth: 1, borderTopColor: colors.line, marginTop: 4 },
  langBtn: { flex: 1, padding: 10, borderRadius: 6, backgroundColor: colors.surface2, alignItems: "center" },
  langBtnActive: { backgroundColor: colors.hot },
  langBtnText: { color: colors.muted, fontWeight: "700" },
  langBtnActiveText: { color: colors.hotInk, fontWeight: "700" },
})
