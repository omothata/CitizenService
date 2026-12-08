-- Phase 3 foundation for resident report creation and claim-code tracking.
-- Reports are accepted only when a point is covered by imported, active MDB
-- municipality and ward boundaries. No boundary dataset is bundled here.

create schema if not exists extensions;
create extension if not exists postgis with schema extensions;

create table if not exists public.municipalities (
  id uuid primary key default gen_random_uuid(),
  official_code text not null unique,
  name text not null,
  province text not null,
  active boolean not null default false,
  boundary_source text not null,
  boundary_version text not null,
  geom extensions.geometry(MultiPolygon, 4326) not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint municipalities_geom_valid check (extensions.st_isvalid(geom))
);

create table if not exists public.wards (
  id uuid primary key default gen_random_uuid(),
  municipality_id uuid not null references public.municipalities(id) on delete restrict,
  official_code text not null,
  name text,
  boundary_source text not null,
  boundary_version text not null,
  geom extensions.geometry(MultiPolygon, 4326) not null,
  created_at timestamptz not null default now(),
  constraint wards_municipality_code_unique unique (municipality_id, official_code),
  constraint wards_geom_valid check (extensions.st_isvalid(geom))
);

create index if not exists municipalities_geom_gix
  on public.municipalities using gist (geom);
create index if not exists wards_geom_gix
  on public.wards using gist (geom);
create index if not exists wards_municipality_idx
  on public.wards (municipality_id);

create table if not exists public.service_categories (
  key text primary key,
  label text not null,
  enabled boolean not null default true
);

insert into public.service_categories (key, label) values
  ('road_issues', 'Road Issues'),
  ('streetlight_electrical_faults', 'Streetlight & Electrical Faults'),
  ('water_sanitation_problems', 'Water & Sanitation Problems'),
  ('waste_management', 'Waste Management'),
  ('public_facility_maintenance', 'Public Facility Maintenance'),
  ('environmental_hazards', 'Environmental Hazards'),
  ('other', 'Other')
on conflict (key) do update set label = excluded.label;

create table if not exists public.tickets (
  id uuid primary key default gen_random_uuid(),
  public_reference text not null unique,
  claim_code_hash text not null,
  category_key text not null references public.service_categories(key),
  description text not null,
  observed_at timestamptz not null,
  submitted_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  status text not null default 'received'
    check (status in ('received', 'under_review', 'assigned', 'in_progress', 'completion_review', 'closed')),
  urgency text,
  location extensions.geography(Point, 4326) not null,
  location_text text,
  municipality_id uuid not null references public.municipalities(id) on delete restrict,
  ward_id uuid not null references public.wards(id) on delete restrict,
  resolution_method text not null default 'boundary_contains',
  resolution_source text not null,
  resolution_confidence numeric(4, 3),
  contact_email_ciphertext text,
  contact_email_iv text,
  assigned_team text,
  routing_required boolean not null default true,
  constraint tickets_contact_email_pair check (
    (contact_email_ciphertext is null and contact_email_iv is null)
    or (contact_email_ciphertext is not null and contact_email_iv is not null)
  ),
  constraint tickets_resolution_confidence check (
    resolution_confidence is null or (resolution_confidence >= 0 and resolution_confidence <= 1)
  )
);

create index if not exists tickets_status_submitted_idx
  on public.tickets (status, submitted_at desc);
create index if not exists tickets_municipality_status_idx
  on public.tickets (municipality_id, status, submitted_at desc);
create index if not exists tickets_ward_status_idx
  on public.tickets (ward_id, status);
create index if not exists tickets_location_gix
  on public.tickets using gist (location);

create table if not exists public.ticket_events (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.tickets(id) on delete cascade,
  event_type text not null,
  old_status text,
  new_status text,
  actor_id uuid,
  actor_role text not null,
  occurred_at timestamptz not null default now(),
  note text,
  metadata jsonb not null default '{}'::jsonb
);

create index if not exists ticket_events_ticket_time_idx
  on public.ticket_events (ticket_id, occurred_at);

create table if not exists public.administrator_roles (
  id uuid primary key default gen_random_uuid(),
  identity_subject uuid not null,
  role text not null check (role in ('municipality_admin', 'platform_admin')),
  municipality_id uuid references public.municipalities(id) on delete restrict,
  created_at timestamptz not null default now(),
  constraint administrator_roles_scope_check check (
    (role = 'municipality_admin' and municipality_id is not null)
    or (role = 'platform_admin' and municipality_id is null)
  )
);

create unique index if not exists administrator_roles_scope_unique
  on public.administrator_roles (identity_subject, role, coalesce(municipality_id, '00000000-0000-0000-0000-000000000000'::uuid));
create index if not exists administrator_roles_subject_idx
  on public.administrator_roles (identity_subject);

create table if not exists public.attachments (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.tickets(id) on delete cascade,
  storage_path text not null unique,
  media_type text not null,
  size_bytes bigint,
  upload_time timestamptz not null default now(),
  uploader_type text not null check (uploader_type in ('resident', 'administrator')),
  moderation_state text not null default 'pending_review'
    check (moderation_state in ('upload_pending', 'pending_review', 'approved', 'rejected')),
  reviewed_by uuid,
  reviewed_at timestamptz,
  review_note text
);

create index if not exists attachments_ticket_state_idx
  on public.attachments (ticket_id, moderation_state);

create table if not exists public.notification_jobs (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.tickets(id) on delete cascade,
  event_id uuid not null references public.ticket_events(id) on delete cascade,
  state text not null default 'queued'
    check (state in ('queued', 'sending', 'sent', 'failed', 'cancelled')),
  attempts integer not null default 0 check (attempts >= 0),
  next_attempt_at timestamptz not null default now(),
  last_error_code text,
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (event_id)
);

create index if not exists notification_jobs_due_idx
  on public.notification_jobs (next_attempt_at)
  where state in ('queued', 'failed');

-- Detached event history intentionally has no ticket ID, resident reference,
-- actor identity, free-text note, location, or attachment key.
create table if not exists public.retained_audit_events (
  id uuid primary key default gen_random_uuid(),
  audit_stream_id uuid not null,
  event_type text not null,
  old_status text,
  new_status text,
  occurred_at timestamptz not null,
  actor_role text not null
);

create or replace function public.resolve_report_area(p_longitude double precision, p_latitude double precision)
returns table (
  municipality_id uuid,
  municipality_code text,
  municipality_name text,
  ward_id uuid,
  ward_code text,
  ward_name text,
  municipality_boundary_source text,
  municipality_boundary_version text,
  ward_boundary_source text,
  ward_boundary_version text
)
language sql
stable
security definer
set search_path = ''
as $$
  with candidate_point as (
    select extensions.st_setsrid(extensions.st_makepoint(p_longitude, p_latitude), 4326) as geom
  )
  select m.id, m.official_code, m.name, w.id, w.official_code, w.name,
         m.boundary_source, m.boundary_version, w.boundary_source, w.boundary_version
  from public.municipalities m
  join public.wards w on w.municipality_id = m.id
  cross join candidate_point p
  where m.active
    and extensions.st_covers(m.geom, p.geom)
    and extensions.st_covers(w.geom, p.geom)
  order by extensions.st_area(m.geom::extensions.geography) asc
  limit 1;
$$;

create or replace function public.create_report_record(
  p_public_reference text,
  p_claim_code_hash text,
  p_category_key text,
  p_description text,
  p_observed_at timestamptz,
  p_longitude double precision,
  p_latitude double precision,
  p_location_text text,
  p_contact_email_ciphertext text,
  p_contact_email_iv text
)
returns table (
  ticket_id uuid,
  public_reference text,
  status text,
  submitted_at timestamptz,
  municipality_code text,
  municipality_name text,
  ward_code text,
  ward_name text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_area record;
  v_ticket_id uuid;
  v_submitted_at timestamptz := now();
begin
  if p_longitude < -180 or p_longitude > 180 or p_latitude < -90 or p_latitude > 90 then
    raise exception using errcode = '22023', message = 'invalid_coordinates';
  end if;

  if not exists (
    select 1 from public.service_categories c
    where c.key = p_category_key and c.enabled
  ) then
    raise exception using errcode = '22023', message = 'unsupported_category';
  end if;

  select * into v_area
  from public.resolve_report_area(p_longitude, p_latitude);

  if v_area.municipality_id is null or v_area.ward_id is null then
    raise exception using errcode = 'P0001', message = 'coverage_unverified';
  end if;

  insert into public.tickets (
    public_reference, claim_code_hash, category_key, description, observed_at,
    submitted_at, updated_at, status, location, location_text, municipality_id,
    ward_id, resolution_method, resolution_source, resolution_confidence,
    contact_email_ciphertext, contact_email_iv, routing_required
  ) values (
    p_public_reference, p_claim_code_hash, p_category_key, p_description, p_observed_at,
    v_submitted_at, v_submitted_at, 'received',
    extensions.st_setsrid(extensions.st_makepoint(p_longitude, p_latitude), 4326)::extensions.geography,
    nullif(trim(p_location_text), ''), v_area.municipality_id, v_area.ward_id,
    'boundary_contains',
    v_area.municipality_boundary_source || ':' || v_area.municipality_boundary_version
      || ';' || v_area.ward_boundary_source || ':' || v_area.ward_boundary_version,
    1.0,
    p_contact_email_ciphertext, p_contact_email_iv, true
  ) returning id into v_ticket_id;

  insert into public.ticket_events (
    ticket_id, event_type, new_status, actor_role, occurred_at
  ) values (
    v_ticket_id, 'report_created', 'received', 'resident', v_submitted_at
  );

  return query select v_ticket_id, p_public_reference, 'received', v_submitted_at,
      v_area.municipality_code, v_area.municipality_name, v_area.ward_code, v_area.ward_name;
end;
$$;

create or replace function public.track_report(p_public_reference text, p_claim_code_hash text)
returns table (
  public_reference text,
  category_key text,
  category_label text,
  description text,
  observed_at timestamptz,
  submitted_at timestamptz,
  status text,
  updated_at timestamptz,
  location_longitude double precision,
  location_latitude double precision,
  location_text text,
  municipality_name text,
  ward_code text
)
language sql
stable
security definer
set search_path = ''
as $$
  select t.public_reference, t.category_key, c.label, t.description,
         t.observed_at, t.submitted_at, t.status, t.updated_at,
         extensions.st_x(t.location::extensions.geometry),
         extensions.st_y(t.location::extensions.geometry),
         t.location_text, m.name, w.official_code
  from public.tickets t
  join public.service_categories c on c.key = t.category_key
  join public.municipalities m on m.id = t.municipality_id
  join public.wards w on w.id = t.ward_id
  where t.public_reference = p_public_reference
    and t.claim_code_hash = p_claim_code_hash
    and t.status <> 'closed'
  limit 1;
$$;

-- Keep all application tables private. Edge Functions use the service role
-- after validating claims and municipality scopes; browsers use only the anon key.
do $$
declare
  v_table text;
begin
  foreach v_table in array array[
    'municipalities', 'wards', 'service_categories', 'tickets', 'ticket_events',
    'administrator_roles', 'attachments', 'notification_jobs', 'retained_audit_events'
  ] loop
    execute format('alter table public.%I enable row level security', v_table);
    execute format('revoke all on table public.%I from anon, authenticated', v_table);
    execute format('grant all on table public.%I to service_role', v_table);
  end loop;
end;
$$;

revoke all on function public.resolve_report_area(double precision, double precision) from public, anon, authenticated;
revoke all on function public.create_report_record(text, text, text, text, timestamptz, double precision, double precision, text, text, text) from public, anon, authenticated;
revoke all on function public.track_report(text, text) from public, anon, authenticated;
grant execute on function public.resolve_report_area(double precision, double precision) to service_role;
grant execute on function public.create_report_record(text, text, text, text, timestamptz, double precision, double precision, text, text, text) to service_role;
grant execute on function public.track_report(text, text) to service_role;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('report-photos', 'report-photos', false, 10485760, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- No direct storage.objects policies are granted to anon/authenticated users.
-- Edge Functions issue short-lived signed upload/download access after checks.

