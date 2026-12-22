// Placeholder glove art until real photos exist.
window.OG_ART = function (p) {
  if (!p) return '';
  const [g, rot, c1, c2, m] = p;
  const fingers = m ? '' : [[150,130,150],[202,100,180],[254,90,190],[306,115,165]].map(([x,y,h]) => `<rect x="${x}" y="${y}" width="44" height="${h}" rx="22" fill="${c1}"/>`).join('');
  const body = m ? `<path d="M150 250a105 105 0 0 1 210 0v130a30 30 0 0 1-30 30h-150a30 30 0 0 1-30-30z" fill="${c1}"/>` : `<rect x="150" y="200" width="210" height="190" rx="70" fill="${c1}"/>`;
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" fill="${g}"/><ellipse cx="256" cy="330" rx="220" ry="90" fill="#000" opacity=".07"/><g transform="rotate(${rot} 256 280)">${fingers}${body}<rect x="112" y="210" width="50" height="120" rx="25" fill="${c2}" transform="rotate(-30 137 270)"/><rect x="150" y="360" width="210" height="40" fill="${c2}" opacity=".9"/></g><text x="16" y="496" font-family="Arial" font-size="18" fill="#000" opacity=".35">demo placeholder</text></svg>`;
  return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg);
};
// Data layer. Two backends behind one interface: Supabase (live) or Demo (seed + localStorage).
(function () {
  const cfg = window.OG_CONFIG;
  const LIVE = !!(cfg.SUPABASE_URL && cfg.SUPABASE_ANON_KEY);
  const sb = LIVE ? window.supabase.createClient(cfg.SUPABASE_URL, cfg.SUPABASE_ANON_KEY) : null;

  const deviceId = (() => { try { let d = localStorage.getItem('og_device'); if (!d) { d = crypto.randomUUID(); localStorage.setItem('og_device', d); } return d; } catch { return 'anon'; } })();
  const km = (a, b) => { const R = 6371, dLat = (b.lat - a.lat) * Math.PI / 180, dLng = (b.lng - a.lng) * Math.PI / 180;
    const x = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * Math.PI / 180) * Math.cos(b.lat * Math.PI / 180) * Math.sin(dLng / 2) ** 2; return 2 * R * Math.asin(Math.sqrt(x)); };

  // ---------- Demo backend ----------
  const demo = {
    key: 'og_demo_v1',
    load() { let extra = []; try { extra = JSON.parse(localStorage.getItem(this.key) || '[]'); } catch {}
      const now = Date.now();
      const base = window.OG_DEMO.map((r, i) => ({ ...r, id: 'demo-' + (i + 1), found_at: new Date(now - r.hours_ago * 3600e3).toISOString(), photo_url: window.OG_ART(r.ph), is_glove_of_day: i === 1 ? new Date().toISOString().slice(0, 10) : null }));
      return [...extra, ...base]; },
    save(rows) { try { localStorage.setItem(this.key, JSON.stringify(rows)); } catch {} },
    likes() { try { return new Set(JSON.parse(localStorage.getItem('og_likes') || '[]')); } catch { return new Set(); } },
    mine() { try { return new Set(JSON.parse(localStorage.getItem('og_mine') || '[]')); } catch { return new Set(); } },
    remember(id) { const m = this.mine(); m.add(id); try { localStorage.setItem('og_mine', JSON.stringify([...m])); } catch {} },
    isMine(id) { return this.mine().has(id); },
    async wall() { return this.load().filter(s => s.status !== 'hidden').sort((a, b) => b.found_at.localeCompare(a.found_at)); },
    async get(id) { return this.load().find(s => s.id === id) || null; },
    async search({ lat, lng, radius_m, from, to, type, kind = 'found' }) {
      return this.load().filter(s => ['live', 'claimed'].includes(s.status) && (s.kind || 'found') === kind && s.found_at >= from && s.found_at <= to && (!type || s.glove_type === type))
        .map(s => ({ ...s, distance_m: Math.round(km({ lat, lng }, s) * 1000) })).filter(s => s.distance_m <= radius_m)
        .sort((a, b) => a.distance_m - b.distance_m || b.found_at.localeCompare(a.found_at)); },
    async submit(s, file) {
      const dataUrl = await new Promise(r => { const fr = new FileReader(); fr.onload = () => r(fr.result); fr.readAsDataURL(file); });
      const row = { ...s, id: 'local-' + Date.now(), photo_url: dataUrl, status: 'live', source: 'app', likes_count: 0, created_at: new Date().toISOString() };
      let extra = []; try { extra = JSON.parse(localStorage.getItem(this.key) || '[]'); } catch {}
      extra.unshift(row); this.save(extra.slice(0, 50)); this.remember(row.id); return row; },
    async deleteOwn(id) { let extra = []; try { extra = JSON.parse(localStorage.getItem(this.key) || '[]'); } catch {} this.save(extra.filter(r => r.id !== id)); return true; },
    async toggleLike(id) { const l = this.likes(); const on = !l.has(id); on ? l.add(id) : l.delete(id); try { localStorage.setItem('og_likes', JSON.stringify([...l])); } catch {} return on; },
    liked(id) { return this.likes().has(id); },
    async report(id) { return true; },
    async stats() { const rows = this.load(); const by = {}; rows.forEach(r => { by[r.country] = (by[r.country] || 0) + 1; });
      return { sightings: rows.filter(r => (r.kind || 'found') === 'found').length, apbs: rows.filter(r => r.kind === 'lost' && r.status === 'live').length, countries: Object.keys(by).length, reunited: rows.filter(r => r.status === 'reunited').length, by_country: Object.entries(by).map(([country, n]) => ({ country, n })).sort((a, b) => b.n - a.n) }; },
    async claim(id, message) { return { ok: true, demo: true }; },
    async queueLink(row) { let q = []; try { q = JSON.parse(localStorage.getItem('og_queue') || '[]'); } catch {} q.unshift({ ...row, created_at: new Date().toISOString() }); try { localStorage.setItem('og_queue', JSON.stringify(q)); } catch {} return true; },
    async queue() { try { return JSON.parse(localStorage.getItem('og_queue') || '[]'); } catch { return []; } },
    async me() { return { user: null, admin: false, demo: true }; },
    async approve() { return null; }, async reject() { return true; }, async replyIG() { return true; }, async setQueuePhoto() { return 'demo'; },
  };

  // ---------- Supabase backend ----------
  const live = {
    photoUrl(path) { return sb.storage.from(cfg.PHOTO_BUCKET).getPublicUrl(path).data.publicUrl; },
    shape(r) { return { ...r, photo_url: r.photo_path.startsWith('demo/') ? window.OG_ART(window.OG_DEMO[+r.photo_path.slice(10,12)-1]?.ph) : this.photoUrl(r.photo_path) }; },
    async wall() { const { data, error } = await sb.from('og_wall').select('*').order('found_at', { ascending: false }).limit(300); if (error) throw error; return data.map(r => this.shape(r)); },
    async get(id) { const { data } = await sb.from('og_wall').select('*').eq('id', id).maybeSingle(); return data ? this.shape(data) : null; },
    async search({ lat, lng, radius_m, from, to, type, kind = 'found' }) { const { data, error } = await sb.rpc('og_search', { p_lat: lat, p_lng: lng, p_radius_m: radius_m, p_from: from, p_to: to, p_type: type || null, p_kind: kind }); if (error) throw error; return data.map(r => this.shape(r)); },
    async submit(s, file) {
      const path = `app/${crypto.randomUUID()}.jpg`;
      const { error: ue } = await sb.storage.from(cfg.PHOTO_BUCKET).upload(path, file, { contentType: 'image/jpeg' }); if (ue) throw ue;
      const { data: { user } } = await sb.auth.getUser();
      // ponytail: id made client-side because anon has no select policy on og_sightings, so insert().select() would fail RLS
      const row = { id: crypto.randomUUID(), kind: s.kind || 'found', reward: s.reward || null, photo_path: path, caption: s.caption, glove_type: s.glove_type, colours: s.colours, lat: s.lat, lng: s.lng, place: s.place, city: s.city, country: s.country, found_at: s.found_at || new Date().toISOString(), device_id: deviceId, owner_id: user?.id || null, status: 'live', source: 'app' };
      const { error } = await sb.from('og_sightings').insert(row); if (error) throw error;
      demo.remember(row.id);
      return { ...row, photo_url: this.photoUrl(path), likes_count: 0 }; },
    async toggleLike(id) { const { data, error } = await sb.rpc('og_toggle_like', { p_sighting: id, p_liker: deviceId }); if (error) throw error; const l = demo.likes(); const on = !l.has(id); on ? l.add(id) : l.delete(id); try { localStorage.setItem('og_likes', JSON.stringify([...l])); } catch {} return on; },
    liked(id) { return demo.likes().has(id); },
    async report(id, reason) { sb.rpc('og_report', { p_sighting: id, p_reporter: deviceId, p_reason: reason || 'inappropriate' }).then(() => {}, console.error); return true; }, // ponytail: fire-and-forget so the toast is instant
    isMine(id) { return demo.isMine(id); },
    async deleteOwn(id) { const { data, error } = await sb.rpc('og_delete_own', { p_id: id, p_device: deviceId }); if (error) throw error; return !!data; },
    async stats() { const { data } = await sb.rpc('og_stats'); return data; },
    async claim(id, message) { const { data: { user } } = await sb.auth.getUser(); if (!user) return { ok: false, needAuth: true };
      const { error } = await sb.from('og_claims').insert({ sighting_id: id, claimant_id: user.id, message }); return { ok: !error, error }; },
    async signIn(provider, back = location.origin) { if (provider === 'email') { const email = prompt('Your email for a magic link:'); if (!email) return; await sb.auth.signInWithOtp({ email, options: { emailRedirectTo: back } }); alert('Check your email for the link.'); return; } await sb.auth.signInWithOAuth({ provider, options: { redirectTo: back } }); },
    async signOut() { await sb.auth.signOut(); },
    async me() { const { data: { user } } = await sb.auth.getUser(); if (!user) return { user: null, admin: false }; const { data } = await sb.from('og_profiles').select('is_admin').eq('id', user.id).maybeSingle(); return { user, admin: !!data?.is_admin }; },
    async approve(id, f) { const { data, error } = await sb.rpc('og_approve_ingest', { p_id: id, p_lat: f.lat, p_lng: f.lng, p_place: f.place || null, p_city: f.city || null, p_country: f.country || null, p_caption: f.caption || null, p_type: f.type || 'glove' }); if (error) throw error; return data; },
    async reject(id) { const { error } = await sb.rpc('og_reject_ingest', { p_id: id }); if (error) throw error; return true; },
    async setQueuePhoto(id, file) { const path = `ig/link-${id}.jpg`; const { error: ue } = await sb.storage.from(cfg.PHOTO_BUCKET).upload(path, file, { contentType: 'image/jpeg', upsert: true }); if (ue) throw ue; const { error } = await sb.from('og_ingest_queue').update({ photo_path: path }).eq('id', id); if (error) throw error; return path; },
    async replyIG(queueId) { const { data: { session } } = await sb.auth.getSession(); const r = await fetch(`${cfg.SUPABASE_URL}/functions/v1/ig-webhook?action=reply`, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${session?.access_token || ''}`, apikey: cfg.SUPABASE_ANON_KEY }, body: JSON.stringify({ queue_id: queueId }) }); if (!r.ok) throw new Error(await r.text()); return true; },
    async queueLink(row) { const { error } = await sb.from('og_ingest_queue').insert({ source: 'link', ...row }); if (error) throw error; return true; },
    async queue() { const { data } = await sb.from('og_ingest_queue').select('*').eq('status', 'new').order('created_at', { ascending: false }); return data || []; },
  };

  window.OG = Object.assign({ LIVE, deviceId, km }, LIVE ? live : demo);
})();
