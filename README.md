# VR Jeevan — Digital Bahi-Khata

Simple, real-time Flutter + Supabase mobile app for personal lending (2-user live sync between **Papa** and **Partner**).

## Setup
1. Open your Supabase project's **SQL Editor** and run [`supabase/schema.sql`](supabase/schema.sql).
2. Add your Supabase URL and Anon Key in `lib/config/supabase_config.dart` (or add GitHub Actions secrets `SUPABASE_URL` and `SUPABASE_ANON_KEY`).
3. Download the latest APK from **Releases** (built automatically on every `v*` tag via GitHub Actions).

## Default PINs
- **Papa:** `1234`
- **Partner:** `5678`
