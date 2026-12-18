# Admin Project Decisions and Open Questions

This handoff is for the separate administrator project. The resident website and admin website are separate applications. They do not call or depend on one another; each uses authorized database/API access for its own needs. Do not add admin login, signup, dashboard, or site-to-site integration to the resident website.

## Decisions already made

### Access and roles

- Staff manage reports through the separate admin website, which requires authenticated login.
- Enforce authorization and role checks on the server for every protected operation.
- Use two roles: municipality administrator scoped to one or more municipalities, and platform administrator with cross-municipality access.
- The same roles govern photo review. Municipality administrators review only within their scope; platform administrators may review across municipalities. No separate photo-review role is needed.
- Do not expose resident email addresses in admin or caseworker report views.

### Report workflow

- Use the shared statuses: `received → under_review → assigned → in_progress → completion_review → closed`.
- Resident-facing labels are Received, Under review, Assigned, Work underway, Work reported complete, and Closed.
- Keep an append-only audit history while a report is active, recording status and assignment changes, actor, timestamp, and relevant notes/metadata.
- Residents have three months from Work reported complete to dispute incomplete work. A dispute sends the report for staff review; authorized staff decide whether to reopen it. If no dispute is received in three months, close the report.
- At closure, delete report records and photos. Delete optional email at closure or six months after submission, whichever comes first. Retain only de-identified audit history without links to the report, actor identities, notes, location, contact data, or attachment references.
- Cancel queued status notifications at closure. Email delivery retries independently and must not block report creation or status changes.
- Keep response and resolution targets unset until verified for a municipality.

### Triage and municipality configuration

- Do not enable a municipality until its identity, active state, municipality and ward boundaries, supported categories, and category destinations are configured and verified.
- Every accepted category needs a verified department mapping or a designated manual triage queue with an operational owner.
- Do not accept reports for unverified municipality/ward coverage. Explain the coverage issue and create no ticket.
- Do not enable automatic routing or service targets until local details are verified.
- Staff can correct category, location, urgency, and assignment; record changes in the audit history.

### Photos and evidence

- Keep submitted photos private and unavailable to casework staff until approved by an authorized reviewer.
- Review photos for private or sensitive information. Reject and immediately delete photos that expose it; no separate redaction workflow is required for the pilot.
- Approved photos may be made available to casework staff through authorized, short-lived access. Photos never appear on the public map and are deleted when the report closes.
- Authorized staff may attach completion evidence, subject to the same privacy and access controls.

### Notifications and external services

- Use optional email only for system-sent status updates. Email is not visible to administrators or caseworkers.
- Brevo is the selected transactional email provider for initial use. Keep its API key server-side, enforce the 300-email daily quota, configure one-month log retention, and disable email previews.
- Review provider/data handling before production; Brevo processes and stores email data in the EU.

### Planned technical direction

- Use Supabase Auth, PostgreSQL/PostGIS, and private Storage, with ASP.NET Core on .NET/C# as the planned application API.
- Existing Supabase Edge Functions for report creation and claim-code tracking remain until their endpoints are migrated.
- The first release starts on Supabase's free plan for development and a limited pilot. Reassess backups, storage limits, inactivity pausing, and data location before production.
- Claim codes are high entropy, shown only at creation, stored as a verifier/hash, rate-limited, and excluded from logs and URLs. Tracking requires both reference and claim code.

## Admin decisions still needed

- What administrator sign-in and account lifecycle process will the admin project use (invitation, provisioning, recovery, and account removal)?
- What municipality scopes can a municipality administrator hold, and who approves scope changes?
- What exact admin screens, filters, queues, and dashboard summaries are needed for the first release?
- Which fields can each role edit, and which status transitions require a reason or additional approval?
- How should the admin site present three-month dispute deadlines, overdue disputes, and reopening decisions?
- What assignment model is needed (departments, teams, individual caseworkers, queue ownership, and reassignment)?
- How are staff completion notes and evidence handled, including which roles may add or view them?
- What audit-log access and export capabilities are needed, given the de-identification requirement at closure?
- What operational process will maintain municipality/category configuration and approve changes?
- What file types, size limits, and malware/content checks will apply to photos and completion evidence?
- What notification templates, language requirements, delivery monitoring, and retry limits are needed?
- What production hosting, backup, recovery, data residency, and operational support plan will replace or supplement the pilot setup?

## Integration boundary

The admin project reads and writes the shared database through its authorized backend/API. The resident project independently accesses only resident-safe functions and data. Neither website should call the other website or rely on its frontend for authorization or data exchange.
