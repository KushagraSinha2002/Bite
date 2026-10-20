import { createClient } from "npm:@supabase/supabase-js@2";

const dailyLimit = 50;
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-bite-install",
};

const instructions = `You identify foods and drinks in meal photos for a food diary used mostly in India.
Name each distinct item once. When a catalog name is close, set catalogName to that exact catalog name.
Use your own name when nothing is close. Count pieces of breads, idlis, dosas, eggs, slices and similar.
Estimate grams of edible food (not the plate or bowl). Give per-100 g calories, protein, carbohydrates and fat.
Say how sure you are about the name. Cuisine group must be indian, continental, salad or coffee.`;

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: cors });
  }
  if (request.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  const expected = Deno.env.get("BITE_PUBLISHABLE_KEY") ?? "";
  const apikey = request.headers.get("apikey") ?? "";
  if (!expected || apikey !== expected) {
    return json({ error: "unauthorized" }, 401);
  }

  const installID = request.headers.get("x-bite-install")?.trim() ?? "";
  if (!installID) {
    return json({ error: "missing_install" }, 400);
  }

  const geminiKey = Deno.env.get("GEMINI_API_KEY") ?? "";
  if (!geminiKey) {
    return json({ error: "misconfigured" }, 500);
  }

  let body: { image?: string; catalogNames?: string[] };
  try {
    body = await request.json();
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  const image = body.image ?? "";
  if (!image) {
    return json({ error: "missing_image" }, 400);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
  );
  const day = new Date().toISOString().slice(0, 10);
  const { data: row, error: readError } = await supabase
    .from("recognition_quota")
    .select("count")
    .eq("install_id", installID)
    .eq("day", day)
    .maybeSingle();
  if (readError) {
    console.error("quota read failed", readError);
    return json({ error: "quota_unavailable", detail: readError.message }, 502);
  }
  const used = row?.count ?? 0;
  if (used >= dailyLimit) {
    return json({ error: "daily_limit" }, 429);
  }

  const names = (body.catalogNames ?? []).slice(0, 200);
  const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.5-flash-lite";
  const geminiURL =
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${geminiKey}`;
  const gemini = await fetch(geminiURL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      systemInstruction: { parts: [{ text: instructions }] },
      contents: [{
        role: "user",
        parts: [
          {
            text:
              `Catalog names (choose catalogName from this list when close):\n${
                names.join("\n")
              }\nList each separate food or drink in this photo.`,
          },
          { inlineData: { mimeType: "image/jpeg", data: image } },
        ],
      }],
      generationConfig: {
        responseMimeType: "application/json",
        responseSchema: plateSchema,
        thinkingConfig: { thinkingLevel: "low" },
      },
    }),
  });
  if (!gemini.ok) {
    console.error("gemini failed", gemini.status, await gemini.text());
    return json({ error: "gemini_unavailable", status: gemini.status }, 502);
  }
  const payload = await gemini.json();
  const text = payload?.candidates?.[0]?.content?.parts?.[0]?.text;
  if (typeof text !== "string") {
    return json({ error: "gemini_empty" }, 502);
  }
  let plate: unknown;
  try {
    plate = JSON.parse(text);
  } catch {
    return json({ error: "gemini_invalid" }, 502);
  }

  const next = used + 1;
  const { error: writeError } = await supabase.from("recognition_quota").upsert({
    install_id: installID,
    day,
    count: next,
  });
  if (writeError) {
    console.error("quota write failed", writeError);
    return json({ error: "quota_unavailable", detail: writeError.message }, 502);
  }

  return json(plate, 200);
});

function json(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

const plateSchema = {
  type: "OBJECT",
  properties: {
    items: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          name: { type: "STRING" },
          catalogName: { type: "STRING" },
          count: { type: "INTEGER" },
          container: { type: "STRING" },
          grams: { type: "NUMBER" },
          certainty: { type: "STRING", enum: ["certain", "likely", "unsure"] },
          per100: {
            type: "OBJECT",
            properties: {
              calories: { type: "NUMBER" },
              protein: { type: "NUMBER" },
              carbohydrates: { type: "NUMBER" },
              fat: { type: "NUMBER" },
            },
            required: ["calories", "protein", "carbohydrates", "fat"],
          },
          group: {
            type: "STRING",
            enum: ["indian", "continental", "salad", "coffee"],
          },
        },
        required: ["name", "certainty", "per100", "group"],
      },
    },
  },
  required: ["items"],
};
