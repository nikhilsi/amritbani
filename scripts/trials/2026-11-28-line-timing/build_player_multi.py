#!/usr/bin/env python3
"""Trial: a local listen-along page that plays several recordings back to back.

Usage: python3 -I build_player_multi.py <config.json> <out.html>

config.json:
{ "title_g": "...", "title_e": "...", "key": "localStorage key", "credit": "footer text",
  "tracks": [ { "label": "Ang 1", "audio": "../audio_sethi/ang_0001.mp3",
                "text": "path to BaniDB bani-shaped json", "timings": "path to timings json" } ] }
"""
import html
import json
import re
import sys

cfg = json.load(open(sys.argv[1], encoding="utf-8"))
tracks = []
for t in cfg["tracks"]:
    verses = json.load(open(t["text"], encoding="utf-8"))["verses"]
    times = json.load(open(t["timings"], encoding="utf-8"))
    assert len(verses) == len(times), t["label"]
    lines = []
    for v, tm in zip(verses, times):
        vv = v["verse"]
        en = (vv.get("translation") or {}).get("en") or {}
        roman = vv["transliteration"]["english"]
        lines.append({"g": vv["verse"]["unicode"], "r": roman, "e": en.get("ssk") or en.get("bdb") or "",
                      "s": tm["start"], "p": bool(re.search(r"\|\|\d+\|\|\s*$", roman))})
    tracks.append({"label": t["label"], "src": t["audio"], "lines": lines})

page = """<!doctype html>
<html lang="pa">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>%(title_e)s Listen Along</title>
<style>
:root { --bg: #F5F0E8; --text: #3E2C1C; --muted: #7A6552; --accent: #C17817; --lit: #FBE3BE; --card: #FFFDF8; --line: #E6DCCB; }
@media (prefers-color-scheme: dark) { :root { --bg: #1C1C2E; --text: #E8E4DC; --muted: #A89880; --accent: #D4A843; --lit: #3A3350; --card: #24243A; --line: #34344C; } }
* { box-sizing: border-box; }
body { margin: 0; background: var(--bg); color: var(--text); font-family: -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif; }
header { position: sticky; top: 0; z-index: 2; background: var(--bg); border-bottom: 1px solid var(--line); padding: 12px 16px; }
.title { display: flex; align-items: baseline; gap: 12px; flex-wrap: wrap; }
.title h1 { margin: 0; font-size: 26px; font-family: "Gurmukhi MN", "Mukta Mahee", "Noto Sans Gurmukhi", sans-serif; }
.title span { color: var(--muted); font-size: 15px; }
.title a { margin-left: auto; color: var(--accent); font-size: 14px; }
audio { width: 100%%; margin-top: 10px; }
.bar { display: flex; gap: 16px; flex-wrap: wrap; align-items: center; margin-top: 8px; font-size: 14px; color: var(--muted); }
.bar label { display: flex; gap: 6px; align-items: center; cursor: pointer; }
.speed { display: inline-flex; border: 1px solid var(--line); border-radius: 8px; overflow: hidden; }
.speed button { border: 0; background: transparent; color: var(--muted); padding: 5px 9px; font-size: 14px; cursor: pointer; }
.speed button + button { border-left: 1px solid var(--line); }
.speed button.on { background: var(--accent); color: var(--bg); }
#resume { display: none; border: 1px solid var(--accent); color: var(--accent); background: transparent; border-radius: 8px; padding: 6px 12px; font-size: 14px; cursor: pointer; }
#now { font-weight: 600; color: var(--text); }
main { max-width: 760px; margin: 0 auto; padding: 16px 16px 50vh; }
h2 { font-size: 15px; color: var(--accent); margin: 28px 0 6px; padding-top: 10px; border-top: 1px solid var(--line); letter-spacing: 0.04em; }
.ln { padding: 10px 14px; border-radius: 10px; margin: 4px 0; cursor: pointer; transition: background 0.25s; }
.ln:hover { background: var(--card); }
.ln.on { background: var(--lit); }
.ln.pauri { margin-bottom: 22px; }
.g { font-size: 24px; line-height: 1.5; font-family: "Gurmukhi MN", "Mukta Mahee", "Noto Sans Gurmukhi", sans-serif; }
.r { font-size: 16px; color: var(--muted); margin-top: 2px; }
.e { font-size: 15px; margin-top: 4px; }
body.no-r .r, body.no-e .e { display: none; }
footer { color: var(--muted); font-size: 13px; padding: 24px 0; border-top: 1px solid var(--line); margin-top: 24px; }
</style>
</head>
<body>
<header>
  <div class="title"><h1>%(title_g)s</h1><span>%(title_e)s</span><a href="index.html">All samples</a></div>
  <audio id="a" controls preload="auto"></audio>
  <div class="bar">
    <span id="now"></span>
    <button id="resume"></button>
    <span>Speed</span><span class="speed" id="sp"></span>
    <label><input type="checkbox" id="tr" checked> Roman letters</label>
    <label><input type="checkbox" id="te" checked> English</label>
    <label><input type="checkbox" id="tf" checked> Follow the voice</label>
  </div>
</header>
<main id="m"></main>
<script>
const T = %(data)s, KEY = %(key)s;
const a = document.getElementById("a"), m = document.getElementById("m"), now = document.getElementById("now");
const rows = [];
T.forEach((tr, ti) => {
  const h = document.createElement("h2"); h.textContent = tr.label; m.appendChild(h);
  rows.push([]);
  tr.lines.forEach((l, li) => {
    const d = document.createElement("div");
    d.className = "ln" + (l.p ? " pauri" : "");
    d.innerHTML = '<div class="g"></div><div class="r"></div><div class="e"></div>';
    d.children[0].textContent = l.g; d.children[1].textContent = l.r; d.children[2].textContent = l.e;
    d.onclick = () => go(ti, l.s, true);
    m.appendChild(d); rows[ti].push(d);
  });
});
const foot = document.createElement("footer"); foot.textContent = %(credit)s; m.appendChild(foot);
let ti = -1, cur = -1, lastSave = 0, rate = 1;
function load(i) {
  if (i === ti) return;
  ti = i; a.src = T[i].src; a.load(); a.playbackRate = rate; a.defaultPlaybackRate = rate;
  now.textContent = "Now: " + T[i].label;
}
function go(i, t, play) {
  load(i);
  const seek = () => { a.currentTime = t; if (play) a.play(); };
  if (a.readyState >= 1) seek(); else a.addEventListener("loadedmetadata", seek, { once: true });
}
a.addEventListener("ended", () => { if (ti + 1 < T.length) go(ti + 1, 0, true); });
function at(lines, t) {
  let lo = 0, hi = lines.length - 1, k = -1;
  while (lo <= hi) { const mid = (lo + hi) >> 1; if (lines[mid].s <= t) { k = mid; lo = mid + 1; } else hi = mid - 1; }
  return k;
}
let curRow = null;
function tick() {
  if (ti >= 0) {
    const k = at(T[ti].lines, a.currentTime);
    const row = k >= 0 ? rows[ti][k] : null;
    if (row !== curRow) {
      if (curRow) curRow.classList.remove("on");
      if (row) { row.classList.add("on"); if (document.getElementById("tf").checked && !a.paused) row.scrollIntoView({ behavior: "smooth", block: "center" }); }
      curRow = row;
    }
    if (Math.abs(a.currentTime - lastSave) > 2) {
      lastSave = a.currentTime;
      try { localStorage.setItem(KEY, JSON.stringify({ ti, t: a.currentTime })); } catch (e) {}
    }
  }
  requestAnimationFrame(tick);
}
requestAnimationFrame(tick);
document.getElementById("tr").onchange = e => document.body.classList.toggle("no-r", !e.target.checked);
document.getElementById("te").onchange = e => document.body.classList.toggle("no-e", !e.target.checked);
const RATES = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2], sp = document.getElementById("sp");
a.preservesPitch = true;
function setRate(r) {
  rate = r; a.defaultPlaybackRate = r; a.playbackRate = r;
  sp.querySelectorAll("button").forEach(b => b.classList.toggle("on", parseFloat(b.dataset.r) === r));
  try { localStorage.setItem("gurbani-speed", String(r)); } catch (e) {}
}
RATES.forEach(r => { const b = document.createElement("button"); b.dataset.r = r; b.textContent = r + "x"; b.onclick = () => setRate(r); sp.appendChild(b); });
let savedRate = 1;
try { savedRate = parseFloat(localStorage.getItem("gurbani-speed") || "1") || 1; } catch (e) {}
setRate(RATES.includes(savedRate) ? savedRate : 1);
a.addEventListener("loadedmetadata", () => { a.playbackRate = rate; });
let saved = null;
try { saved = JSON.parse(localStorage.getItem(KEY) || "null"); } catch (e) {}
const rb = document.getElementById("resume");
if (saved && (saved.ti > 0 || saved.t > 5)) {
  const k = at(T[saved.ti].lines, saved.t);
  rb.textContent = "Continue from " + T[saved.ti].label + ", line " + (k + 1);
  rb.style.display = "inline-block";
  rb.onclick = () => { go(saved.ti, saved.t, true); rb.style.display = "none"; };
}
load(0);
a.addEventListener("play", () => { rb.style.display = "none"; });
</script>
</body>
</html>
""" % {"title_g": html.escape(cfg["title_g"]), "title_e": html.escape(cfg["title_e"]),
       "data": json.dumps(tracks, ensure_ascii=False), "key": json.dumps(cfg["key"]), "credit": json.dumps(cfg["credit"])}

open(sys.argv[2], "w", encoding="utf-8").write(page)
print("wrote", sys.argv[2], "with", len(tracks), "tracks and", sum(len(t["lines"]) for t in tracks), "lines")
