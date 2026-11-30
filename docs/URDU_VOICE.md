# Urdu voice — what was chosen, and what was not

## The problem (from the Premium brief)

The Phase 8 Urdu voice sounded unnatural. The brief asked for
genuinely natural Pakistani Urdu: a supported Urdu TTS voice,
preferably locale `ur-PK`, concise conversational wording — not
an English voice pronouncing Roman Urdu and calling it Urdu.

## What this build does

- **On-device Android TTS, locale `ur-PK`.** The native
  `VoicePlugin.kt` asks Android for a Urdu voice. Before speaking
  Urdu it checks availability (`languageAvailability`):
  - `available` → speaks Urdu script in the `ur-PK` voice.
  - `missingData` → the app says so on screen ("Urdu voice is
    not installed on this phone") and speaks the same summary in
    Roman Urdu instead. It never presents the English voice
    reading Roman Urdu as natural Urdu.
  - `notSupported` → honest message, no speech.
- **Conversational Pakistani Urdu summaries.** The Urdu templates
  in `lib/core/utils/voice_summary.dart` were rewritten in
  everyday wording, e.g. the recommendation line is the brief's
  own example: "اگر آپ کو ان اجازتوں کی ضرورت نہیں، تو انہیں
  موبائل کی سیٹنگز سے بند کر دیں۔"
- **Voice settings.** Settings > Language & voice has a speech
  speed slider (0.75–1.25×, applied natively), a Test voice
  button, and "Open voice settings" which opens Android's TTS
  settings so the user can install a Urdu voice.
- **Voice previews.** The player bar shows the speaking language,
  state, and speed; the Test voice button previews one line in
  the selected language.

## What was evaluated and NOT integrated: cloud neural TTS

A cloud neural voice (e.g. Google Cloud Text-to-Speech, or a
Gemini speech-generation endpoint) was considered and **not**
integrated in this build, for reasons that must be settled
before any integration:

1. **Not verified.** No provider's Urdu neural voice quality,
   Dart/Flutter SDK compatibility, or pricing was verified
   against a live account in this cycle. Nothing is claimed
   about a provider that was not actually checked.
2. **Cost.** Cloud TTS is usage-priced. The project rule is
   free tools only, no paid dependency without explicit
   approval and a cost breakdown first. No cost figure is
   quoted here because none was verified.
3. **Data handling.** Cloud synthesis sends the spoken text
   (app names, permission summaries) to a third party. That
   needs a separate, explicit consent — distinct from the
   Gemini analysis consent — and backend-only credentials.
   No such consent flow or credential plumbing exists yet.
4. **Offline-first.** On-device TTS works without internet and
   without sending anything anywhere. That matches the
   privacy promise; a cloud voice would be an opt-in
   upgrade, never the default.

**Before integrating a cloud voice, verify and record:**
provider and voice id, `ur-PK` support, price per character /
per request, Flutter/Dart SDK or REST compatibility, what data
leaves the device, and the separate consent text. Then add it
behind that consent, with the on-device voice kept as the
default. Do not ship a cloud voice on the basis of this
document alone.

## What is NOT claimed

- Native-quality Urdu pronunciation is **not claimed**. No
  Urdu speech has been heard from a physical device in this
  build — the TTS bridge, the fallback logic, and the
  summaries are covered by Flutter tests, not by a listening
  test. See `docs/FINAL_TESTING_CHECKLIST.md` §11: install a
  Urdu voice on the SM-A065F, tap Listen in Urdu, and judge
  the result by ear.
- If the installed Urdu voice sounds robotic or wrong on the
  phone, that is a device-voice result, not a code bug — the
  app can only use the voices Android offers it. The
  checklist asks for the voice name and a quality judgement
  so the next step (keep on-device, or evaluate cloud) is
  decided from evidence.
