import { jsonResponse, preflight, readJson } from "../_shared/http.ts";
import { sha256Hex } from "../_shared/credentials.ts";
import { serviceClient } from "../_shared/supabase.ts";

function validReference(value: unknown): value is string {
  return typeof value === "string" && /^CS-[0-9A-HJKMNP-TV-Z]{16}$/.test(value);
}

function validClaimCode(value: unknown): value is string {
  return typeof value === "string" && /^[0-9a-f]{64}$/.test(value);
}

Deno.serve(async (request) => {
  const early = preflight(request);
  if (early) return early;

  const body = await readJson(request, 8_192);
  if (!body || !validReference(body.reference) || !validClaimCode(body.claim_code)) {
    return jsonResponse({ error: "report_not_found" }, 404);
  }

  try {
    const client = serviceClient();
    const { data, error } = await client.rpc("track_report", {
      p_public_reference: body.reference,
      p_claim_code_hash: await sha256Hex(body.claim_code),
    });

    if (error) return jsonResponse({ error: "service_unavailable" }, 503);
    const report = Array.isArray(data) ? data[0] : data;
    if (!report) return jsonResponse({ error: "report_not_found" }, 404);

    return jsonResponse({
      reference: report.public_reference,
      category: report.category_key,
      category_label: report.category_label,
      description: report.description,
      observed_at: report.observed_at,
      submitted_at: report.submitted_at,
      status: report.status,
      updated_at: report.updated_at,
      location: {
        latitude: report.location_latitude,
        longitude: report.location_longitude,
        text: report.location_text,
      },
      municipality: report.municipality_name,
      ward: report.ward_code,
    });
  } catch {
    return jsonResponse({ error: "service_unavailable" }, 503);
  }
});

