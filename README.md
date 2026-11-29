# Dhartiputra

Flutter + Supabase app for Android, iOS and Windows. Members sign in, fill a six-step profile,
and browse a searchable directory.

## What's inside
- Sign in with email/password or Google
- Six-step profile wizard (About you, Work, Contact, Addresses, Family, Check and save). It is also the edit screen
- Every field from your list: serial no. (auto), title, first/second name, surname or gotra, two emails,
  profession, designation, organisation, ministry, office/residence/permanent addresses,
  office and home phones, two mobiles, father's name, date of birth, spouse, children, photo
- Admin panel (admins only), four tabs:
  - Overview: counts, a pending-approval banner, where members live
  - Members: search, filter, sort; approve/reject/move to pending, edit details, make or remove admin, delete; long-press for bulk actions; export CSV of everyone, the current list or a selection
  - Activity: log of every admin action (who did what, when)
  - Settings: require approval on/off, exports, list of admins
- News tab: admins post, pin, edit and delete announcements; approved members read them
- New sign-ups start as pending and see a waiting screen until an admin approves them
- Members directory: search by name, city, work or organisation; filter by state
- Profile page shows age (not date of birth) and tap-to-call / tap-to-email

## Setup
1. `flutter create --org io.dhartiputra --project-name dhartiputra .` (run inside this folder; adds android/ios/windows runners and keeps lib/)
2. `flutter pub get`
3. Supabase: SQL Editor -> run `supabase/schema.sql`, then `supabase/admin.sql`, then `supabase/admin_tools.sql`, then `supabase/admin_panel.sql`
4. Put your URL and anon key in `lib/config.dart` (or pass `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`)
5. `flutter run`
6. Sign in, save your own profile, then make yourself the first admin in the SQL Editor:
   `update profiles set is_admin = true, status = 'approved' where email = 'you@example.com';`
   Restart the app and the Admin tab appears.

## CSV export
Admin -> Members -> menu (or Settings). On Android/iOS it opens the share sheet; on Windows it saves to your Downloads folder.
The file has a BOM so Excel shows Hindi text correctly. Exports include date of birth, so treat the file as private.

## GitHub Actions
`.github/workflows/main.yml` runs analysis, builds an Android APK and a Windows zip, and attaches both to a
release when you push a tag like `v1.0.0`. Add repository secrets `SUPABASE_URL` and `SUPABASE_ANON_KEY` first.
The APK is built with Flutter's debug signing; add your own keystore before publishing to the Play Store.

## Android release builds
`flutter create` leaves the INTERNET permission out of the release manifest. The GitHub workflow adds it for you;
if you build locally, add `<uses-permission android:name="android.permission.INTERNET"/>` above `<application` in
`android/app/src/main/AndroidManifest.xml`.

## Google sign-in
Supabase -> Authentication -> Providers -> Google: add your Google client ID and secret.
Add `io.dhartiputra.app://login-callback` to Authentication -> URL Configuration -> Redirect URLs.
On Android, add this inside `<activity>` in `AndroidManifest.xml`:

    <intent-filter>
      <action android:name="android.intent.action.VIEW"/>
      <category android:name="android.intent.category.DEFAULT"/>
      <category android:name="android.intent.category.BROWSABLE"/>
      <data android:scheme="io.dhartiputra.app" android:host="login-callback"/>
    </intent-filter>

On iOS add the same scheme under URL Types in Info.plist. Email sign-in works everywhere with no extra setup,
which is the easier route on Windows.

## Privacy note
Any signed-in member can read every profile row, including date of birth. The app only shows age,
but if you want DOB hidden at the database level, move it to a separate owner-only table later.
