const jsonHeaders = { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" };

function respond(status: number, payload: unknown): Response {
  return new Response(JSON.stringify(payload), { status, headers: jsonHeaders });
}

Deno.serve(async (request: Request) => {
  if (request.method !== "GET") return respond(405, { error: "method_not_allowed" });
  const authorization = request.headers.get("authorization");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!authorization || !authorization.toLowerCase().startsWith("bearer ") || !supabaseUrl || !publishableKey) {
    return respond(401, { error: "authentication_required" });
  }

  const authResponse = await fetch(new URL("/auth/v1/user", supabaseUrl), {
    headers: { apikey: publishableKey, authorization },
  });
  if (!authResponse.ok) return respond(401, { error: "invalid_session" });
  const user = await authResponse.json();
  if (!user?.id) return respond(401, { error: "invalid_session" });

  const path = new URL(request.url).pathname.replace(/\/+$/, "").split("/").pop();
  const tableByPath: Record<string, string> = {
    wallet: "trike_wallets?select=balance,updated_at&user_id=eq." + encodeURIComponent(user.id),
    cards: "trike_player_cards?select=card_id,quantity,acquired_at,card:trike_cards_catalog(card_id,name,category,rarity,description,artwork_path,stats)&user_id=eq." + encodeURIComponent(user.id),
    markets: "trike_prediction_markets?select=market_id,title,outcomes,status,close_at,resolved_outcome,created_at&status=in.(open,closed,resolved)&order=close_at.asc",
  };
  const query = tableByPath[path ?? ""];
  if (!query) return respond(404, { error: "route_not_found" });

  const dataResponse = await fetch(new URL("/rest/v1/" + query, supabaseUrl), {
    headers: { apikey: publishableKey, authorization, accept: "application/json" },
  });
  const body = await dataResponse.text();
  if (!dataResponse.ok) return respond(dataResponse.status, { error: "database_read_failed" });
  let data: unknown;
  try { data = JSON.parse(body); } catch { return respond(502, { error: "invalid_database_response" }); }
  return respond(200, { user_id: user.id, data });
});
