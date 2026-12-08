# Supabase backend

The Phase 3 foundation uses Supabase PostgreSQL/PostGIS and Edge Functions. Report creation and claim-code tracking are implemented in:

- `supabase/functions/report-create`
- `supabase/functions/report-track`
- `supabase/migrations/202612080001_phase3_core.sql`

## Configure a Supabase project

1. Create a Supabase project.
2. Apply the migration with the Supabase CLI. It installs PostGIS in the `extensions` schema:

   ```sh
   supabase link --project-ref YOUR_PROJECT_REF
   supabase db push
   ```

3. Set the `CONTACT_EMAIL_ENCRYPTION_KEY` secret to a randomly generated 32-byte key encoded as 64 hexadecimal characters. Keep a secure backup. Losing or rotating this key makes existing encrypted contact addresses unreadable.
4. Deploy the Edge Functions:

   ```sh
   supabase functions deploy report-create
   supabase functions deploy report-track
   ```

The functions use `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` from the Supabase Edge Function environment. Never place the service-role key or contact-encryption key in frontend code.

## Boundary data is required before accepting reports

No municipality or ward boundary records are bundled in this repository. Import the latest final MDB boundary datasets into `municipalities` and `wards`, normalized to valid MultiPolygon geometries in EPSG:4326, with source and version metadata. Keep municipalities inactive until the imported geometry and ward relationships are verified; then activate the supported coverage.

Until a coordinate is covered by both an active municipality and one of its wards, `report-create` returns `422 coverage_unverified` and creates no ticket. This fail-closed behavior is intentional.

## Resident API

Call the public functions with the project URL and anon key. The anon key is public; database access is still blocked by RLS. Do not send the service-role key to a browser.

Requests must include the project anon key in both the `apikey` header and `Authorization: Bearer` header. Do not enable a live pilot yet: this slice does not include public-endpoint rate limiting, and coverage remains empty until the MDB import is separately proposed and approved.

### Create a report

`POST /functions/v1/report-create`

Required JSON fields:

- `category`: stable category key from the migration.
- `description`: 10 to 5,000 characters.
- `observed_at`: RFC 3339 timestamp with an explicit timezone.
- `latitude`, `longitude`: numeric coordinates in WGS 84.

Optional fields:

- `location_text`: up to 500 characters.
- `contact_email`: email address. It is encrypted before storage and is not returned by the tracking endpoint.

A successful response returns the public reference and claim code once. The claim code is never stored in plaintext.

### Track a report

`POST /functions/v1/report-track`

Send `reference` and `claim_code` in the JSON body. Invalid credentials and closed/deleted reports return the same `404 report_not_found` response. The result is not publicly cacheable and excludes contact details.

## Current scope

This slice establishes private storage, geospatial schema, report creation, secure tracking, and the structures needed for administration, photo review, notifications, and closure retention. Administrator authentication and dashboard operations, photo upload/review endpoints, notification delivery, and boundary-data ingestion remain later Phase 3 work.

