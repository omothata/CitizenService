import { corsHeaders, jsonResponse, preflight, readJson } from "../_shared/http.ts";
import { createClaimCode, createPublicReference, encryptContactEmail, sha256Hex } from "../_shared/credentials.ts";
import { requiredSecret, serviceClient } from "../_shared/supabase.ts";

const CATEGORY_KEYS = new Set([
  "road_issues",
  "streetlight_electrical_faults",
  "water_sanitation_problems",
  "waste_management",
  "public_facility_maintenance",
  "environmental_hazards",
  "other",
]);

function validString(value: unknown, min: number, max: number): value is string {
  return typeof value === "string" && value.trim().length >= min && value.trim().length <= max;
}

function validEmail(value: unknown): value is string {
  return typeof value === "string" && value.length <= 320 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
}

function validRfc3339(value: unknown): value is string {
  return typeof value === "string"
    && /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/.test(value)
    && Number.isFinite(Date.parse(value));
}

Deno.serve(async (request) => {
  const early = preflight(request);
  if (early) return early;

  const body = await readJson(request);
  if (!body) return jsonResponse({ error: "invalid_json" }, 400);

  const category = body.category;
  const description = body.description;
  const observedAt = body.observed_at;
  const latitude = body.latitude;
  const longitude = body.longitude;
  const locationText = body.location_text;
  const contactEmail = body.contact_email;

  if (typeof category !== "string" || !CATEGORY_KEYS.has(category)) {
    return jsonResponse({ error: "unsupported_category" }, 400);
  }
  if (!validString(description, 10, 5000)) {
    return jsonResponse({ error: "invalid_description" }, 400);
  }
  if (!validRfc3339(observedAt)) {
    return jsonResponse({ error: "invalid_observed_at" }, 400);
  }
  if (typeof latitude !== "number" || !Number.isFinite(latitude) || latitude < -90 || latitude > 90
    || typeof longitude !== "number" || !Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
    return jsonResponse({ error: "invalid_coordinates" }, 400);
  }
  if (locationText !== undefined && locationText !== null && !validString(locationText, 1, 500)) {
    return jsonResponse({ error: "invalid_location_text" }, 400);
  }
  if (contactEmail !== undefined && contactEmail !== null && contactEmail !== "" && !validEmail(contactEmail)) {
    return jsonResponse({ error: "invalid_contact_email" }, 400);
  }

  const publicReference = createPublicReference();
  const claimCode = createClaimCode();
  const claimCodeHash = await sha256Hex(claimCode);

  let encryptedEmail: { ciphertext: string; iv: string } | null = null;
  if (typeof contactEmail === "string" && contactEmail.length > 0) {
    try {
      encryptedEmail = await encryptContactEmail(
        contactEmail.trim(),
        requiredSecret("CONTACT_EMAIL_ENCRYPTION_KEY"),
      );
    } catch {
      return jsonResponse({ error: "service_unavailable" }, 503);
    }
  }

  try {
    const client = serviceClient();
    const { data, error } = await client.rpc("create_report_record", {
      p_public_reference: publicReference,
      p_claim_code_hash: claimCodeHash,
      p_category_key: category,
      p_description: description.trim(),
      p_observed_at: observedAt,
      p_longitude: longitude,
      p_latitude: latitude,
      p_location_text: typeof locationText === "string" ? locationText.trim() : null,
      p_contact_email_ciphertext: encryptedEmail?.ciphertext ?? null,
      p_contact_email_iv: encryptedEmail?.iv ?? null,
    });

    if (error) {
      if (error.message.includes("coverage_unverified")) {
        return jsonResponse({ error: "coverage_unverified" }, 422);
      }
      if (error.message.includes("unsupported_category")) {
        return jsonResponse({ error: "unsupported_category" }, 400);
      }
      if (error.message.includes("invalid_coordinates")) {
        return jsonResponse({ error: "invalid_coordinates" }, 400);
      }
      return jsonResponse({ error: "service_unavailable" }, 503);
    }

    const report = Array.isArray(data) ? data[0] : data;
    if (!report) return jsonResponse({ error: "service_unavailable" }, 503);

    return new Response(JSON.stringify({
      reference: report.public_reference,
      claim_code: claimCode,
      status: report.status,
      submitted_at: report.submitted_at,
      municipality: report.municipality_name,
      municipality_code: report.municipality_code,
      ward: report.ward_code,
    }), {
      status: 201,
      headers: {
        ...corsHeaders,
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": "no-store",
      },
    });
  } catch {
    return jsonResponse({ error: "service_unavailable" }, 503);
  }
});

