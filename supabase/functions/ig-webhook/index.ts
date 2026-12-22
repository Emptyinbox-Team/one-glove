// One Glove Instagram ingest.
//   GET  /ig-webhook                 Meta's verification handshake (hub.challenge)
//   POST /ig-webhook                 Meta webhook: @oneglove mentioned in a caption or comment → og_ingest_queue (+ photo copied to storage)
//   POST /ig-webhook?action=reply    Admin (JWT) after approving: reply to the mention with the glove's link
// Secrets: IG_VERIFY_TOKEN, IG_APP_SECRET, IG_ACCESS_TOKEN, IG_USER_ID. SUPABASE_URL / SERVICE_ROLE_KEY are injected by Supabase.
// ponytail: no retries/queue; Meta re-delivers failed webhooks for a while, and a missed post can still be pasted in from the app.
import { createClient } from "jsr:@supabase/supabase-js@2";

const env = (k: string) => Deno.env.get(k) ?? "";
const GRAPH = "https://graph.instagram.com/v22.0";
const SITE = "https://oneglove.cloud/app/#/g/";
const admin = () => createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"));

async function hmacOk(body: string, header: string | null): Promise<boolean> {
  if (!header?.startsWith("sha256=")) return false;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(env("IG_APP_SECRET")), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(body)));
  const hex = [...sig].map((b) => b.toString(16).padStart(2, "0")).join("");
  return hex === header.slice(7);
}

async function graph(path: string, init?: RequestInit) {
  const url = new URL(`${GRAPH}/${path}`);
  url.searchParams.set("access_token", env("IG_ACCESS_TOKEN"));
  const r = await fetch(url, init);
  const j = await r.json();
  if (!r.ok) throw new Error(`graph ${path}: ${JSON.stringify(j)}`);
  return j;
}

/** Fetch the mentioned media (caption mention) or the comment's media (comment mention). */
async function mentionedMedia(mediaId: string, commentId?: string) {
  const me = env("IG_USER_ID");
  const fields = "{id,caption,media_url,thumbnail_url,permalink,username,timestamp,media_type}";
  const j = commentId
    ? await graph(`${me}?fields=mentioned_comment.comment_id(${commentId}){id,text,username,media${fields}}`)
    : await graph(`${me}?fields=mentioned_media.media_id(${mediaId})${fields}`);
  const m = commentId ? j.mentioned_comment?.media : j.mentioned_media;
  const caption = commentId ? (j.mentioned_comment?.text ?? m?.caption) : m?.caption;
  const handle = commentId ? j.mentioned_comment?.username : m?.username;
  return m ? { ...m, caption, handle } : null;
}

async function ingest(mediaId: string, commentId?: string) {
  const m = await mentionedMedia(mediaId, commentId);
  if (!m) return "no media";
  const sb = admin();
  const { data: dup } = await sb.from("og_ingest_queue").select("id").eq("instagram_url", m.permalink).maybeSingle();
  if (dup) return "duplicate";
  // Media URLs expire, so copy the photo into our bucket now.
  const src = m.media_type === "VIDEO" ? m.thumbnail_url : m.media_url;
  let photo_path: string | null = null;
  if (src) {
    const img = await fetch(src);
    if (img.ok) {
      photo_path = `ig/${m.id}.jpg`;
      const { error } = await sb.storage.from("og-photos").upload(photo_path, await img.arrayBuffer(), { contentType: "image/jpeg", upsert: true });
      if (error) { console.error("upload", error); photo_path = null; }
    }
  }
  const { error } = await sb.from("og_ingest_queue").insert({
    source: "instagram", instagram_url: m.permalink, photo_url: src, photo_path, caption: m.caption ?? null, handle: m.handle ?? null,
    posted_at: m.timestamp ?? null, ig_media_id: m.id, ig_comment_id: commentId ?? null, status: "new",
  });
  if (error) throw error;
  return "queued";
}

async function reply(req: Request) {
  // Admin only: the caller's JWT must belong to an og_profiles row with is_admin.
  const jwt = req.headers.get("authorization")?.replace(/^Bearer /i, "") ?? "";
  const sb = admin();
  const { data: { user } } = await sb.auth.getUser(jwt);
  if (!user) return new Response("unauthorized", { status: 401 });
  const { data: p } = await sb.from("og_profiles").select("is_admin").eq("id", user.id).maybeSingle();
  if (!p?.is_admin) return new Response("admin only", { status: 403 });
  const { queue_id } = await req.json();
  const { data: q } = await sb.from("og_ingest_queue").select("*").eq("id", queue_id).maybeSingle();
  if (!q?.sighting_id) return new Response("not approved yet", { status: 400 });
  const message = `It's on the map 🧤 ${SITE}${q.sighting_id}  Lost this glove? Claim it there. #OneGlove`;
  const body = new URLSearchParams({ message, ...(q.ig_comment_id ? { comment_id: q.ig_comment_id } : { media_id: q.ig_media_id }) });
  await graph(`${env("IG_USER_ID")}/mentions`, { method: "POST", body });
  await sb.from("og_ingest_queue").update({ replied_at: new Date().toISOString() }).eq("id", queue_id);
  return Response.json({ ok: true });
}

Deno.serve(async (req) => {
  const url = new URL(req.url);
  if (req.method === "GET") {
    const ok = url.searchParams.get("hub.mode") === "subscribe" && url.searchParams.get("hub.verify_token") === env("IG_VERIFY_TOKEN");
    return ok ? new Response(url.searchParams.get("hub.challenge") ?? "") : new Response("bad token", { status: 403 });
  }
  if (req.method !== "POST") return new Response("method", { status: 405 });
  if (url.searchParams.get("action") === "reply") { try { return await reply(req); } catch (e) { console.error(e); return new Response(String(e), { status: 500 }); } }

  const body = await req.text();
  if (!(await hmacOk(body, req.headers.get("x-hub-signature-256")))) return new Response("bad signature", { status: 401 });
  const payload = JSON.parse(body);
  const results: string[] = [];
  for (const entry of payload.entry ?? []) {
    for (const ch of entry.changes ?? []) {
      try {
        if (ch.field === "mentions") results.push(await ingest(ch.value.media_id, ch.value.comment_id));
        else if (ch.field === "comments" && /@oneglove\b/i.test(ch.value?.text ?? "")) results.push(await ingest(ch.value.media?.id, ch.value.id));
      } catch (e) { console.error(e); results.push("error"); }
    }
  }
  return Response.json({ results });   // always 200 so Meta doesn't disable the subscription
});
