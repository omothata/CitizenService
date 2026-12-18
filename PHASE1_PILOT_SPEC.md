# Phase 1: Pilot Scope and Rules

**Status:** Working draft. Generic national workflow and initial access model agreed; local operating rules still need confirmation and configuration.

This document captures the Phase 1 decisions needed before designing the live backend workflow. The platform should support reports across South African municipalities using a common baseline workflow, with local departments, service targets, contacts, and escalation rules configured where verified. The generic workflow must not imply that every municipality follows identical operational steps or service standards.

## 1. Pilot area

- **Platform scope:** All South African municipalities.
- **Resident workflow:** Report intake, reference issuance, secure tracking, resident-facing progress, and a clear completion/closure explanation. Admin workflow decisions are maintained separately in `ADMIN_DECISIONS.md` for transfer to the admin project.
- **Minimum municipality data:** Municipality identity and active/inactive state; verified municipality and ward boundaries with source, dataset version, and import date; supported categories; and verified category destinations.
- **Unconfigured or unsupported location:** If the municipality or ward cannot be verified, clearly explain that coverage is unavailable and do not create the report. Never silently assign a report to the wrong authority.
- **Missing category setup:** Do not accept a category unless its local destination is configured and verified.
- **Ward lookup:** Resolve from a confirmed coordinate and suitable boundary data; allow correction of a bad pin or lookup.
- **Routing owner:** Configure a verified responsible service team. Do not assume a ward councillor is the operational owner for service dispatch.
- **Unverified local rules:** Leave automatic routing and service targets unset until the relevant local information is verified.

## 2. Initial incident categories

The current report form presents these categories:

- Road issues
- Streetlight and electrical faults
- Water and sanitation problems
- Waste management
- Public facility maintenance
- Environmental hazards
- Other

**Data cleanup:** category values now match the displayed labels. Before backend integration, replace display-text values with stable category identifiers and map those identifiers to locally configured departments where verified.

**Generic baseline:** support the listed categories consistently. Municipal configurations may disable categories they cannot receive or map them to a defined manual triage queue. Keep “Other” only with a safe general triage destination.

## 3. Draft ticket lifecycle

### Resident-facing statuses

1. **Received** — report saved; reference issued.
2. **Under review** — report is being checked and routed.
3. **Assigned** — a responsible team or department has accepted it.
4. **Work underway** — work has started or is scheduled, with wording clarified for residents.
5. **Work reported complete** — completion evidence or staff confirmation is available; resident may raise an issue during the review window.
6. **Closed** — closure is final under the confirmed process.

These are proposed plain-language baseline labels. Local operational steps can map to the common resident-facing statuses while internal status history retains the municipality's own terms and detail.

## 4. Routing, urgency, and service targets

- **Department routing map:** Local configuration; verify for each municipality/category combination before enabling automatic routing.
- **Urgency rules:** Define generic observable prompts for immediate hazards and manual triage overrides; allow local adjustments.
- **Response and resolution targets:** Configurable per municipality/category/urgency, populated only from published service standards or written operational confirmation.
- **Clock rules:** Configurable, including business days, public holidays, paused states, and clock start events.
- **Escalation owner and channel:** Configurable and verified locally. Do not assume councillor or ombudsman is the operational escalation route.

Do not display example values such as “24 hours” or “7 days” as commitments without local confirmation. If no verified target exists, show a neutral status and explain that no service target is configured.

## 5. Identity, access, and privacy

### Proposed generic default

- Keep report submission available without requiring an account.
- Issue a reference plus a secure tracking/claim method so the submitter can retrieve their report later.
- Email is optional for every report category; reports may be submitted anonymously.
- Issue a reference and secure claim code so residents can track reports without creating an account. The claim code is shown only at submission and is required with the reference for tracking.
- Residents do not need an account. The resident website has no sign-up or staff login controls.
- Public views do not expose contact details, precise coordinates, or photos.

### Decisions to configure or confirm locally

- How long reports, contact details, and uploaded evidence are retained.
- Whether public summaries/maps are in the pilot and what location precision is safe.

## 6. Resident tracking and privacy

- Residents track reports using the public reference and secure claim code; the claim code is shown only at submission.
- Status and completion information shown to residents is retrieved from the shared database through resident-safe access. The resident website does not connect to or depend on the separate admin website.
- Residents may dispute a report marked **Work reported complete** within three months. The admin-side handling of disputes and closure is specified in `ADMIN_DECISIONS.md`.
- Delete report data and photos when a report closes, retaining only de-identified audit history. Delete optional email at closure or six months after submission, whichever comes first.

## 7. Current project observations

- The frontend is a static site; `backend/README.md` says no backend implementation exists yet.
- The report form currently asks for location text, date/time, incident category, and description; optional email is labeled **Email for status updates (optional)**.
- The location search/map is a separate page section and is not currently tied to the report form's submitted location.
- Category labels and submitted values now match. Replace display-text values with stable identifiers before backend integration.
- The visible sign-in/register controls are frontend markup only; remove them from the resident website. The resident website uses its own authorized database/API access and has no site-to-site connection to the admin project.

## 8. Local configuration still required

The generic resident-facing Phase 1 rules are agreed. Before enabling a municipality, configure and verify its boundary and ward datasets, accepted categories and their local destinations, and any local contact or status mappings. Keep automatic routing and service targets unset until verified. Admin operating decisions are listed separately in `ADMIN_DECISIONS.md`.

The initial release includes a privacy-filtered public map of open reports grouped by ward. Public locations are generalized to ward level; precise coordinates, contact details, and photos are not exposed. The MDB Spatial Knowledge Hub is the selected boundary source.

### Boundary data maintenance

- Check the MDB Spatial Knowledge Hub for new final boundary datasets quarterly and record the check date.
- Import a new dataset into staging. Record its version/date and attribution, then validate geometry and municipality-to-ward relationships before activation.
- Keep the current verified dataset active until its replacement passes validation.
- Review reported boundary errors against the source; do not make unsupported local geometry edits.
- If coverage for an affected area cannot be verified, pause report acceptance there until the issue is resolved.
- Keep automatic routing and service targets disabled until the relevant local details are verified.

## Exit criteria

Phase 1 is ready to close when the generic workflow, national coverage behavior, supported baseline categories, local configuration model, access model, and privacy/retention defaults are recorded. Target times and municipal routing must remain unset until supported by a verified local source or decision owner.
