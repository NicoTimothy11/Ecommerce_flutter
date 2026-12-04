# ADR-0001: Enforce Roles with Supabase Row Level Security, not in the app

Status: accepted — 2026-12-04

## Context
The app talks to Supabase directly with the anon key. Anyone holding that key and a valid session can call the REST API without going through our UI. Hiding admin buttons therefore protects nothing.

## Decision
- Each Role check lives in Postgres: RLS policies on every table, plus a `security definer` helper `is_admin()` that reads `profiles.role`.
- Customers can update only the `display_name` column of their own Profile, through a column-level `GRANT`. Roles and bans can never be changed from the client.
- Banning goes through the `admin_set_banned` RPC, which checks `is_admin()` itself.
- The app also hides admin screens, but only for the user's convenience.

## Consequences
- RLS mistakes are security bugs, so the backend plan includes a manual RLS test script.
- No server code (Edge Functions) is needed.
