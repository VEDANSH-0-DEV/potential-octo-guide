# Parivar Parichay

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
  - Import: upload a CSV; those people sign in with their email and 10-digit mobile number (details below)
  - Activity: log of every admin action (who did what, when)
  - Settings: require approval on/off, exports, list of admins
- News tab: admins post, pin, edit and delete announcements; approved members read them
- New sign-ups start as pending and see a waiting screen until an admin approves them
- Members directory: search by name, city, work or organisation; filter by state
- Profile page shows age (not date of birth) and tap-to-call / tap-to-email

## Setup
1. `flutter create --org io.dhartiputra --project-name dhartiputra .` (run inside this folder; adds android/ios/windows runners and keeps lib/)
2. `flutter pub get`
3. Supabase: SQL Editor -> run `supabase/schema.sql`, then `supabase/admin.sql`, then `supabase/admin_tools.sql`, then `supabase/admin_panel.sql`, then `supabase/import.sql`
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

## Importing people from a CSV
Admin -> Import -> Choose CSV file. The preview shows who is ready and who is skipped (and why) before anything is saved.
"Download template" gives you the column layout. The old app's headers (Serial No., Surname (Or Gotra), Email Id,
Deptt/Org/Company Name, Mob-1, Father's Name, and so on) are recognised, including the repeated City/State/Pin Code columns.
Needed for every person: an email, Mobile 1 (10 digits) and a first name. Re-importing the same file is safe.

Imported people are not shown in the directory until they sign in. The first time they enter their email and mobile
number as the password, the app creates their account, builds their profile from the CSV, and approves it. They are
asked to choose their own password afterwards (My profile -> Change password).

Supabase settings this relies on (Authentication):
- Sign In / Providers -> Email -> turn **Confirm email** off, so the account is usable straight away
  (if it stays on, people confirm once by email, then sign in).
- Password requirements: don't require letters/symbols. A 10-digit number has to be accepted.

A mobile number is easy to guess, so ask people to change their password at first sign-in, and remove imports that
nobody claims (Import -> Remove the ones still waiting).

## Name and logo
The app is called Parivar Parichay. The logo is a family (two adults and a child) in red and orange, in `assets/icon/`.
The workflow turns it into the Android and Windows app icons. For iOS run `dart run flutter_launcher_icons` locally.
The code package is still named `dhartiputra` internally; users never see it.
