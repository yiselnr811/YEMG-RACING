const corsHeaders = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, apikey, content-type",
  "access-control-allow-methods": "GET, POST, OPTIONS",
  "content-type": "application/json; charset=utf-8",
  "cache-control": "no-store",
};

function respond(status: number, payload: unknown): Response {
  return new Response(JSON.stringify(payload), { status, headers: corsHeaders });
}

function namedKey(bundleName: string, fallbackName: string): string | null {
  const bundle = Deno.env.get(bundleName);
  if (bundle) {
    try {
      const parsed = JSON.parse(bundle);
      if (typeof parsed.default === "string" && parsed.default.length > 10) return parsed.default;
    } catch { /* fall through to legacy environment key */ }
  }
  return Deno.env.get(fallbackName) ?? null;
}

async function callAdminRpc(url: string, secretKey: string, rpc: string, args: Record<string, unknown>) {
  const response = await fetch(new URL("/rest/v1/rpc/" + rpc, url), {
    method: "POST",
    headers: { apikey: secretKey, "content-type": "application/json", accept: "application/json" },
    body: JSON.stringify(args),
  });
  const body = await response.text();
  if (!response.ok) throw new Error("privileged_operation_failed:" + response.status);
  return body ? JSON.parse(body) : null;
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (!["GET", "POST"].includes(request.method)) return respond(405, { error: "method_not_allowed" });

  const authorization = request.headers.get("authorization");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKey = namedKey("SUPABASE_PUBLISHABLE_KEYS", "SUPABASE_ANON_KEY");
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
  if (request.method === "GET") {
    const tableByPath: Record<string, string> = {
      wallet: "trike_wallets?select=balance,updated_at&user_id=eq." + encodeURIComponent(user.id),
      cards: "trike_player_cards?select=card_id,quantity,acquired_at,card:trike_cards_catalog(card_id,name,category,rarity,description,artwork_path,stats)&user_id=eq." + encodeURIComponent(user.id),
      markets: "trike_prediction_markets?select=market_id,title,outcomes,status,close_at,resolved_outcome,created_at&status=in.(open,closed,resolved)&order=close_at.asc",
      listings: "trike_card_listings?select=listing_id,seller_id,card_id,quantity,unit_price,status,created_at,expires_at,card:trike_cards_catalog(card_id,name,category,rarity,description,artwork_path)&status=eq.active&order=unit_price.asc",
      trades: "trike_card_trades?select=trade_id,listing_id,buyer_id,seller_id,card_id,quantity,total_price,created_at&or=(buyer_id.eq." + encodeURIComponent(user.id) + ",seller_id.eq." + encodeURIComponent(user.id) + ")&order=created_at.desc",
      referrals: "trike_referrals?select=referral_id,inviter_id,referred_id,status,qualified_at,rewarded_at,created_at&or=(inviter_id.eq." + encodeURIComponent(user.id) + ",referred_id.eq." + encodeURIComponent(user.id) + ")&order=created_at.desc",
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
  }

  const secretKey = namedKey("SUPABASE_SECRET_KEYS", "SUPABASE_SERVICE_ROLE_KEY");
  if (!secretKey) return respond(503, { error: "server_mutations_not_configured" });
  let body: Record<string, unknown>;
  try { body = await request.json(); } catch { return respond(400, { error: "invalid_json" }); }

  try {
    if (path === "predictions") {
      const marketId = String(body.market_id ?? "");
      const outcome = String(body.outcome ?? "");
      const stake = Number(body.stake);
      const idempotencyKey = String(body.idempotency_key ?? "");
      if (!marketId || !outcome || !Number.isSafeInteger(stake) || stake <= 0 || stake > 1000000 || idempotencyKey.length < 8 || idempotencyKey.length > 120) {
        return respond(400, { error: "invalid_prediction_request" });
      }
      const result = await callAdminRpc(supabaseUrl, secretKey, "trike_api_place_prediction", {
        p_market_id: marketId, p_user_id: user.id, p_outcome: outcome, p_stake: stake, p_idempotency_key: idempotencyKey,
      });
      return respond(200, { position_id: result });
    }
    if (path === "listings") {
      const action = String(body.action ?? "");
      if (action === "create") {
        const cardId = String(body.card_id ?? "");
        const quantity = Number(body.quantity);
        const unitPrice = Number(body.unit_price);
        const expiresAt = String(body.expires_at ?? "");
        if (!cardId || !Number.isSafeInteger(quantity) || quantity <= 0 || !Number.isSafeInteger(unitPrice) || unitPrice <= 0 || !expiresAt) {
          return respond(400, { error: "invalid_listing_request" });
        }
        const result = await callAdminRpc(supabaseUrl, secretKey, "trike_api_create_card_listing", {
          p_user_id: user.id, p_card_id: cardId, p_quantity: quantity, p_unit_price: unitPrice, p_expires_at: expiresAt,
        });
        return respond(200, { listing_id: result });
      }
      if (action === "cancel") {
        const listingId = String(body.listing_id ?? "");
        if (!listingId) return respond(400, { error: "invalid_listing_id" });
        const result = await callAdminRpc(supabaseUrl, secretKey, "trike_api_cancel_card_listing", {
          p_user_id: user.id, p_listing_id: listingId,
        });
        return respond(200, { cancelled: result === true });
      }
      return respond(400, { error: "unknown_listing_action" });
    }
    if (path === "buy") {
      const listingId = String(body.listing_id ?? "");
      const quantity = Number(body.quantity);
      const idempotencyKey = String(body.idempotency_key ?? "");
      if (!listingId || !Number.isSafeInteger(quantity) || quantity <= 0 || idempotencyKey.length < 8 || idempotencyKey.length > 120) {
        return respond(400, { error: "invalid_purchase_request" });
      }
      const result = await callAdminRpc(supabaseUrl, secretKey, "trike_api_buy_card_listing", {
        p_buyer_id: user.id, p_listing_id: listingId, p_quantity: quantity, p_idempotency_key: idempotencyKey,
      });
      return respond(200, { trade_id: result });
    }
    return respond(404, { error: "route_not_found" });
  } catch (error) {
    const message = error instanceof Error ? error.message : "operation_failed";
    return respond(409, { error: message.split(":")[0] });
  }
});
