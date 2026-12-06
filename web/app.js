// One Glove — screens and routing. Depends on OG (data.js), OG_STRINGS, Leaflet.
(function () {
  const $ = (s, r = document) => r.querySelector(s);
  const view = $('#view'), fab = $('#fab'), modal = $('#modal'), modalBody = $('#modalBody');
  const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const TILES = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  const ATTR = '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors';
  const S = window.OG_STRINGS[window.OG_LANG];
  let cache = null, mapObj = null;

  // ---------- helpers ----------
  const toast = (m) => { const t = $('#toast'); t.textContent = m; t.hidden = false; clearTimeout(t._t); t._t = setTimeout(() => t.hidden = true, 2600); };
  const ago = iso => { const h = (Date.now() - new Date(iso)) / 36e5; if (h < 1) return 'just now'; if (h < 24) return Math.round(h) + 'h ago'; const d = Math.round(h / 24); return d === 1 ? 'yesterday' : d + ' days ago'; };
  const when = iso => new Date(iso).toLocaleDateString(undefined, { day: 'numeric', month: 'short', year: 'numeric' });
  const dist = m => m < 1000 ? m + ' m' : (m / 1000).toFixed(1) + ' km';
  const place = s => [s.place, s.city].filter(Boolean).join(', ') + (s.country ? ' · ' + s.country : '');
  const shareUrl = s => (window.OG_CONFIG.SHARE_BASE || (location.origin + location.pathname + '#/g/')) + s.id;
  const flag = c => c && c.length === 2 ? String.fromCodePoint(...[...c.toUpperCase()].map(ch => 0x1F1E6 + ch.charCodeAt(0) - 65)) : '';
  async function all() { if (!cache) cache = await OG.wall(); return cache; }
  const invalidate = () => { cache = null; };

  function pin(s) { return L.divIcon({ className: '', html: `<div class="og-pin ${s.status}"></div>`, iconSize: [30, 30], iconAnchor: [15, 30], popupAnchor: [0, -28] }); }
  function popup(s) { return `<img src="${esc(s.photo_url)}" alt=""><div class="cap">${esc(s.caption)}</div><div class="meta">${esc(place(s))}<br>${when(s.found_at)}</div><a href="#/g/${esc(s.id)}">Open</a>`; }
  function makeMap(el, opts = {}) {
    const m = L.map(el, { zoomControl: false, attributionControl: true, ...opts });
    L.tileLayer(TILES, { attribution: ATTR, maxZoom: 19 }).addTo(m);
    L.control.zoom({ position: 'bottomright' }).addTo(m);
    return m;
  }
  function addPins(m, rows, cluster = true) {
    const layer = cluster && L.markerClusterGroup ? L.markerClusterGroup({ maxClusterRadius: 48, showCoverageOnHover: false }) : L.layerGroup();
    rows.forEach(s => layer.addLayer(L.marker([s.lat, s.lng], { icon: pin(s) }).bindPopup(popup(s))));
    m.addLayer(layer); return layer;
  }

  function card(s, cls = '') {
    return `<button class="card ${cls}" data-go="#/g/${esc(s.id)}"><img src="${esc(s.photo_url)}" alt="${esc(s.caption)}" loading="lazy"><div class="cb"><div class="cap">${esc(s.caption)}</div><div class="meta"><span>${esc(s.city || '')} ${flag(s.country)}</span><span>♥ ${s.likes_count || 0}</span></div></div></button>`;
  }

  // ---------- screens ----------
  async function home() {
    const rows = await all();
    const god = rows.find(r => r.is_glove_of_day) || rows[0];
    const stats = await OG.stats();
    view.innerHTML = `
      <section class="hero">
        <img class="lockup" src="icon.svg" alt="One Glove">
        <div class="tag">${esc(S.tagline).toUpperCase()}</div>
        <div class="two">
          <a class="big found" href="#/found">${S.found_q}<small>${S.found_sub}</small></a>
          <a class="big lost" href="#/lost">${S.lost_q}<small>${S.lost_sub}</small></a>
        </div>
      </section>
      ${god ? `<section class="section"><div class="section-h"><h2>${S.god}</h2><a href="#/community">All gloves</a></div>
        <div class="god" data-go="#/g/${esc(god.id)}" style="cursor:pointer"><img src="${esc(god.photo_url)}" alt=""><div class="body"><div class="cap">${esc(god.caption)}</div><div class="meta">${esc(place(god))} · ${ago(god.found_at)}</div><div class="sponsor">Sponsor slot available</div></div></div></section>` : ''}
      <section class="section"><div class="section-h"><h2>${S.latest}</h2><a href="#/community">See all</a></div>
        <div class="strip">${rows.slice(0, 8).map(s => card(s)).join('')}</div></section>
      <section class="section"><div class="section-h"><h2>${S.explore}</h2><a href="#/map">Open map</a></div>
        <a class="map-teaser" href="#/map" id="teaser"><div class="over"><span>${stats.sightings} ${S.gloves_on_map}</span><span>${stats.countries} countries →</span></div></a>
        <div class="stats"><div><b>${stats.sightings}</b><span>Gloves</span></div><div><b>${stats.countries}</b><span>Countries</span></div><div><b>${stats.reunited}</b><span>Reunited</span></div></div></section>`;
    const t = makeMap($('#teaser'), { dragging: false, scrollWheelZoom: false, doubleClickZoom: false, touchZoom: false, zoomControl: false, attributionControl: false });
    t.setView([35, 10], 1); addPins(t, rows, false);
    if (rows.length) t.fitBounds(rows.map(s => [s.lat, s.lng]), { padding: [20, 20] }); t.getContainer().querySelectorAll('.leaflet-control-zoom').forEach(e => e.remove());
  }

  async function community() {
    const rows = await all(); const stats = await OG.stats();
    view.innerHTML = `<h1>LONELY GLOVES OF THE WORLD</h1><p class="muted sm">Every glove has a story. Tap one. Like it. Share it. ${stats.sightings} and counting.</p>
      <div class="grid" style="margin-top:14px">${rows.map(s => card(s)).join('')}</div>
      <section class="section"><h2>Sightings by country</h2>${stats.by_country.slice(0, 8).map(c => `<div class="bar"><span>${flag(c.country)} ${esc(c.country)}</span><i style="--p:${c.n / stats.by_country[0].n}"></i><b>${c.n}</b></div>`).join('')}</section>
      <section class="section"><h2>Seen one on Instagram?</h2><p class="sm muted">Tag <b>@${esc(window.OG_CONFIG.INSTAGRAM)}</b> and it reaches us. Or paste the post link here and we'll add it to the map.</p>
        <form class="form" id="linkForm"><div class="field"><input type="text" name="url" placeholder="https://www.instagram.com/p/…" required></div><div class="field"><input type="text" name="place" placeholder="Where was it? (town, resort)" required></div><button class="btn sm">Send it in</button></form></section>`;
    $('#linkForm').onsubmit = async e => { e.preventDefault(); const f = new FormData(e.target); await OG.queueLink({ instagram_url: f.get('url'), place_hint: f.get('place') }); e.target.reset(); toast('Thanks. A human will pin it on the map.'); };
  }

  async function mapPage() {
    view.innerHTML = `<div id="map"></div><div class="map-page"></div><div class="map-legend"><span><i style="background:var(--red)"></i>Unclaimed</span><span><i style="background:var(--gold)"></i>Claimed</span><span><i style="background:var(--green)"></i>Reunited</span></div>`;
    const rows = await all();
    mapObj = makeMap($('#map')); addPins(mapObj, rows); if (rows.length) mapObj.fitBounds(L.latLngBounds(rows.map(s => [s.lat, s.lng])), { padding: [30, 30] }); else mapObj.setView([30, 0], 2);
    if (navigator.geolocation) navigator.geolocation.getCurrentPosition(p => L.circleMarker([p.coords.latitude, p.coords.longitude], { radius: 7, color: '#fff', fillColor: '#2F6FD6', fillOpacity: 1 }).addTo(mapObj), () => {}, { maximumAge: 600000 });
  }

  // ---------- Found a glove ----------
  function found() {
    const ideas = S.caption_ideas; let file = null, loc = null, placeInfo = {};
    view.innerHTML = `<h1>FOUND A GLOVE?</h1><p class="muted sm">Photograph it exactly where it lies. We grab the time and place. 15 seconds.</p>
      <form class="form" id="f" style="margin-top:14px">
        <div class="photo-box" id="pb"><div class="hint"><b>TAP TO PHOTOGRAPH</b>Show the glove and where it is</div><input type="file" accept="image/*" capture="environment" id="photo" required></div>
        <div class="loc wait" id="loc"><span class="dot"></span><span id="locTxt">Finding where you are…</span><button type="button" class="chip" id="locRetry" style="margin-left:auto">Retry</button></div>
        <div class="field"><label>Caption</label><textarea name="caption" id="cap" maxlength="220" placeholder="Make someone smile"></textarea><div class="row" style="margin-top:6px"><button type="button" class="chip" id="shuffle">✨ Suggest a caption</button></div></div>
        <div class="field"><label>What kind of glove?</label><div class="chips" id="types">${Object.entries(S.types).map(([k, v], i) => `<button type="button" class="chip ${i === 0 ? 'on' : ''}" data-v="${k}">${v}</button>`).join('')}</div></div>
        <div class="field"><label>Colour</label><div class="chips" id="cols">${S.colours.map(c => `<button type="button" class="chip c" data-v="${c}" style="--sw:${c}">${c}</button>`).join('')}</div></div>
        <p class="err" id="err" hidden></p>
        <button class="btn green" id="go">ADD IT TO THE MAP</button>
        <p class="sm muted" style="text-align:center">No account needed. Location shown to others rounded to about 200 m.</p>
      </form>`;
    const pb = $('#pb'), photo = $('#photo');
    photo.onchange = () => { file = photo.files[0]; if (!file) return; const img = new Image(); img.src = URL.createObjectURL(file); img.onload = () => { pb.querySelectorAll('img').forEach(e => e.remove()); pb.prepend(img); }; };
    $('#shuffle').onclick = () => { $('#cap').value = ideas[Math.floor(Math.random() * ideas.length)]; };
    $('#types').onclick = e => { const b = e.target.closest('.chip'); if (!b) return; $('#types').querySelectorAll('.chip').forEach(c => c.classList.remove('on')); b.classList.add('on'); };
    $('#cols').onclick = e => { const b = e.target.closest('.chip'); if (b) b.classList.toggle('on'); };
    async function locate() {
      const el = $('#loc'); el.classList.add('wait'); $('#locTxt').textContent = 'Finding where you are…';
      if (!navigator.geolocation) { $('#locTxt').textContent = 'Location unavailable on this device'; return; }
      navigator.geolocation.getCurrentPosition(async p => {
        loc = { lat: p.coords.latitude, lng: p.coords.longitude };
        try { const r = await fetch(`https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${loc.lat}&lon=${loc.lng}&zoom=16`, { headers: { 'Accept-Language': 'en' } }); const j = await r.json(); const a = j.address || {};
          placeInfo = { place: j.name || a.road || a.suburb || a.neighbourhood || null, city: a.city || a.town || a.village || a.municipality || a.county || null, country: (a.country_code || '').toUpperCase() || null };
        } catch { placeInfo = {}; }
        el.classList.remove('wait'); $('#locTxt').textContent = [placeInfo.place, placeInfo.city].filter(Boolean).join(', ') || `${loc.lat.toFixed(3)}, ${loc.lng.toFixed(3)}`;
      }, () => { $('#locTxt').textContent = 'Allow location so the owner can find it'; }, { enableHighAccuracy: true, timeout: 12000 });
    }
    $('#locRetry').onclick = locate; locate();
    $('#f').onsubmit = async e => {
      e.preventDefault(); const err = $('#err'); err.hidden = true;
      if (!file) { err.textContent = 'Add a photo of the glove where you found it.'; err.hidden = false; return; }
      if (!loc) { err.textContent = 'We need your location to put the glove on the map.'; err.hidden = false; return; }
      const btn = $('#go'); btn.disabled = true; btn.textContent = 'ADDING…';
      try {
        const small = await shrink(file, 1600);
        const s = await OG.submit({ caption: $('#cap').value.trim() || ideas[0], glove_type: $('#types .on').dataset.v, colours: [...$('#cols').querySelectorAll('.on')].map(c => c.dataset.v), lat: loc.lat, lng: loc.lng, ...placeInfo, found_at: new Date().toISOString() }, small);
        invalidate(); done(s);
      } catch (ex) { console.error(ex); err.textContent = 'Could not save it: ' + (ex.message || ex); err.hidden = false; btn.disabled = false; btn.textContent = 'ADD IT TO THE MAP'; }
    };
  }
  async function shrink(file, max) {
    const bmp = await createImageBitmap(file); const sc = Math.min(1, max / Math.max(bmp.width, bmp.height));
    const c = document.createElement('canvas'); c.width = Math.round(bmp.width * sc); c.height = Math.round(bmp.height * sc);
    c.getContext('2d').drawImage(bmp, 0, 0, c.width, c.height);
    return new Promise(r => c.toBlob(b => r(new File([b], 'glove.jpg', { type: 'image/jpeg' })), 'image/jpeg', 0.85));
  }
  function done(s) {
    const text = `${s.caption} #OneGlove @${window.OG_CONFIG.INSTAGRAM} ${shareUrl(s)}`;
    view.innerHTML = `<div class="done"><img class="mark" src="icon.svg" alt=""><h1>IT'S ON THE MAP</h1><p class="muted">Now make the internet smile.</p>
      <img src="${esc(s.photo_url)}" alt="" style="border-radius:14px;margin:14px auto;max-width:320px">
      <p><b>${esc(s.caption)}</b></p>
      <div class="share-row" style="justify-content:center">
        <button id="shareNative">Share…</button>
        <a href="https://www.instagram.com/" target="_blank" rel="noopener" id="ig">Instagram</a>
        <a href="https://wa.me/?text=${encodeURIComponent(text)}" target="_blank" rel="noopener">WhatsApp</a>
        <button id="copy">Copy caption + link</button></div>
      <p class="sm muted" style="margin-top:14px">On Instagram, post the same photo with <b>#OneGlove</b> and tag <b>@${esc(window.OG_CONFIG.INSTAGRAM)}</b>. The caption is already on your clipboard once you tap Copy.</p>
      <a class="btn ghost sm" href="#/g/${esc(s.id)}" style="margin-top:14px">View the glove</a></div>`;
    $('#copy').onclick = async () => { try { await navigator.clipboard.writeText(text); toast('Copied'); } catch { prompt('Copy this:', text); } };
    $('#shareNative').onclick = async () => { if (navigator.share) { try { await navigator.share({ title: 'One Glove', text, url: shareUrl(s) }); } catch {} } else { $('#copy').click(); } };
    $('#ig').onclick = async () => { try { await navigator.clipboard.writeText(text); toast('Caption copied for Instagram'); } catch {} };
  }

  // ---------- Lost a glove ----------
  function lost() {
    let center = null, resMap = null;
    view.innerHTML = `<h1>LOST A GLOVE?</h1><p class="muted sm">Tell us where and roughly when. We'll show every glove spotted nearby.</p>
      <form class="form" id="lf" style="margin-top:14px">
        <div class="field"><label>Where</label><div class="row"><input type="text" id="q" placeholder="Town, resort, postcode…" style="flex:1;padding:12px;border:1px solid #d9d2bd;border-radius:10px;background:#fff;font:inherit"><button type="button" class="chip" id="useLoc">📍 Near me</button></div><div class="sm muted" id="qTxt" style="margin-top:6px"></div></div>
        <div class="field"><label>When</label><div class="chips" id="when">${Object.entries(S.when).map(([k, v], i) => `<button type="button" class="chip ${k === 'week' ? 'on' : ''}" data-v="${k}">${v}</button>`).join('')}</div>
          <div class="row" id="rangeRow" hidden style="margin-top:8px"><input type="date" id="d1"><span>to</span><input type="date" id="d2"></div></div>
        <div class="field"><label>Within <span id="rTxt">5</span> km</label><input type="range" class="range" id="r" min="1" max="50" value="5"></div>
        <div class="field"><label>Type (optional)</label><div class="chips" id="ltype"><button type="button" class="chip on" data-v="">Any</button>${Object.entries(S.types).map(([k, v]) => `<button type="button" class="chip" data-v="${k}">${v}</button>`).join('')}</div></div>
        <button class="btn red">SEARCH THE MAP</button>
      </form>
      <div id="results"></div>`;
    $('#r').oninput = e => $('#rTxt').textContent = e.target.value;
    $('#when').onclick = e => { const b = e.target.closest('.chip'); if (!b) return; $('#when').querySelectorAll('.chip').forEach(c => c.classList.remove('on')); b.classList.add('on'); $('#rangeRow').hidden = b.dataset.v !== 'range'; };
    $('#ltype').onclick = e => { const b = e.target.closest('.chip'); if (!b) return; $('#ltype').querySelectorAll('.chip').forEach(c => c.classList.remove('on')); b.classList.add('on'); };
    $('#useLoc').onclick = () => navigator.geolocation?.getCurrentPosition(p => { center = { lat: p.coords.latitude, lng: p.coords.longitude }; $('#q').value = ''; $('#qTxt').textContent = 'Using your current location'; }, () => toast('Location not available'));
    $('#lf').onsubmit = async e => {
      e.preventDefault(); const res = $('#results'); res.innerHTML = '<p class="muted">Searching…</p>';
      const q = $('#q').value.trim();
      if (q) { try { const r = await fetch(`https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&q=${encodeURIComponent(q)}`, { headers: { 'Accept-Language': 'en' } }); const j = await r.json(); if (j[0]) { center = { lat: +j[0].lat, lng: +j[0].lon }; $('#qTxt').textContent = j[0].display_name; } else { res.innerHTML = '<div class="empty"><b>PLACE NOT FOUND</b>Try a town or resort name.</div>'; return; } } catch { res.innerHTML = '<div class="empty"><b>NO CONNECTION</b>Could not look up that place.</div>'; return; } }
      if (!center) { res.innerHTML = '<div class="empty"><b>WHERE?</b>Type a place or tap Near me.</div>'; return; }
      const w = $('#when .on').dataset.v, now = new Date(); let from, to = new Date(now.getTime() + 864e5);
      if (w === 'today') from = new Date(now.toDateString()); else if (w === 'yesterday') { from = new Date(now.toDateString()); from.setDate(from.getDate() - 1); } else if (w === 'week') from = new Date(now - 7 * 864e5); else if (w === 'month') from = new Date(now - 30 * 864e5); else { from = new Date($('#d1').value || now - 7 * 864e5); to = new Date($('#d2').value || now); to.setDate(to.getDate() + 1); }
      const rows = await OG.search({ lat: center.lat, lng: center.lng, radius_m: +$('#r').value * 1000, from: from.toISOString(), to: to.toISOString(), type: $('#ltype .on').dataset.v || null });
      if (!rows.length) { res.innerHTML = `<div class="empty"><b>NOTHING YET</b>No gloves spotted there in that window. Widen the dates or the radius, and check back: new sightings arrive every day.<br><br><a class="btn ghost sm" href="#/community">Browse all gloves</a></div>`; return; }
      res.innerHTML = `<div class="section-h" style="margin-top:20px"><h2>${rows.length} GLOVE${rows.length === 1 ? '' : 'S'} NEARBY</h2></div><div class="mini" id="rmap"></div><div class="grid" style="margin-top:12px">${rows.map(s => card(s)).join('')}</div>`;
      resMap = makeMap($('#rmap')); resMap.setView([center.lat, center.lng], 11); L.circle([center.lat, center.lng], { radius: +$('#r').value * 1000, color: '#E23A2E', weight: 1, fillOpacity: .05 }).addTo(resMap); addPins(resMap, rows, false);
      res.querySelectorAll('.card .meta span:last-child').forEach((el, i) => el.textContent = dist(rows[i].distance_m));
    };
  }

  // ---------- Glove detail ----------
  async function detail(id) {
    const s = (await all()).find(r => r.id === id) || await OG.get(id);
    if (!s) { modalBody.innerHTML = '<div class="empty"><b>NOT FOUND</b>This glove may have gone home.</div>'; modal.hidden = false; return; }
    const liked = OG.liked(s.id); const text = `${s.caption} #OneGlove`;
    modalBody.innerHTML = `<div class="detail"><img class="main" src="${esc(s.photo_url)}" alt="">
      <div class="row" style="margin-top:12px;gap:6px"><span class="pill ${s.status}">${s.status === 'live' ? 'Unclaimed' : s.status}</span>${s.source === 'instagram' ? `<span class="pill ig">Instagram</span>` : ''}<span class="pill">${esc(S.types[s.glove_type] || s.glove_type)}</span></div>
      <div class="cap">${esc(s.caption)}</div>
      <dl><dt>Found</dt><dd>${when(s.found_at)} · ${ago(s.found_at)}</dd><dt>Where</dt><dd>${esc(place(s))}<br><span class="sm muted">approximate, within about 200 m</span></dd>${s.colours?.length ? `<dt>Colour</dt><dd>${esc(s.colours.join(', '))}</dd>` : ''}${s.instagram_handle ? `<dt>Spotted by</dt><dd>@${esc(s.instagram_handle)}</dd>` : ''}</dl>
      <div class="mini" id="dmap"></div>
      <div class="actions"><button class="btn sm" id="claim">THAT'S MY GLOVE</button><a class="btn ghost sm" target="_blank" rel="noopener" href="https://www.google.com/maps/dir/?api=1&destination=${s.lat},${s.lng}">DIRECTIONS</a></div>
      <div class="share-row"><button class="like ${liked ? 'on' : ''}" id="like">♥ <span>${s.likes_count || 0}</span></button><button id="sh">Share</button><a href="https://wa.me/?text=${encodeURIComponent(text + ' ' + shareUrl(s))}" target="_blank" rel="noopener">WhatsApp</a><button id="rep">Report</button></div>
      <div id="claimBox"></div></div>`;
    modal.hidden = false;
    const m = makeMap($('#dmap'), { dragging: false, scrollWheelZoom: false }); m.setView([s.lat, s.lng], 14); L.circle([s.lat, s.lng], { radius: 200, color: '#F5C132', fillOpacity: .25 }).addTo(m);
    $('#like').onclick = async e => { const on = await OG.toggleLike(s.id); e.currentTarget.classList.toggle('on', on); s.likes_count = (s.likes_count || 0) + (on ? 1 : -1); e.currentTarget.querySelector('span').textContent = s.likes_count; };
    $('#sh').onclick = async () => { if (navigator.share) { try { await navigator.share({ title: 'One Glove', text, url: shareUrl(s) }); } catch {} } else { try { await navigator.clipboard.writeText(shareUrl(s)); toast('Link copied'); } catch {} } };
    $('#rep').onclick = async () => { if (confirm('Report this photo as inappropriate?')) { await OG.report(s.id, 'inappropriate'); toast('Thanks, a human will look at it.'); } };
    $('#claim').onclick = () => {
      $('#claimBox').innerHTML = `<form class="form" id="cf" style="margin-top:14px"><div class="field"><label>Tell the finder why it's yours</label><textarea name="m" maxlength="500" required placeholder="Brown leather, torn thumb, lost it Saturday on the gondola…"></textarea></div><button class="btn sm">SEND TO THE FINDER</button><p class="sm muted">Messages go through One Glove. Neither of you sees the other's contact details.</p></form>`;
      $('#cf').onsubmit = async e => { e.preventDefault(); const r = await OG.claim(s.id, new FormData(e.target).get('m'));
        if (r.needAuth) { $('#claimBox').innerHTML = `<div class="form"><p class="sm">Sign in so the finder can reply to you.</p><button class="btn sm" id="siA">Sign in with Apple</button><button class="btn sm ghost" id="siG">Sign in with Google</button><button class="btn sm ghost" id="siE">Email me a link</button></div>`; $('#siA').onclick = () => OG.signIn('apple'); $('#siG').onclick = () => OG.signIn('google'); $('#siE').onclick = () => OG.signIn('email'); return; }
        $('#claimBox').innerHTML = `<div class="empty"><b>SENT</b>${r.demo ? 'Demo mode: in the live app the finder gets this message and you both get a "We\'ve been reunited" button.' : 'The finder has your message. We\'ll notify you when they reply.'}</div>`; };
    };
  }

  // ---------- Admin (hidden) ----------
  async function admin() {
    const q = await OG.queue();
    view.innerHTML = `<h1>INGEST QUEUE</h1><p class="sm muted">${OG.LIVE ? 'Live' : 'Demo'} · ${q.length} waiting. Instagram posts land here with no GPS; pin them, then approve.</p>
      <table class="admin">${q.map(r => `<tr><td><a href="${esc(r.instagram_url || '#')}" target="_blank" rel="noopener">${esc((r.instagram_url || '').slice(0, 40))}</a><br><span class="muted">${esc(r.place_hint || '')}</span></td><td>${esc(r.caption || '')}</td><td class="sm">${esc((r.created_at || '').slice(0, 10))}</td></tr>`).join('') || '<tr><td>Queue empty.</td></tr>'}</table>`;
  }

  // ---------- router ----------
  const routes = { '': home, 'home': home, 'found': found, 'lost': lost, 'map': mapPage, 'community': community, 'admin': admin };
  async function route() {
    const h = location.hash.replace(/^#\/?/, ''); const [name, arg] = h.split('/');
    if (name === 'g' && arg) { if (!view.innerHTML) await home(); detail(arg); return; }
    modal.hidden = true;
    document.querySelectorAll('.tabs a').forEach(a => a.classList.toggle('on', a.dataset.tab === (name || 'home')));
    fab.classList.toggle('hide', name === 'found' || name === 'map');
    if (mapObj) { mapObj.remove(); mapObj = null; }
    view.innerHTML = '<p class="muted" style="padding:20px 0">Loading…</p>'; window.scrollTo(0, 0);
    try { await (routes[name] || home)(); } catch (e) { console.error(e); view.innerHTML = `<div class="empty"><b>SOMETHING SLIPPED</b>${esc(e.message || e)}</div>`; }
  }
  document.addEventListener('click', e => { const g = e.target.closest('[data-go]'); if (g) { e.preventDefault(); location.hash = g.dataset.go; } });
  $('#modalClose').onclick = () => { modal.hidden = true; if (location.hash.startsWith('#/g/')) history.back(); };
  modal.addEventListener('click', e => { if (e.target === modal) $('#modalClose').click(); });
  window.addEventListener('hashchange', route); route();
})();
