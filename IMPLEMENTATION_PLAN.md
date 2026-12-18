# Citizen Service Implementation Plan

This roadmap turns the agreed service-reporting workflow into staged, reviewable work. It starts from the current static frontend and backend placeholder and targets all South African municipalities through a generic baseline workflow plus verified local configuration. Do not publish operational SLA promises or automatically route reports until local processes and contacts have been confirmed.

## Phase 1: Define the pilot and rules

1. **Define the national generic workflow.** Specify the baseline categories, resident-facing lifecycle, urgency handling, and fallback/manual triage path that work when municipal details are not configured.
2. **Define municipality configuration.** Specify fields for boundaries, wards, enabled categories, departments, contacts, business-hour rules, targets, escalation channels, and local status mapping. Record that each value needs a trusted source and owner.
3. **Define resident and administrator permissions.** Decide whether residents submit anonymously or sign in, what a resident can access about their own reports, what administrators can view and edit, and what information may appear publicly.
4. **Define target-time behavior.** For each configurable category and urgency, specify response and resolution targets, clock rules, and overdue behavior. Leave targets unset when no verified local standard is available.
5. **Define privacy and retention rules.** Specify handling for contact information, precise coordinates, uploaded photos, public map display, retention, and deletion requests.

**Deliverable:** a generic workflow specification and municipality configuration schema covering categories, lifecycle, routing, target times, roles, and privacy. See [`PHASE1_PILOT_SPEC.md`](PHASE1_PILOT_SPEC.md).

## Phase 2: Design the system and data

6. **Choose backend, database, hosting, and file storage.** Decide where the API, persistent ticket records, authentication, and evidence uploads will run.
7. **Design the ticket record.** Include a unique reference, category, description, coordinates, municipality and ward (when available), timestamps, status history, urgency, assignment, contact/claim method, evidence references, and audit metadata.
8. **Design the API and authorization checks.** Define report creation, resident tracking, administrator search and updates, evidence upload, and public summary endpoints. Enforce role and record-level access on the server for every protected operation.
9. **Plan reliable submission and notifications.** Define validation, duplicate submission handling, confirmation with reference/claim details, and optional email/SMS notification delivery and failure handling.

**Deliverable:** reviewed architecture and data/API design before wiring the frontend to live services.

## Phase 3: Build the report and administration workflow

10. **Implement report submission.** Save reports persistently, validate required information, generate a reference number, and show a clear confirmation. If anonymous reporting remains available, provide a secure claim code or tracking method so reports do not become inaccessible to their submitters.
11. **Implement administrator authentication and roles.** Create an administrator-only sign-in and protect dashboard APIs and data on the backend. Do not use a hidden button or client-side checks as access control.
12. **Build the triage dashboard.** Let authorized administrators search and filter reports, review details, correct category and urgency, assign a department, update status, and record a reason and timestamp for each change.
13. **Add resident status tracking.** Let a resident securely access only their own report, using the chosen account or claim-code approach. Explain each status and show the reference number and latest update.

**Milestone:** reports can be submitted, retrieved by authorized users, and moved through an auditable lifecycle.

## Phase 4: Add location, targets, and closure review

14. **Add location confirmation and boundary lookup.** Store map coordinates, resolve the municipality and ward from a suitable boundary data source, show the detected area for resident confirmation, and allow pin correction. Handle locations outside supported areas and lookup failures.
15. **Add configurable target dates and overdue flags.** Calculate target response and resolution dates from the confirmed rules. Show target timing and overdue state to authorized staff, and show residents a clear explanation without presenting estimates as guarantees.
16. **Add completion evidence and dispute handling.** Allow authorized staff to mark work reported complete and attach evidence. Notify the resident, provide a defined review/dispute window, and specify the fallback when the resident does not respond. Support reopening or review of disputed closures.

**Milestone:** location-based assignment and lifecycle timing work according to verified local configuration, with safe behavior when configuration is missing.

## Phase 5: Add community features and insights

17. **Suggest possible duplicates.** Before creating a report, compare nearby open reports of the same category and offer a “Me too” option. Let users continue with a separate report when it describes a distinct issue.
18. **Build a privacy-filtered public dashboard.** Show only approved status summaries and appropriately generalized locations. Exclude contact details and unreviewed or sensitive evidence; provide useful filters and accessible status descriptions.
19. **Add escalation summaries.** For overdue reports, prepare a summary with the reference, location at an approved precision, timeline, status, and approved evidence. Make it available through the agreed escalation process; do not automatically contact officials until that process is approved.
20. **Add hotspot analytics.** Aggregate recurring issues by area, street segment, or infrastructure asset where data supports it. Keep recommendations advisory and avoid exposing individual residents.
21. **Add AI assistance only after core workflow is reliable.** Use AI to suggest category, urgency, or duplicate matches. Keep human review and correction available, and define behavior for high-risk hazards and low-confidence suggestions.

## Phase 6: Pilot and expand

22. **Review the end-to-end experience with pilot users.** Walk through report creation, location correction, status updates, closure dispute, overdue handling, and access boundaries using representative scenarios.
23. **Fix workflow and accessibility issues.** Confirm mobile usability, keyboard interaction, readable contrast, understandable status messages, and safe handling of failures and invalid input.
24. **Run a limited pilot and monitor it.** Track routing accuracy, duplicate suggestions, time to triage, target performance, notification delivery, and resident confusion. Collect feedback from staff and residents.
25. **Revise and expand deliberately.** Validate the generic workflow with representative municipal users, then enable local routing and targets only for municipalities whose boundaries, standards, and operational owners are known.

## Suggested delivery order

Start with Phases 1–3: a generic workflow, explicit municipality configuration, reliable report storage, protected administrator access, and status tracking. Add geographic routing and target dates only where local configuration is verified. Public maps, escalations, analytics, and AI depend on accurate records and agreed operating rules, so they come later.
