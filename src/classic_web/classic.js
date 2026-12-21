"use strict";

const byId = id => document.getElementById(id);
const pad = n => String(n).padStart(2, "0");
const seek = byId("seek");
const panel = byId("volumePanel");
let api, state = {}, gesture, pending, profile, hideVolume, hideTip, lastRows;

function time(seconds, hoursAlways = false) {
    const n = Math.max(0, Math.floor(Number(seconds) || 0));
    const hours = Math.floor(n / 3600);
    const minutes = Math.floor(n / 60) % 60;
    return (hours || hoursAlways ? pad(hours) + ":" + pad(minutes) : minutes) + ":" + pad(n % 60);
}
function label(id, value) { byId(id).textContent = value; }
function tooltip(anchor, message) {
    clearTimeout(hideTip);
    const box = byId("tip");
    box.textContent = message;
    box.hidden = false;
    const rect = anchor.getBoundingClientRect();
    box.style.left = Math.max(4, Math.min(innerWidth - box.offsetWidth - 4, rect.right)) + "px";
    box.style.top = Math.max(4, Math.min(innerHeight - box.offsetHeight - 4, rect.top)) + "px";
    hideTip = setTimeout(() => box.hidden = true, 2500);
}
function prayerRows(rows, next) {
    const key = JSON.stringify([rows, next]);
    if (key === lastRows) return;
    lastRows = key;
    const list = byId("rows");
    list.textContent = "";
    for (const prayer of rows) {
        const row = document.createElement("div");
        row.className = "prayer" + (prayer.name === next ? " active" : "");
        const icon = document.createElement("canvas");
        icon.width = icon.height = 36;
        row.appendChild(icon);
        drawPrayer(icon.getContext("2d"), 36, 36, prayer.name);
        for (const [tag, value] of [["b", prayer.name], ["span", prayer.relative_day ? prayer.relative_day + " at" : "Unavailable"],
                ["strong", prayer.time || "--:--"], ["small", prayer.first_athan ? "First Athan " + prayer.first_athan.time : ""]]) {
            const cell = document.createElement(tag);
            cell.textContent = value;
            row.appendChild(cell);
        }
        list.appendChild(row);
    }
}
function closePopups() { byId("popupLayer").hidden = true; document.querySelectorAll(".popup").forEach(p => p.hidden = true); }
function openPopup(name) {
    byId("popupLayer").hidden = false;
    document.querySelectorAll(".popup").forEach(p => p.hidden = p.id !== name + "Popup");
    renderPopups();
}
function renderPopups() {
    const w = state.weather || {}, current = w.current || {}, library = state.library || {albums: []};
    label("weatherLocation", (w.location || {}).name || "Location unavailable");
    label("weatherCondition", current.condition || "Weather unavailable");
    label("weatherTemperature", current.temperature_c == null ? "--°C" : current.temperature_c + "°C");
    drawWeather(byId("weatherLarge").getContext("2d"),120,95,current.weather_code,true);
    const hourly = byId("hourly"); hourly.textContent = "";
    const nowHour = Math.floor(Date.now() / 3600000) * 3600;
    (w.hourly || []).filter(x => Number(x.timestamp) >= nowHour).slice(0,24).forEach(item => {
        const card = document.createElement("div"); card.className = "hour" + (Number(item.timestamp) === nowHour ? " current" : "");
        const canvas = document.createElement("canvas"); canvas.width=65; canvas.height=52;
        const timeText = item.time ? item.time.slice(11,16) : "--:--";
        card.append(Object.assign(document.createElement("span"),{textContent:timeText}),canvas);
        const temp = document.createElement("b"); temp.textContent = (item.temperature_c == null ? "--" : item.temperature_c) + "°C"; card.append(temp);
        drawWeather(canvas.getContext("2d"),65,52,item.weather_code,true); hourly.append(card);
    });
    label("weatherUpdated", w.age_minutes == null ? "No cached forecast" : "Updated " + w.age_minutes + " minutes ago");
    const albums = library.albums || [], folder = byId("folder"), track = byId("track"), oldFolder = folder.value;
    folder.textContent = "";
    albums.forEach(a => folder.append(new Option(a.folder,a.folder)));
    folder.value = albums.some(a => a.folder === oldFolder) ? oldFolder : (state.player || {}).album || (albums[0] || {}).folder || "";
    const selected = albums.find(a => a.folder === folder.value) || {tracks:[]}; track.textContent = "";
    (selected.tracks || []).forEach((t,i) => track.append(new Option(t.title || t.file,t.file)));
    track.value = (state.player || {}).track || (selected.tracks[0] || {}).file || "";
    const art = (state.player || {}).artwork; byId("quranArt").style.backgroundImage = art ? "url(" + JSON.stringify("file://" + art) + ")" : "";
    label("libraryMessage", library.scanning ? "Checking for audio updates…" : (library.error || library.scan_error || ""));
    const duration = Number((state.player || {}).timer_duration_seconds) || 0;
    byId("timerHours").value = Math.floor(duration / 3600); byId("timerMinutes").value = Math.floor(duration / 60) % 60;
}
function speaker(level) {
    const waves = level === 0 ? '<path d="m16 9 5 6m0-6-5 6"/>' :
        [14, 17, 20].slice(0, Math.ceil(level / 34)).map((x,i) =>
            '<path d="M'+x+' '+(9-i*2)+'q'+(3+i*2)+' '+(3+i*2)+' 0 '+(6+i*4)+'"/>').join("");
    return '<svg viewBox="0 0 25 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path fill="currentColor" d="M2 9h4l5-4v14l-5-4H2Z"/>'+waves+'</svg>';
}
function update() {
    state = JSON.parse(api.snapshot);
    const p = state.player || {}, h = state.hijri, w = state.current || {};
    if (!byId("popupLayer").hidden) renderPopups();
    label("clock", state.clock || "--:--");
    label("date", state.date || "");
    label("hijri", h ? [h.day,h.month,h.year,"AH"].join(" ") : "Hijri date unavailable");
    label("sunrise", state.sunrise || "--:--");
    label("temp", (w.temperature_c == null ? "--" : w.temperature_c) + "°C");
    label("condition", [w.condition, (state.location || {}).name].filter(Boolean).join(" · ") || "Weather unavailable");
    drawWeather(byId("sky").getContext("2d"),80,65,w.weather_code,false);
    label("next", state.duha ? "Duha" : state.next || "Unavailable");
    label("subtitle", state.duha ? "time in" : "Prayer in");
    label("countdown", state.countdown || "--:--:--");
    byId("mosqueIcon").hidden = !state.mosque;
    label("mosque", (state.mosque || "").replace(/\s+[-–—]\s+/, "\n"));
    prayerRows(state.rows || [], state.next);
    const status = state.status || {};
    byId("retry").hidden = !(state.busy || state.success || state.retry);
    const retryMarkup = state.success ? "✓" : '<span class="'+(state.busy ? "spin" : "")+'">⟳</span>';
    if (byId("retry").innerHTML !== retryMarkup) byId("retry").innerHTML = retryMarkup;
    byId("info").hidden = !(state.retry || state.pending || (state.busy && status.attempt > 1));
    byId("info").innerHTML = "ⓘ" + (status.state === "failed" && !state.pending ? '<small style="color:#ff8585">⚠</small>' : "");
    const parts = (p.album || "").split(" - ");
    label("reciter", parts.shift() || (p.library_scanning ? "" : "No folder selected"));
    label("recitation", parts.join(" - "));
    label("title", p.title || (p.library_scanning ? "Audios are being scanned" : p.library_scan_error || "No track selected"));
    label("scan", p.title && p.library_scanning ? "Checking for audio updates…" : "");
    byId("art").style.backgroundImage = p.artwork ? "url("+JSON.stringify("file://" + p.artwork.split("/").map(encodeURIComponent).join("/"))+")" : "";
    label("art", p.artwork ? "" : "Qur’an");
    label("play", p.playing ? "Ⅱ" : "▶");
    byId("play").setAttribute("aria-label", p.playing ? "Pause" : "Play");
    drawRepeat(byId("modeIcon").getContext("2d"),36,36,p.repeat_mode || "stop");
    byId("repeat").setAttribute("aria-label","Playback mode: "+(p.repeat_mode || "stop"));
    byId("timer").querySelector("b").textContent = p.timer_active ? "Stop timer" : "Start timer";
    const timer = time(p.timer_active ? p.timer_remaining_seconds : p.timer_duration_seconds, true);
    byId("timer").querySelector("small").textContent = p.timer_active ? timer : timer.slice(0,-3);
    const identity = JSON.stringify([p.album,p.track]);
    if (gesture && gesture !== identity) gesture = null;
    if (pending && (pending.identity !== identity || pending.id === p.seek_ack_id || Date.now() >= pending.until)) pending = null;
    seek.disabled = !p.track || !p.duration || !!p.interrupted;
    seek.max = p.duration || 0;
    if (!gesture && !pending) seek.value = p.position || 0;
    label("elapsed", time(seek.value));
    label("total", time(p.duration));
    document.querySelectorAll(".volume").forEach(button => {
        const value = (state.profiles || {})[button.dataset.profile];
        button.innerHTML = speaker(value == null ? 0 : Math.round(value * 100));
    });
}
function commitSeek() {
    const p = state.player || {};
    if (seek.disabled || gesture !== JSON.stringify([p.album,p.track])) return;
    pending = {identity:gesture, id:Date.now()+"-"+Math.random(), until:Date.now()+15000};
    gesture = null;
    api.seek(p.album,p.track,Number(seek.value),pending.id);
}
function bind() {
    for (const [id, method] of Object.entries({art:"library",metadata:"library",weather:"weather",back:"back",play:"play",
            nextTrack:"next",repeat:"repeatMode",duration:"duration",retry:"retry"}))
        byId(id).onclick = () => api[method]();
    document.querySelectorAll("[data-close]").forEach(button => button.onclick = closePopups);
    byId("weatherRefresh").onclick = () => api.refreshWeather();
    byId("libraryRefresh").onclick = () => api.refreshLibrary();
    byId("folder").onchange = () => { const selected = (state.library.albums || []).find(a => a.folder === byId("folder").value); if (selected) { state.player.album = selected.folder; renderPopups(); } };
    byId("track").onchange = () => { const a = byId("folder").value; const i = Array.from(byId("track").options).findIndex(o => o.value === byId("track").value); api.selectTrack(a,i); };
    byId("timerReset").onclick = () => { api.resetTimer(); closePopups(); };
    byId("timerSave").onclick = () => { api.setTimer(Number(byId("timerHours").value)||0, Number(byId("timerMinutes").value)||0); closePopups(); };
    byId("timer").onclick = () => {
        const p = state.player || {};
        if (!p.timer_active && !p.timer_duration_seconds) tooltip(byId("timer"), "Set the timer duration first");
        else api.timer();
    };
    const details = () => {
        const s = state.status || {};
        tooltip(byId("info"), "Attempt "+(s.attempt || 0)+" of "+(s.max_attempts || 5)+"\n"+
            (s.next_retry ? "Next attempt at "+s.next_retry.slice(11,16) : state.busy ? "Fetch in progress" : "No further attempt scheduled"));
    };
    byId("info").onmouseenter = byId("info").onclick = details;
    byId("retry").onmouseenter = () => tooltip(byId("retry"), state.busy ? "Fetching prayer times" :
        state.success ? "Prayer times updated" : state.status.state === "failed" ? "Start a new retry cycle" : "Start new attempt");
    const startSeek = () => { const p = state.player || {}; gesture = JSON.stringify([p.album,p.track]); };
    seek.onpointerdown = seek.onkeydown = startSeek;
    seek.oninput = () => label("elapsed", time(seek.value));
    seek.onchange = commitSeek;
    seek.onpointerup = seek.onkeyup = () => { if (gesture) commitSeek(); };
    seek.onpointercancel = () => { gesture = null; update(); };
    const level = byId("level");
    function closeLater() { clearTimeout(hideVolume); hideVolume = setTimeout(() => panel.hidden = true, 3000); }
    document.querySelectorAll(".volume").forEach(button => button.onclick = () => {
        profile = button.dataset.profile;
        const value = (state.profiles || {})[profile];
        if (value == null) { tooltip(button, "Volume unavailable"); return; }
        level.value = Math.round(value * 100);
        panel.firstElementChild.textContent = level.value + "%";
        panel.hidden = false;
        const rect = button.getBoundingClientRect();
        panel.style.left = Math.max(4,rect.left + (rect.width-panel.offsetWidth)/2)+"px";
        panel.style.top = Math.max(4,rect.top-panel.offsetHeight-4)+"px";
        closeLater();
    });
    level.onpointerdown = () => clearTimeout(hideVolume);
    level.onpointerup = level.onpointercancel = closeLater;
    level.oninput = () => { panel.firstElementChild.textContent = level.value+"%"; api.volume(profile, Number(level.value)); };
    document.addEventListener("pointerdown", event => {
        if (!event.target.closest(".volume,#volumePanel")) panel.hidden = true;
    });
}
drawStopwatch(byId("stopwatch").getContext("2d"),26,26);
drawMosque(byId("mosqueIcon").getContext("2d"),31,30);
document.querySelectorAll("[data-date]").forEach(canvas => {
    canvas.width = canvas.height = 32;
    drawDate(canvas.getContext("2d"),32,32,canvas.dataset.date);
});
new QWebChannel(qt.webChannelTransport, channel => {
    api = channel.objects.classic;
    bind();
    update();
    api.snapshotChanged.connect(update);
    api.ready();
});
