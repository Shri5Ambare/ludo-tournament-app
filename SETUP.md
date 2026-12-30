# 🚀 Ludo Tournament App — Complete Setup Guide

---

## 1. 📦 Install Flutter Dependencies

```bash
cd ludo-tournament-app
flutter pub get
```

---

## 2. 🗄️ Supabase Setup (Online Multiplayer)

### 2.1 Create Supabase Project

1. Go to [supabase.com](https://supabase.com) → **New Project**
2. Choose region: `ap-southeast-1` (Singapore) for Nepal/South Asia
3. Note your **Project URL** and **anon key** from Settings → API

### 2.2 Set Credentials

**Option A — Hardcode (dev only):**
Edit `lib/services/supabase_service.dart`:
```dart
const String kSupabaseUrl  = 'https://xxxxxxxxxxxx.supabase.co';
const String kSupabaseAnonKey = 'eyJhbGciOi...';
```

**Option B — dart-define (recommended):**
```bash
flutter run \
  --dart-define=SUPABASE_URL=https://xxxxxxxxxxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJhbGciOi...
```

---

### 2.3 SQL Schema

Run in **Supabase → SQL Editor → New Query**:

```sql
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Profiles
CREATE TABLE IF NOT EXISTS profiles (
  id              UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  username        TEXT UNIQUE NOT NULL,
  avatar_emoji    TEXT DEFAULT '🎮',
  level           INT DEFAULT 1,
  wins            INT DEFAULT 0,
  losses          INT DEFAULT 0,
  coins           INT DEFAULT 500,
  xp              INT DEFAULT 0,
  win_streak      INT DEFAULT 0,
  tournaments_won INT DEFAULT 0,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- Online rooms
CREATE TABLE IF NOT EXISTS online_rooms (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  host_id     UUID REFERENCES profiles(id) ON DELETE SET NULL,
  room_code   TEXT UNIQUE NOT NULL,
  game_mode   TEXT DEFAULT 'classic' CHECK (game_mode IN ('classic', 'quick')),
  turn_timer  INT DEFAULT 30,
  max_players INT DEFAULT 4 CHECK (max_players BETWEEN 2 AND 4),
  status      TEXT DEFAULT 'waiting'
              CHECK (status IN ('waiting', 'starting', 'in_progress', 'finished')),
  created_at  TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS rooms_code_idx ON online_rooms(room_code);

-- Room players
CREATE TABLE IF NOT EXISTS room_players (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id       UUID REFERENCES online_rooms(id) ON DELETE CASCADE NOT NULL,
  player_id     UUID REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  player_name   TEXT NOT NULL,
  player_index  INT NOT NULL CHECK (player_index BETWEEN 0 AND 3),
  is_ready      BOOL DEFAULT FALSE,
  is_host       BOOL DEFAULT FALSE,
  joined_at     TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(room_id, player_id),
  UNIQUE(room_id, player_index)
);

-- Game events  (Realtime source of truth for sync)
CREATE TABLE IF NOT EXISTS game_events (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id     UUID REFERENCES online_rooms(id) ON DELETE CASCADE NOT NULL,
  player_id   UUID,
  event_type  TEXT NOT NULL,
  payload     JSONB DEFAULT '{}',
  created_at  TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS events_room_idx ON game_events(room_id, created_at);

-- Spectators
CREATE TABLE IF NOT EXISTS spectators (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id      UUID REFERENCES online_rooms(id) ON DELETE CASCADE NOT NULL,
  user_id      UUID REFERENCES profiles(id) ON DELETE CASCADE,
  username     TEXT NOT NULL,
  avatar_emoji TEXT DEFAULT '👀',
  joined_at    TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(room_id, user_id)
);

-- Friend requests
CREATE TABLE IF NOT EXISTS friend_requests (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  from_id    UUID REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  to_id      UUID REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  status     TEXT DEFAULT 'pending' CHECK (status IN ('pending','accepted','rejected')),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(from_id, to_id)
);

-- Game invites
CREATE TABLE IF NOT EXISTS game_invites (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  from_id    UUID REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  to_id      UUID REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  room_code  TEXT NOT NULL,
  game_mode  TEXT DEFAULT 'classic',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  expires_at TIMESTAMPTZ DEFAULT (NOW() + INTERVAL '10 minutes')
);

-- Tournaments
CREATE TABLE IF NOT EXISTS tournaments (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name          TEXT NOT NULL,
  host_id       UUID REFERENCES profiles(id),
  status        TEXT DEFAULT 'active',
  player_names  TEXT[] DEFAULT '{}',
  champion_name TEXT,
  created_at    TIMESTAMPTZ DEFAULT NOW()
);
```

---

### 2.4 Row Level Security (RLS)

```sql
-- Profiles
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "profiles_read"   ON profiles FOR SELECT USING (true);
CREATE POLICY "profiles_insert" ON profiles FOR INSERT WITH CHECK (id = auth.uid());
CREATE POLICY "profiles_update" ON profiles FOR UPDATE USING (id = auth.uid());

-- Rooms
ALTER TABLE online_rooms ENABLE ROW LEVEL SECURITY;
CREATE POLICY "rooms_read"   ON online_rooms FOR SELECT USING (true);
CREATE POLICY "rooms_insert" ON online_rooms FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);
CREATE POLICY "rooms_update" ON online_rooms FOR UPDATE USING (host_id = auth.uid());

-- Room players
ALTER TABLE room_players ENABLE ROW LEVEL SECURITY;
CREATE POLICY "rp_read"   ON room_players FOR SELECT USING (true);
CREATE POLICY "rp_insert" ON room_players FOR INSERT WITH CHECK (player_id = auth.uid());
CREATE POLICY "rp_update" ON room_players FOR UPDATE USING (player_id = auth.uid());
CREATE POLICY "rp_delete" ON room_players FOR DELETE USING (player_id = auth.uid());

-- Game events
ALTER TABLE game_events ENABLE ROW LEVEL SECURITY;
CREATE POLICY "ge_read"   ON game_events FOR SELECT USING (true);
CREATE POLICY "ge_insert" ON game_events FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

-- Spectators
ALTER TABLE spectators ENABLE ROW LEVEL SECURITY;
CREATE POLICY "spec_read"   ON spectators FOR SELECT USING (true);
CREATE POLICY "spec_insert" ON spectators FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);
CREATE POLICY "spec_delete" ON spectators FOR DELETE USING (user_id = auth.uid());

-- Friend requests
ALTER TABLE friend_requests ENABLE ROW LEVEL SECURITY;
CREATE POLICY "fr_read"   ON friend_requests FOR SELECT
  USING (from_id = auth.uid() OR to_id = auth.uid());
CREATE POLICY "fr_insert" ON friend_requests FOR INSERT WITH CHECK (from_id = auth.uid());
CREATE POLICY "fr_update" ON friend_requests FOR UPDATE USING (to_id = auth.uid());

-- Game invites
ALTER TABLE game_invites ENABLE ROW LEVEL SECURITY;
CREATE POLICY "gi_read"   ON game_invites FOR SELECT
  USING (from_id = auth.uid() OR to_id = auth.uid());
CREATE POLICY "gi_insert" ON game_invites FOR INSERT WITH CHECK (from_id = auth.uid());
CREATE POLICY "gi_delete" ON game_invites FOR DELETE
  USING (from_id = auth.uid() OR to_id = auth.uid());
```

---

### 2.5 Enable Realtime

```sql
ALTER PUBLICATION supabase_realtime ADD TABLE game_events;
ALTER PUBLICATION supabase_realtime ADD TABLE room_players;
ALTER PUBLICATION supabase_realtime ADD TABLE spectators;
ALTER PUBLICATION supabase_realtime ADD TABLE game_invites;
```

Or via Dashboard: **Database → Replication → Tables** → toggle each table.

### 2.6 Auth Settings

**Authentication → Providers:**
- ✅ Email/Password
- ✅ Anonymous sign-ins (for guest mode)

---

## 3. 🎵 Sounds

Sound effects are included in `assets/audio/` as `.wav` files. `lib/services/audio_service.dart` lists when each one plays, and `lib/services/haptics.dart` holds the vibration that goes with it. To use your own, replace a file and keep its name. `hop_1.wav` to `hop_6.wav` hold one tap per square, 150 ms apart, to match `Motion.hop` in `lib/core/motion.dart`.

They are cut from real recordings that are free for any use, also in paid apps (CC0, no credit needed), all from [OpenGameArt](https://opengameart.org):

| Sounds | Recording |
|--------|-----------|
| Dice | `wooden-dice-on-wodden-table-roll` |
| Pawns, buttons, clock, no move, cutting, the gate | `100-cc0-metal-and-wood-sfx`, `boardgame-piece-wobbles` |
| Your turn, a six, getting home, winning, losing | `85-short-music-jingles` by Kenney |
| Coins, metal pot, glass | `50-rpg-sound-effects` and `interface-sounds` by Kenney |

---

## 4. 🔤 Fonts

Yatra One and Mukta are included in `assets/fonts/` with their open font licences. Nothing to download.

---

## 5. 📦 Build APK

### Debug APK

```bash
flutter build apk --debug
# → build/app/outputs/flutter-apk/app-debug.apk
```

### Your signing key (once)

Google Play needs every version of the app signed with the same key. Make it once:

```bash
mkdir -p android/keystore
keytool -genkey -v -keystore android/keystore/release.jks \
  -alias ludo_tournament -keyalg RSA -keysize 2048 -validity 10000
```

`keytool` asks for a password and your details. Then:

```bash
cp android/key.properties.example android/key.properties   # and fill in the passwords
```

Release builds now use your key. **Back up `release.jks` and the password somewhere safe, outside this project.** Neither is ever committed to git. When you first upload, keep Play App Signing switched on, so Google can help if you lose this key.

For each update, raise the number after `+` in `version:` in `pubspec.yaml`.

### Build it

```bash
./build_apk.sh test   # for your own phone, with test ads
./build_apk.sh aab    # for Google Play, with real ads once your signing key is set up
```

The files land in `build/apk/`. Use this script rather than `flutter build --release`, which always includes real ads.

---

## 6. 💰 Ads (AdMob)

The app has its own AdMob IDs: the app ID is `admobAppId` in `android/gradle.properties`, and the ad units are in `lib/core/ads/ad_config.dart`.

| Build | Ads |
|-------|-----|
| `./build_apk.sh test` | Test ads. Use this on your own phone |
| Any `./build_apk.sh` build without `android/key.properties` | Test ads |
| `./build_apk.sh aab` with your signing key | **Real ads**, for Google Play |

**Never tap your own real ads**: it can get the account suspended. Once the app is live, add your phone in AdMob under **Settings → Test devices** before you play the Google Play version.

Still to do in AdMob:

1. Open **Privacy & messaging** and publish a European regulations message for this app. Without one, ads may not load at all.
2. After publishing on Google Play, link the store listing and set up `app-ads.txt` on your developer website.

| Ad | Where | Limit |
|----|-------|-------|
| Banner | Home, Collection, Missions | – |
| Reward video | Result, Daily gift, Collection, Missions, Weekly cup | Only when the player chooses it. Free coins in Collection: 3 a day. Trying an item for one game: no limit. Changing a mission: once a day. Extra cup chances: 3 a day |

The game itself needs no internet. While the phone is online the app keeps 3 reward videos ready (`rewardedBuffer` in `lib/core/ads/ad_config.dart`), so they can still be offered if the connection drops. Google's ads expire after about an hour, so someone who stays offline longer sees none until they reconnect.

There are no full-screen ads between games, on purpose: they interrupt players. The full-screen ad unit in AdMob is unused.

In the Play Console, declare that the app contains ads and uses the advertising ID, fill in Data safety, add a privacy policy, and set the target age. An app aimed at children must follow Google's Families ads rules and needs extra ad settings first.

---

## 7. 📊 Play statistics (Firebase)

Shows how many people come back after 1, 7 and 30 days, which modes they play and which reward videos they watch. It is off until you connect a free Firebase project:

1. At https://console.firebase.google.com create a project, with Google Analytics on.
2. Add an Android app with the package name `com.ssitnexus.ludo_tournament_app`.
3. Download `google-services.json` and put it in `android/app/`.
4. Add the statistics section below to `assets/legal/privacy_policy.txt` and `docs/privacy-policy.html`. A test fails until both have it. Update the Data safety answers too.

> We use Google's Firebase Analytics to count how the game is used: how often it is opened, which modes are played, and which videos are watched. It uses a random number for each install, not your name or your advertising ID. It stays off where the law asks for consent first, and you can turn it off under Settings.

Only Google Play builds send statistics, so your own test builds never change the numbers. People in Europe aren't counted.

A "remove ads" purchase isn't included: Google doesn't let developers in Nepal register to sell on Google Play ([supported locations](https://support.google.com/googleplay/android-developer/answer/9306917)).

---

## 8. 🌐 Languages

English text sits in the code, inside `tr('...')`. Its Nepali is in `lib/core/l10n/nepali.dart`: to change a translation, edit the text after the colon and keep parts such as `{name}` and `{n}`. New text needs a line there too, or a test fails.

Players choose a language on the first start and can change it in Settings. The privacy policy is in English only.

---

## 9. ✅ Pre-launch Checklist

- [ ] App tried on a real phone, with test ads showing
- [ ] Signing key made and backed up (section 5)
- [ ] European regulations message published in AdMob (section 6)
- [ ] `docs/privacy-policy.html` published, and its address added in the Play Console
- [ ] Store listing filled in from `store/listing.md`, and in Nepali from `store/listing-ne.md`
- [ ] Closed test finished. New personal developer accounts need 12 testers for 14 days
- [ ] `./build_apk.sh aab` run with no warnings, and the `.aab` uploaded

### Online play

Online, friends and leaderboard screens are hidden because they don't work yet. `AppConstants.onlineEnabled` brings them back. Before turning it on, fix turn syncing, make `supabase/schema.sql` match the app, and update the privacy policy.

---

## 10. 🛠️ Useful Commands

```bash
flutter run                          # debug
flutter run --release                # release mode on device
flutter analyze                      # static analysis
flutter test                         # unit tests
flutter clean && flutter pub get     # reset build cache
flutter pub outdated                 # check for dep updates
```

---

*Built by SSiT Nexus · [ssitnexus.com](https://ssitnexus.com)*
