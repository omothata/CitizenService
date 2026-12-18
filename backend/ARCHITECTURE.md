# Citizen Service Backend Design

**Status:** Phase 2 design with an initial report backend implemented as Supabase Edge Functions. ASP.NET Core on .NET, written in C#, is the planned API backend; migration and live service deployment are not yet confirmed.

## Product assumptions

- Use one shared report workflow, status vocabulary, and status transition policy across municipalities.
- Tell residents at submission if their report is unsupported or outside supported municipal coverage; do not create a ticket for an ineligible submission.
- Support municipality and ward boundaries through one common geospatial data model.
- Use the Municipal Demarcation Board (MDB) Spatial Knowledge Hub as the authoritative source for municipal and ward boundaries; import the latest final datasets available at implementation time and retain source, version/date, and required attribution metadata.
- Keep report submission available without an account. An email address is optional and used only by the system to send status updates by email; administrators and caseworkers cannot view it. Delete the email address when the report closes or six months after submission, whichever comes first. Delete report records, including descriptions and photos, when the report closes. A resident receives a public reference and a separate secure claim code to retrieve their report.
- The report form includes a map where residents can pin and confirm the incident location. A separate map shows all eligible open incidents using privacy-filtered data, grouped by ward with a count marker; selecting a ward shows its incidents. Remove an incident from the map when its report closes.
- Keep submitted photos private and unavailable to casework staff until an authorized reviewer approves them; never show photos on the public incidents map. Delete them when the report closes.
- Department/team assignment can vary by municipality even though the ticket workflow does not.
- Do not invent service-target values. Leave response and resolution targets unset in the first release; show them as unavailable until municipalities agree on values.

## Suggested architecture

**Hosting decision:** Use Supabase for PostgreSQL/PostGIS and private file storage, starting on its free plan for development and a limited pilot. Use an ASP.NET Core API written in C# on .NET for server-side application endpoints. The existing Supabase Edge Functions are the current report creation and tracking implementation and are planned to migrate to the .NET API.

```text
Browser (static frontend + Google Maps JavaScript API)
        |
        | HTTPS
        v
ASP.NET Core API (.NET / C#; report API, authorization, claim-code checks, email status notifications)
        |
        +---- Supabase Auth (administrator sign-in)
        +---- Supabase PostgreSQL + PostGIS (tickets, status history, boundaries)
        +---- Supabase Storage private buckets (report photos and completion evidence)
        +---- Notification job queue/worker (retry email delivery independently)
        +---- Brevo transactional email API (Free plan for initial use; API key stored as a server secret; configure one-month log retention and disable email previews)

Keep browser-facing map credentials separate from server secrets. Restrict the map key by website referrer and enabled APIs before production. The ASP.NET Core API will own authorization, claim-code checks, municipal lookup, and all writes; database access policies must also prevent unauthorized access. Until migration, the existing Edge Functions perform report creation and tracking. The free plan has limited storage, no automatic database backups, can pause inactive projects, and has no South African region. Reassess the plan, backups, and data location before a production launch.

## Shared status model

| Status key | Resident label | Meaning |
| --- | --- | --- |
| `received` | Received | Ticket saved and reference issued. |
| `under_review` | Under review | Intake validation and triage are underway. |
| `assigned` | Assigned | A responsible service team has accepted the report. |
| `in_progress` | Work underway | Work has started or is scheduled. |
| `completion_review` | Work reported complete | Staff recorded completion for municipal review; closure does not require a resident response. |
| `closed` | Closed | Municipality closes the report after its own completion review; resident response is not required. |

Suggested transition path:

```text
received -> under_review -> assigned -> in_progress -> completion_review -> closed
```

Every transition is recorded as an append-only event while the report is active, with actor, timestamp, prior/new status, and optional note. Status changes enqueue an email notification when an email address is available; delivery retries independently and never block report creation or status updates. The queue stores a report/event reference, not a duplicate email address. Cancel pending notifications when the report closes. The address is never included in administrator responses or audit events. At closure, retain a de-identified audit history containing only event type, status changes, timestamp, and actor role; remove ticket links, actor identities, notes, location, contact data, and attachment references. Routing exceptions and completion disputes are handled as internal staff workflow and audit events, not as resident-facing statuses. Administrators may correct category, location, urgency, or assignment; those changes are also audited. Closure does not depend on a resident response.

## Core data model

### `municipalities`

- Internal ID, official municipality code, display name, province, active flag.
- Boundary dataset/source and version metadata.
- Geometry stored in a geospatial column with the agreed South African coordinate reference handling.

### `wards`

- Internal ID, municipality ID, official ward code/name, boundary source/version, polygon geometry.
- Ward geometry belongs to exactly one municipality in the dataset version.

### `service_categories`

Stable keys separate from editable display labels:

- `road_issues` — Road Issues
- `streetlight_electrical_faults` — Streetlight & Electrical Faults
- `water_sanitation_problems` — Water & Sanitation Problems
- `waste_management` — Waste Management
- `public_facility_maintenance` — Public Facility Maintenance
- `environmental_hazards` — Environmental Hazards
- `other` — Other

### `tickets`

- Internal UUID and non-sequential public reference.
- Category key, description, observed time, submitted time, current shared status, urgency.
- Point geometry and optional resident-entered location text.
- Resolved municipality and ward IDs, plus resolution method and confidence/source.
- Optional resident email address for system-sent status updates only; hidden from administrator and caseworker report views.
- Claim-code verifier/hash, never the raw claim code.
- Assigned municipal service team, if known; otherwise queue for manual routing.
- Optional response/resolution target timestamps when a target is configured.

### `ticket_events`

- While a report is active: ticket ID, event type, old/new status where applicable, actor, timestamp, note, and structured metadata. Append-only history for status, assignment, category/location correction, and closure dispute.
- At closure: remove links to the ticket and actor identities, notes, location, contact data, and attachment references. Retain a de-identified event stream under a non-reversible audit ID with only event type, status changes, timestamp, and actor role; do not retain a mapping back to the ticket.

### `attachments`

- Ticket ID, private object key, media type, size, upload time, uploader, moderation/redaction state. Photos remain pending review and unavailable to casework staff until approved by an authorized reviewer; delete rejected photo files immediately and record the review outcome in the audit history.
- File bytes remain in private object storage and are delivered through authorized, short-lived access URLs only after approval. Photos are never included in the public incidents map and are deleted when the report closes.

### `administrator_roles`

- Identity-provider subject, role, and optional municipality scope.
- Roles: municipality administrator (scoped) and platform administrator (cross-municipality). These existing roles also govern photo review: municipality administrators review photos only within their scope; platform administrators may review across municipalities. No separate photo reviewer role.

## API outline

### Public/resident endpoints

- `POST /api/reports` — validate and create a report; resolve its municipality/ward when possible; return reference and claim code once.
- `POST /api/reports/track` — accept reference plus claim code; return only that report's resident-safe details, status, and coordinates.
- `POST /api/reports/{reference}/attachments/upload-url` — optional photo upload; verify the claim code supplied in the request, create a private pending-review attachment record, and return a short-lived signed upload URL. The browser uploads directly to private storage; enforce file type and size limits.
- `GET /api/map/reports?bounds=...` — public map feed for all eligible open incidents, grouped by ward with a count marker; selecting a ward returns its open incidents with approved fields and ward-level generalized locations. Omit closed reports and remove their markers at closure. Keep separate from private resident tracking.

### Administrator endpoints

- `GET /api/admin/reports` — filtered queue, restricted to the administrator's scope.
- `GET /api/admin/reports/{id}` — incident details and permitted evidence; never include the resident email address.
- `PATCH /api/admin/reports/{id}` — validated status/category/assignment/urgency updates with an audit event.
- `POST /api/admin/reports/{id}/attachments` — upload completion evidence.
- `PATCH /api/admin/reports/{id}/attachments/{attachmentId}` — record approval or rejection by a scoped municipality administrator or platform administrator, with an audit event.
- `GET /api/admin/municipalities` and related configuration routes — role-protected boundary/configuration management.

Claim credentials should be high entropy, displayed only at creation, verified against a stored hash, rate-limited, and excluded from logs and URLs. Require the claim code in the upload URL request body or a protected header, never in the path or query string. Track responses should not be publicly cacheable. Admin endpoints require server-verified identity and role checks on every request.

## Map behavior

- Use the existing Google Maps map as the visual base, but center it on supported South African coverage instead of the current Australia fallback.
- Include a location map in the report form. Let the resident place and move a pin to mark where the incident occurred, with text search as a convenience and an explicit pin confirmation.
- After a resident tracks a report, place their ticket marker on the map and show its reference, category, status, and update time in an accessible detail panel/info window.
- Provide a separate map showing all eligible open incidents through a sanitized feed. Group incidents by ward and show a count marker; selecting a ward lists its open incidents with status/category only and ward-level generalized locations. Remove reports from the feed when they close. Never return contact data or claim credentials.
- Keep a synchronized list view so the workflow remains usable without map interaction and with assistive technology.
- The current page uses the legacy `google.maps.Marker`; use the current Advanced Markers or Data Layer approach when implementing. Google documentation: [Data Layer](https://developers.google.com/maps/documentation/javascript/datalayer), [Info Windows](https://developers.google.com/maps/documentation/javascript/infowindows), [API overview](https://developers.google.com/maps/documentation/javascript/overview).

## Security, privacy, and failure behavior

- Validate all report fields and coordinates on the server; never trust a client-supplied municipality/ward without checking its geometry.
- Apply rate limits and abuse controls to report creation and claim-code tracking.
- If email delivery fails, retry it independently without blocking report creation or status updates; residents can still check status with their reference and claim code. Cancel pending notifications at closure before deleting the email address.
- Keep public reference and claim code separate; the reference alone must not grant access.
- Use an optional email address only for system-sent status notifications; exclude it from administrator APIs, audit events, and application logs. Brevo receives the address and message for delivery and stores data in the EU. Configure its transactional logs for the minimum one-month retention and disable email previews; review this provider/data handling before production.
- Minimize contact data and restrict its access. Delete the email address when the report closes or six months after submission, whichever comes first; delete report records, including descriptions and photos, when the report closes.
- Do not expose precise incident locations or unreviewed evidence in public map results; represent public locations at ward level. Resident tracking may show the resident their own precise report location. Rejected photo files are deleted immediately; report records are deleted at closure, with only a de-identified audit history retained.
- If a municipality or ward boundary is unavailable, explain that coverage cannot be confirmed at submission and do not create a ticket until coverage can be verified.

## Decisions recorded for implementation

1. Use the shared status flow `received → under_review → assigned → in_progress → completion_review → closed`; unsupported or unverified coverage is explained at submission without creating a ticket. Closure does not require a resident response.
2. The first release includes an incident-location pin in the report form and a separate privacy-filtered map of all eligible open incidents, grouped into ward count markers; selecting a ward lists its incidents. Remove incidents on closure.
3. Use ASP.NET Core on .NET, written in C#, as the planned server-side API; use Supabase for Auth, PostgreSQL/PostGIS, and private Storage. The existing report Edge Functions remain in place until their endpoints are migrated. Start with the Supabase free plan for development and a limited pilot.
4. Use the MDB Spatial Knowledge Hub as the authoritative boundary source; import its latest final municipal and ward datasets and preserve version/date and attribution metadata.
5. Leave response and resolution targets unset for the first release; show them as unavailable until municipalities agree on values.
6. Email-only status notifications are selected; email addresses are optional, hidden from administrators and caseworkers, and deleted at report closure or six months after submission, whichever comes first. Use Brevo for transactional status emails on its free plan for initial use; keep its API key server-side, enforce the 300-email daily quota, configure one-month log retention, and disable email previews. Retry failed emails independently without blocking report workflow; cancel queued notifications at closure. Delete report records, including descriptions and photos, at closure. Submitted photos require review by an existing scoped municipality administrator or platform administrator before they are available to casework staff and are never shown on the public map. Delete rejected photo files immediately. Retain audit history after closure in de-identified form, without links back to the report or personal data.

With these decisions recorded, Phase 3 can implement report creation, admin access, triage, notifications, and claim-code tracking against this design.
