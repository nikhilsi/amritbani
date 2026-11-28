#!/usr/bin/env python3
"""Trial: write a local listen-along page for one bani.

Usage: python3 -I build_player.py <banidb.json> <timings.json> <audio path relative to the page> <out.html>
"""
import html
import json
import re
import sys

bani_path, timings_path, audio_rel, out_path = sys.argv[1:5]
bani = json.load(open(bani_path, encoding="utf-8"))
timings = json.load(open(timings_path, encoding="utf-8"))
verses = bani["verses"]
assert len(verses) == len(timings)

lines = []
for v, t in zip(verses, timings):
    vv = v["verse"]
    en = vv["translation"]["en"]
    lines.append({
        "g": vv["verse"]["unicode"],
        "r": vv["transliteration"]["english"],
        "e": en.get("ssk") or en.get("bdb") or "",
        "s": t["start"],
        "p": bool(re.search(r"\|\|\d+\|\|\s*$", vv["transliteration"]["english"])),
    })

info = bani["baniInfo"]
title_g, title_e = info["unicode"], "Japji Sahib"
data = json.dumps(lines, ensure_ascii=False)

page = """<!doctype html>
<html lang="pa">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Japji Sahib Listen Along</title>
<style>
:root {
  --bg: #F5F0E8; --text: #3E2C1C; --muted: #7A6552; --accent: #C17817;
  --lit: #FBE3BE; --card: #FFFDF8; --line: #E6DCCB;
}
@media (prefers-color-scheme: dark) {
  :root { --bg: #1C1C2E; --text: #E8E4DC; --muted: #A89880; --accent: #D4A843;
          --lit: #3A3350; --card: #24243A; --line: #34344C; }
}
* { box-sizing: border-box; }
body { margin: 0; background: var(--bg); color: var(--text);
       font-family: -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif; }
header { position: sticky; top: 0; z-index: 2; background: var(--bg);
         border-bottom: 1px solid var(--line); padding: 12px 16px; }
.title { display: flex; align-items: baseline; gap: 12px; flex-wrap: wrap; }
.title h1 { margin: 0; font-size: 26px; font-family: "Gurmukhi MN", "Mukta Mahee", "Noto Sans Gurmukhi", sans-serif; }
.title span { color: var(--muted); font-size: 15px; }
audio { width: 100%%; margin-top: 10px; }
.bar { display: flex; gap: 16px; flex-wrap: wrap; align-items: center; margin-top: 8px; font-size: 14px; color: var(--muted); }
.bar label { display: flex; gap: 6px; align-items: center; cursor: pointer; }
.speed { display: inline-flex; border: 1px solid var(--line); border-radius: 8px; overflow: hidden; }
.speed button { border: 0; background: transparent; color: var(--muted); padding: 5px 9px; font-size: 14px; cursor: pointer; }
.speed button + button { border-left: 1px solid var(--line); }
.speed button.on { background: var(--accent); color: var(--bg); }
#resume { display: none; border: 1px solid var(--accent); color: var(--accent); background: transparent;
          border-radius: 8px; padding: 6px 12px; font-size: 14px; cursor: pointer; }
main { max-width: 760px; margin: 0 auto; padding: 16px 16px 50vh; }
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
  <div class="title"><h1>%(title_g)s</h1><span>%(title_e)s</span></div>
  <audio id="a" controls preload="auto" src="%(audio)s"></audio>
  <div class="bar">
    <button id="resume"></button>
    <span>Speed</span><span class="speed" id="sp"></span>
    <label><input type="checkbox" id="tr" checked> Roman letters</label>
    <label><input type="checkbox" id="te" checked> English</label>
    <label><input type="checkbox" id="tf" checked> Follow the voice</label>
    <span>Tap a line to play from there</span>
  </div>
</header>
<main id="m"></main>
<script>
const L = %(data)s;
const a = document.getElementById("a"), m = document.getElementById("m");
const KEY = "japji-chandan-position";
L.forEach((l, i) => {
  const d = document.createElement("div");
  d.className = "ln" + (l.p ? " pauri" : "");
  d.innerHTML = '<div class="g"></div><div class="r"></div><div class="e"></div>';
  d.children[0].textContent = l.g; d.children[1].textContent = l.r; d.children[2].textContent = l.e;
  d.onclick = () => { a.currentTime = l.s; a.play(); };
  m.appendChild(d);
});
const foot = document.createElement("footer");
foot.textContent = "Trial page, on this Mac only. Recording: Bhai Ranjeet Singh Chandan (SikhNet). Text, Roman letters and English translation: BaniDB. Line timings made by our trial from Apple's on-device recognizer.";
m.appendChild(foot);
const rows = m.querySelectorAll(".ln");
function at(t) {
  let lo = 0, hi = L.length - 1, k = -1;
  while (lo <= hi) { const mid = (lo + hi) >> 1; if (L[mid].s <= t) { k = mid; lo = mid + 1; } else hi = mid - 1; }
  return k;
}
let cur = -1, lastSave = 0;
function tick() {
  const k = at(a.currentTime);
  if (k !== cur) {
    if (cur >= 0) rows[cur].classList.remove("on");
    if (k >= 0) {
      rows[k].classList.add("on");
      if (document.getElementById("tf").checked && !a.paused) rows[k].scrollIntoView({ behavior: "smooth", block: "center" });
    }
    cur = k;
  }
  if (Math.abs(a.currentTime - lastSave) > 2) {
    lastSave = a.currentTime;
    try { localStorage.setItem(KEY, String(a.currentTime)); } catch (e) {}
  }
  requestAnimationFrame(tick);
}
requestAnimationFrame(tick);
document.getElementById("tr").onchange = e => document.body.classList.toggle("no-r", !e.target.checked);
document.getElementById("te").onchange = e => document.body.classList.toggle("no-e", !e.target.checked);
let saved = 0;
try { saved = parseFloat(localStorage.getItem(KEY) || "0") || 0; } catch (e) {}
const rb = document.getElementById("resume");
if (saved > 5) {
  const k = at(saved);
  rb.textContent = "Continue from line " + (k + 1);
  rb.style.display = "inline-block";
  rb.onclick = () => { a.currentTime = saved; a.play(); rb.style.display = "none"; };
}
a.addEventListener("play", () => { rb.style.display = "none"; });
// Speed: the voice keeps its natural pitch at every speed. The choice is remembered.
const RATES = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2], SPEED_KEY = "gurbani-speed", sp = document.getElementById("sp");
a.preservesPitch = true;
function setRate(r) {
  a.defaultPlaybackRate = r; a.playbackRate = r;
  sp.querySelectorAll("button").forEach(b => b.classList.toggle("on", parseFloat(b.dataset.r) === r));
  try { localStorage.setItem(SPEED_KEY, String(r)); } catch (e) {}
}
RATES.forEach(r => {
  const b = document.createElement("button");
  b.dataset.r = r; b.textContent = r + "x";
  b.onclick = () => setRate(r);
  sp.appendChild(b);
});
let savedRate = 1;
try { savedRate = parseFloat(localStorage.getItem(SPEED_KEY) || "1") || 1; } catch (e) {}
setRate(RATES.includes(savedRate) ? savedRate : 1);
a.addEventListener("loadedmetadata", () => { a.playbackRate = a.defaultPlaybackRate; });
</script>
</body>
</html>
""" % {"title_g": html.escape(title_g), "title_e": html.escape(title_e), "audio": html.escape(audio_rel),
       "data": data}

open(out_path, "w", encoding="utf-8").write(page)
print("wrote", out_path, "with", len(lines), "lines")
