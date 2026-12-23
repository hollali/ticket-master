# Ticket Master (Flutter + Supabase)

A Ticketmaster-like ticketing app built with Flutter and Supabase (Auth, Postgres, Realtime).

## Features
- Browse and search events, filter by category
- Event detail with tier selection and live availability
- Atomic booking via a Postgres RPC (`create_booking`)
- My Tickets with QR-style ticket codes (tap to copy)
- Email/password auth, including 6-digit OTP email confirmation
- Light / dark / system theme (remembered between launches)
- Animated, accessible UI (honours the OS "reduce motion" setting)

## Setup
1. Install Flutter.
2. Create a Supabase project.
3. Run the SQL in `supabase/schema.sql` in the Supabase SQL Editor. It creates the
   tables, RLS policies, the `create_booking` function, realtime publication and
   indexes, and is safe to re-run.
4. Copy `.env.example` to `.env` and fill in your Supabase project URL and
   publishable (anon) key. `.env` is git-ignored.
5. Run:
   ```
   flutter pub get
   flutter run --dart-define-from-file=.env
   ```

You can also pass the values individually:

```
flutter run \
  --dart-define=SUPABASE_URL=https://<project>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
```

If the values are missing, the app shows a setup screen instead of crashing.

## Email confirmation (OTP)
New accounts confirm with a 6-digit code typed into the app, so no redirect
URL or deep link is needed.

1. Supabase Dashboard → **Authentication → Providers → Email**: keep
   **Confirm email** enabled.
2. **Authentication → Email Templates → Confirm signup**: include the token,
   e.g.
   ```html
   <p>Your confirmation code is: <strong>{{ .Token }}</strong></p>
   ```
   (You can keep the confirmation link too.)
3. Configure **SMTP settings** with a real provider (Resend, SendGrid,
   Postmark, ...) for reliable delivery. Supabase's built-in mailer is heavily
   rate-limited and only meant for testing.

For local development you can instead disable **Confirm email**, or run the
Supabase CLI locally (`supabase start`) and read captured emails at
`http://localhost:54324`.

## Supabase Tables
- `events` (title, description, category, venue_name, venue_city, image_url, start_time, end_time, status)
- `ticket_tiers` (event_id, name, price, quantity, available)
- `users`, `bookings`, `booking_items`, `tickets` (defined in `supabase/schema.sql`)

## Tests
```
flutter test
```
