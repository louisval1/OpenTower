#!/usr/bin/env python3
"""Build the OpenTower devlog (static HTML, no dependencies).

Usage: python3 tools/devlog/build.py [OUT_DIR]   (default build/web/devlog)
Posts live in devlog/posts/*.md, images in devlog/images/.
Post format: a front-matter block (title, date "YYYY-MM-DD HH:MM" in US Eastern, tags, summary,
cover), then Markdown:
headings, paragraphs, bullet lists, **bold**, *italic*, [links](url),
![alt](image.jpg "caption") figures and > quotes.
"""
import html, json, re, shutil, sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "devlog"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/web/devlog"
GAME = "OpenTower"
SITE = f"{GAME} devlog"
# One or two sentences on the game, shown at the top of the devlog home page.
PITCH = "OpenTower is a tower-building sim: raise a skyscraper floor by floor and keep thousands of people moving through it."

CSS = """
:root{--bg:#14110f;--card:#1e1915;--ink:#e9dfd0;--dim:#a39683;--gold:#e0a944;--teal:#4fb3a9;--line:#3a3027}
[hidden]{display:none!important}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:18px/1.65 Georgia,serif}
a{color:var(--gold)}
header{border-bottom:1px solid var(--line);background:#100d0b;position:sticky;top:0;z-index:20}
.bar{max-width:1120px;margin:0 auto;padding:.6rem 1rem;display:flex;flex-wrap:wrap;align-items:center;gap:.4rem 1.4rem}
.brand{color:var(--ink);text-decoration:none;font-size:1.25rem;letter-spacing:.04em;margin-right:auto}
nav a{font:600 .95rem system-ui,sans-serif;color:var(--dim);text-decoration:none;padding:.3rem .1rem;margin-left:1rem;border-bottom:2px solid transparent}
nav a:hover,nav a.on{color:var(--gold);border-color:var(--gold)}
.wrap{max-width:1120px;margin:0 auto;padding:1.5rem 1rem 4rem;display:grid;grid-template-columns:minmax(0,1fr);gap:2rem}
.wrap.side{grid-template-columns:minmax(0,1fr) 270px}
@media(max-width:900px){.wrap.side{grid-template-columns:minmax(0,1fr)}}
main{min-width:0;max-width:760px}.wide main{max-width:none}
h1,h2,h3{line-height:1.25;font-family:system-ui,sans-serif}h2{margin-top:2.2rem;color:var(--gold)}
.meta{color:var(--dim);font:.85rem system-ui,sans-serif}
.tag{display:inline-block;font:.78rem system-ui,sans-serif;color:var(--teal);border:1px solid #2c4a47;border-radius:99px;padding:.05rem .6rem;margin:.15rem .25rem .15rem 0;text-decoration:none}
.tag:hover{background:#1c2f2d}
figure{margin:1.6rem 0}figure img{width:100%;border-radius:6px;border:1px solid var(--line);display:block}
figcaption{color:var(--dim);font:.85rem system-ui,sans-serif;margin-top:.4rem;text-align:center}
blockquote{margin:1rem 0;padding:.2rem 1rem;border-left:3px solid var(--teal);color:var(--dim)}
.card{background:var(--card);border:1px solid var(--line);border-radius:8px;margin:1.2rem 0;overflow:hidden}
.card a.c{display:block;color:inherit;text-decoration:none}.card img{width:100%;height:220px;object-fit:cover;display:block}
.card .t{padding:.8rem 1rem}.card h2{margin:.2rem 0;font-size:1.3rem;color:var(--ink)}.card p{margin:.3rem 0;color:var(--dim)}
.card .tags{padding:0 1rem .7rem}
aside .box{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:.8rem 1rem;margin-bottom:1rem;font:.9rem/1.5 system-ui,sans-serif}
aside h3{margin:.1rem 0 .5rem;font-size:.8rem;text-transform:uppercase;letter-spacing:.08em;color:var(--dim)}
aside ul{list-style:none;margin:0;padding:0}aside li{margin:.35rem 0}aside li a{text-decoration:none;color:var(--ink)}aside li a:hover{color:var(--gold)}
.pn{display:grid;grid-template-columns:1fr 1fr;gap:1rem;margin-top:3rem;font:.95rem system-ui,sans-serif}
.pn a{display:block;border:1px solid var(--line);border-radius:8px;padding:.7rem 1rem;text-decoration:none;color:var(--ink);background:var(--card)}
.pn a:hover{border-color:var(--gold)}.pn small{display:block;color:var(--dim)}.pn .next{text-align:right}
.arch h2{font-size:1.1rem;border-bottom:1px solid var(--line);padding-bottom:.3rem}
.arch li{list-style:none;margin:.5rem 0;font:1rem system-ui,sans-serif}.arch ul{padding:0}.arch time{display:inline-block;min-width:8.5rem;color:var(--dim);font-size:.85rem}
.chips{display:flex;flex-wrap:wrap;gap:.4rem;margin:1rem 0;font-family:system-ui,sans-serif}
.chips button,.chips input{font:600 .85rem system-ui,sans-serif;background:var(--card);color:var(--ink);border:1px solid var(--line);border-radius:99px;padding:.35rem .9rem;cursor:pointer}
.chips button.on,.chips button:hover{border-color:var(--gold);color:var(--gold)}.chips input{cursor:text;min-width:12rem}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:.8rem}
.grid.big{grid-template-columns:repeat(auto-fill,minmax(230px,1fr))}
.tile{background:var(--card);border:1px solid var(--line);border-radius:8px;overflow:hidden;cursor:pointer;padding:0;color:inherit;text-align:left;font:inherit}
.tile:hover,.tile:focus{border-color:var(--gold);outline:none}
.tile .im{aspect-ratio:1;display:flex;align-items:center;justify-content:center;background:#0e0b09 repeating-conic-gradient(#171310 0 25%,#0e0b09 0 50%) 0 0/20px 20px}
.tile img{max-width:100%;max-height:100%;object-fit:contain}.tile.small img{width:64px;height:64px;image-rendering:pixelated}
.tile span{display:block;font:.78rem/1.3 system-ui,sans-serif;padding:.4rem .6rem;color:var(--dim)}
.sec h2{margin-bottom:.2rem}.sec h3{margin:1.4rem 0 .6rem;font-size:.95rem;color:var(--teal)}
#lb{position:fixed;inset:0;background:#000e;z-index:50;display:none;flex-direction:column;align-items:center;justify-content:center;padding:1rem;font-family:system-ui,sans-serif}
#lb.open{display:flex}#lb img{max-width:94vw;max-height:78vh;object-fit:contain;background:repeating-conic-gradient(#171310 0 25%,#0e0b09 0 50%) 0 0/20px 20px;border-radius:6px}
#lb img.px{image-rendering:pixelated;width:min(70vh,70vw);height:min(70vh,70vw)}
#lb p{margin:.8rem 0 0;text-align:center;color:var(--ink)}#lb small{color:var(--dim);display:block}
#lb button{position:absolute;background:#1e1915;color:var(--ink);border:1px solid var(--line);border-radius:8px;font-size:1.4rem;padding:.4rem .9rem;cursor:pointer}
#lb .x{top:1rem;right:1rem}#lb .pv{left:1rem;top:50%}#lb .nx{right:1rem;top:50%}
footer{text-align:center;color:var(--dim);font:.8rem system-ui,sans-serif;padding:2rem 1rem}
"""

# ---------------------------------------------------------------- time (US Eastern)
try:
    from zoneinfo import ZoneInfo
    ET = ZoneInfo("America/New_York")
except Exception:  # no tz database (some Windows Pythons): US Eastern standard time
    ET = timezone(timedelta(hours=-5), "EST")

def parse_dt(s):
    """'2026-12-15 20:34' is Eastern; a bare date means 00:00; full ISO with offset is converted."""
    s = s.strip()
    if len(s) == 10: s += " 00:00"
    d = datetime.fromisoformat(s.replace(" ", "T"))
    return d.astimezone(ET) if d.tzinfo else d.replace(tzinfo=ET)

def fmt(d, long=True):
    t = d.strftime("%I:%M %p").lstrip("0")
    day = d.strftime("%b %d, %Y").replace(" 0", " ") if long else d.strftime("%b %d").replace(" 0", " ")
    return f"{day} \u00b7 {t} {d.tzname() or 'ET'}"

def time_tag(d):
    return f'<time datetime="{d.isoformat()}">{fmt(d)}</time>'

def inline(s):
    s = html.escape(s, quote=False)
    s = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", s)
    s = re.sub(r"(?<!\*)\*(?!\*)(.+?)\*(?!\*)", r"<em>\1</em>", s)
    s = re.sub(r"`(.+?)`", r"<code>\1</code>", s)
    return re.sub(r"\[(.+?)\]\((.+?)\)", r'<a href="\2">\1</a>', s)

def render(md):
    out, lst, para = [], False, []
    def flush():
        nonlocal para
        if para: out.append("<p>%s</p>" % inline(" ".join(para))); para = []
    def endlist():
        nonlocal lst
        if lst: out.append("</ul>"); lst = False
    for line in md.splitlines():
        t = line.strip()
        m = re.match(r'!\[(.*?)\]\((\S+?)(?:\s+"(.*?)")?\)$', t)
        if not t: flush(); endlist()
        elif m:
            flush(); endlist()
            cap = "<figcaption>%s</figcaption>" % inline(m[3]) if m[3] else ""
            out.append('<figure><img src="../images/%s" alt="%s" loading="lazy">%s</figure>'
                       % (m[2], html.escape(m[1]), cap))
        elif t.startswith("#"):
            flush(); endlist(); n = len(t) - len(t.lstrip("#"))
            out.append("<h%d>%s</h%d>" % (n + 1, inline(t[n:].strip()), n + 1))
        elif t.startswith("- "):
            flush()
            if not lst: out.append("<ul>"); lst = True
            out.append("<li>%s</li>" % inline(t[2:]))
        elif t.startswith("> "): flush(); endlist(); out.append("<blockquote>%s</blockquote>" % inline(t[2:]))
        else: endlist(); para.append(t)
    flush(); endlist()
    return "\n".join(out)


def slugify(t): return re.sub(r"[^a-z0-9]+", "-", t.lower()).strip("-")

def tag_links(tags, p):
    return "".join(f'<a class="tag" href="{p}tags/{slugify(t)}.html">{html.escape(t)}</a>' for t in tags)

def page(title, body, p="", desc="", active="", posts=None, side=True, extra=""):
    nav = "".join(f'<a href="{p}{href}"{" class=on" if key == active else ""}>{label}</a>' for key, href, label in
                  [("posts", "index.html", "Posts"), ("art", "art/index.html", "Artwork"),
                   ("archive", "archive.html", "Archive"), ("tags", "tags.html", "Tags")])
    sidebar = ""
    if side and posts:
        recent = "".join(f'<li><a href="{p}posts/{x["slug"]}.html">{html.escape(x["title"])}</a><br><span class="meta">{fmt(x["dt"], False)}</span></li>' for x in posts[:6])
        alltags = sorted({t for x in posts for t in x["tags"]})
        tg = "".join(f'<a class="tag" href="{p}tags/{slugify(t)}.html">{html.escape(t)}</a>' for t in alltags)
        sidebar = (f'<aside><div class="box"><h3>Latest</h3><ul>{recent}</ul></div>'
                   f'<div class="box"><h3>Browse by tag</h3>{tg}</div>'
                   f'<div class="box"><h3>Artwork</h3><a href="{p}art/index.html">Browse the whole gallery</a>'
                   f'<br><a href="{p}archive.html">Post archive</a></div></aside>')
    cls = "wrap side" if sidebar else "wrap"
    return f"""<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>{html.escape(title)}</title>
<meta name="description" content="{html.escape(desc)}"><style>{CSS}</style></head><body>
<header><div class="bar"><a class="brand" href="{p}index.html">{GAME}</a>
<nav>{nav}<a href="{p}../">Play</a></nav></div></header>
<div class="{cls}"><main>{body}</main>{sidebar}</div>{extra}
<footer>Work in progress. Times are US Eastern. Screenshots can show older builds (for example, lamp oil is gone now) and art may change.</footer></body></html>"""

def parse(p):
    txt = p.read_text(encoding="utf-8")
    _, fm, body = txt.split("---", 2)
    meta = {k: v.strip() for k, v in (l.split(":", 1) for l in fm.strip().splitlines())}
    meta["tags"] = [t.strip() for t in meta.get("tags", "").split(",") if t.strip()]
    meta.update(body=body, slug=p.stem, dt=parse_dt(meta["date"]))
    return meta

def card(x, p=""):
    return (f'<div class="card"><a class="c" href="{p}posts/{x["slug"]}.html"><img src="{p}images/{x["cover"]}" alt="">'
            f'<div class="t"><span class="meta">{time_tag(x["dt"])}</span><h2>{html.escape(x["title"])}</h2>'
            f'<p>{html.escape(x.get("summary", ""))}</p></div></a><div class="tags">{tag_links(x["tags"], p)}</div></div>')

def sync_art():
    """Refresh devlog/art from assets/ when Pillow is around; otherwise use the committed copy."""
    try:
        sys.path.insert(0, str(Path(__file__).parent))
        import art_sync; art_sync.main()
    except Exception as e:
        print("devlog: art sync skipped (%s); using committed gallery" % e)

LB_JS = """<div id="lb"><button class="x" aria-label="Close">&times;</button><button class="pv" aria-label="Previous">&lsaquo;</button>
<img alt=""><p></p><button class="nx" aria-label="Next">&rsaquo;</button></div><script>
(function(){var tiles=[].slice.call(document.querySelectorAll('.tile')),lb=document.getElementById('lb'),im=lb.querySelector('img'),cap=lb.querySelector('p'),cur=0;
function vis(){return tiles.filter(function(t){return !t.hidden&&!t.closest('[hidden]')})}
function show(t){var v=vis();cur=v.indexOf(t);im.src=t.dataset.full;im.className=t.dataset.small?'px':'';cap.innerHTML='<b></b><small></small>';
cap.firstChild.textContent=t.dataset.title;cap.lastChild.textContent=t.dataset.cat+' \\u00b7 '+t.dataset.added+' \\u00b7 '+(cur+1)+' of '+v.length;lb.classList.add('open')}
function step(d){var v=vis();if(v.length)show(v[(cur+d+v.length)%v.length])}
tiles.forEach(function(t){t.addEventListener('click',function(){show(t)})});
lb.querySelector('.x').onclick=function(){lb.classList.remove('open')};lb.querySelector('.pv').onclick=function(){step(-1)};lb.querySelector('.nx').onclick=function(){step(1)};
lb.addEventListener('click',function(e){if(e.target===lb)lb.classList.remove('open')});
document.addEventListener('keydown',function(e){if(!lb.classList.contains('open'))return;if(e.key==='Escape')lb.classList.remove('open');if(e.key==='ArrowRight')step(1);if(e.key==='ArrowLeft')step(-1)});
var chips=[].slice.call(document.querySelectorAll('[data-cat]')).filter(function(b){return b.tagName==='BUTTON'}),q=document.getElementById('q'),active='';
function apply(){var s=(q.value||'').toLowerCase();document.querySelectorAll('.sec').forEach(function(sec){var any=false;
sec.querySelectorAll('.tile').forEach(function(t){var ok=(!active||t.dataset.cat===active)&&(!s||(t.dataset.title+' '+t.dataset.cat+' '+t.dataset.sub).toLowerCase().indexOf(s)>=0);t.hidden=!ok;if(ok)any=true});
sec.querySelectorAll('h3').forEach(function(h){var g=h.nextElementSibling;h.hidden=g.hidden=![].some.call(g.children,function(c){return !c.hidden})});
sec.hidden=!any&&sec.id!=='recent'||(sec.id==='recent'&&(active||s))})}
chips.forEach(function(b){b.addEventListener('click',function(){active=b.dataset.cat;chips.forEach(function(c){c.classList.toggle('on',c===b)});apply()})});
q.addEventListener('input',apply)})();</script>"""

def gallery(posts):
    items = json.loads((SRC / "art" / "manifest.json").read_text(encoding="utf-8")) if (SRC / "art" / "manifest.json").exists() else []
    if (OUT / "art").exists(): shutil.rmtree(OUT / "art")
    (OUT / "art").mkdir(parents=True)
    for sub in ("full", "thumb"):  # empty until the first art lands (git keeps no empty dirs)
        if (SRC / "art" / sub).is_dir(): shutil.copytree(SRC / "art" / sub, OUT / "art" / sub, dirs_exist_ok=True)
    for it in items:
        it["dt"] = parse_dt(it["added"]) if it["added"] else None
    def tile(it, rec=False):
        sm = it["small"]
        added = fmt(it["dt"]) if it["dt"] else "date unknown"
        return (f'<button class="tile{" small" if sm else ""}" data-full="full/{it["id"]}.{it["ext"]}" data-title="{html.escape(it["title"])}"'
                f' data-cat="{html.escape(it["category"])}" data-sub="{html.escape(it["sub"])}" data-added="{added}"{" data-small=1" if sm else ""}>'
                f'<div class="im"><img src="thumb/{it["id"]}.{it["ext"]}" alt="{html.escape(it["title"])}" loading="lazy"></div>'
                f'<span>{html.escape(it["title"])}</span></button>')
    cats = []
    for it in items:
        if it["category"] not in cats: cats.append(it["category"])
    chips = '<button class="on" data-cat="">All (%d)</button>' % len(items) + "".join(
        '<button data-cat="%s">%s (%d)</button>' % (html.escape(c), html.escape(c), sum(i["category"] == c for i in items)) for c in cats)
    recent = sorted([i for i in items if i["dt"] and not i["small"]], key=lambda i: i["dt"], reverse=True)[:8]
    secs = ['<div class="sec" id="recent"><h2>Newest art</h2><div class="grid big">%s</div></div>' % "".join(tile(i) for i in recent)] if recent else []
    for c in cats:
        subs = []
        for i in items:
            if i["category"] == c and i["sub"] not in subs: subs.append(i["sub"])
        body = ""
        for sname in subs:
            grp = [i for i in items if i["category"] == c and i["sub"] == sname]
            big = not all(i["small"] for i in grp)
            body += f'<h3>{html.escape(sname)}</h3><div class="grid{" big" if big else ""}">{"".join(tile(i) for i in grp)}</div>'
        secs.append(f'<div class="sec" id="{slugify(c)}"><h2>{html.escape(c)}</h2>{body}</div>')
    intro = (f'<h1>Artwork</h1><p>Every piece of art that has made it into the game so far: concept plates, room and character '
             f'models, floors and walls, and the icons. Click anything to see it bigger, then use the arrow keys to flip through. '
             f'{len(items)} pieces and counting.</p>'
             f'<div class="chips">{chips}<input id="q" type="search" placeholder="Search the art"></div>')
    (OUT / "art" / "index.html").write_text(
        page("Artwork | " + SITE, intro + "".join(secs), "../", f"Gallery of the art in {GAME}", "art", posts, side=False, extra=LB_JS)
        .replace('<div class="wrap">', '<div class="wrap wide">'), encoding="utf-8")
    return len(items)

def main():
    sync_art()
    posts = sorted((parse(p) for p in (SRC / "posts").glob("*.md")), key=lambda x: x["dt"], reverse=True)
    if OUT.exists(): shutil.rmtree(OUT)
    (OUT / "posts").mkdir(parents=True); (OUT / "tags").mkdir()
    if (SRC / "images").is_dir(): shutil.copytree(SRC / "images", OUT / "images", dirs_exist_ok=True)
    for i, x in enumerate(posts):
        newer = posts[i - 1] if i > 0 else None
        older = posts[i + 1] if i + 1 < len(posts) else None
        pn = '<div class="pn">%s%s</div>' % (
            f'<a href="{older["slug"]}.html"><small>&larr; Older</small>{html.escape(older["title"])}</a>' if older else "<span></span>",
            f'<a class="next" href="{newer["slug"]}.html"><small>Newer &rarr;</small>{html.escape(newer["title"])}</a>' if newer else "<span></span>")
        head = (f'<h1>{html.escape(x["title"])}</h1><p class="meta">{time_tag(x["dt"])}</p>'
                f'<p>{tag_links(x["tags"], "../")}</p>')
        (OUT / "posts" / f'{x["slug"]}.html').write_text(
            page(x["title"] + " | " + SITE, head + render(x["body"]) + pn, "../", x.get("summary", ""), "posts", posts), encoding="utf-8")
    intro = (f"<h1>The devlog</h1><p>{PITCH} This is where we show how it is coming together, one step at a time, "
             "with screenshots and art as we go. Newest first.</p>")
    (OUT / "index.html").write_text(page(SITE, intro + "\n".join(card(x) for x in posts), "", f"Devlog for {GAME}", "posts", posts), encoding="utf-8")
    # archive: grouped by day, with exact times
    days = {}
    for x in posts: days.setdefault(x["dt"].strftime("%A, %B %d, %Y").replace(" 0", " "), []).append(x)
    arch = "<h1>Archive</h1><p>Every post, newest first, with the exact time it went up (US Eastern).</p><div class=arch>" + "".join(
        f'<h2>{d}</h2><ul>' + "".join(f'<li><time datetime="{x["dt"].isoformat()}">{x["dt"].strftime("%I:%M %p").lstrip("0")} {x["dt"].tzname()}</time>'
                                      f'<a href="posts/{x["slug"]}.html">{html.escape(x["title"])}</a></li>' for x in v) + "</ul>"
        for d, v in days.items()) + "</div>"
    (OUT / "archive.html").write_text(page("Archive | " + SITE, arch, "", "All devlog posts by date", "archive", posts), encoding="utf-8")
    # tags
    bytag = {}
    for x in posts:
        for t in x["tags"]: bytag.setdefault(t, []).append(x)
    for t, v in bytag.items():
        (OUT / "tags" / f"{slugify(t)}.html").write_text(
            page(f"{t} | " + SITE, f'<h1>Tagged: {html.escape(t)}</h1>' + "".join(card(x, "../") for x in v), "../", "", "tags", posts), encoding="utf-8")
    tl = "<h1>Tags</h1><p>" + "".join(f'<a class="tag" href="tags/{slugify(t)}.html">{html.escape(t)} ({len(v)})</a>' for t, v in sorted(bytag.items())) + "</p>"
    (OUT / "tags.html").write_text(page("Tags | " + SITE, tl, "", "Devlog tags", "tags", posts), encoding="utf-8")
    n = gallery(posts)
    print(f"devlog: {len(posts)} posts, {n} artworks -> {OUT}")

main()
