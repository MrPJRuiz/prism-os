"""Build static pages from the repository root. Publish only the output folder."""
from html import escape
from pathlib import Path
import sys

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
logo = Path("branding/logo/wild-os-mark.svg").read_text()
css = """
*{box-sizing:border-box}
html{color-scheme:dark;background:#0a1424}
body{margin:0;min-height:100vh;color:#e9f5ff;background:radial-gradient(ellipse at 80% -10%,#204675,transparent 56%),linear-gradient(145deg,#0b1d34,#0b1321 70%);font:17px/1.58 system-ui,sans-serif}
main{max-width:890px;padding:26px clamp(20px,5vw,60px) 56px;margin:auto}
header,nav,li{display:flex;align-items:center;justify-content:space-between;gap:16px;flex-wrap:wrap}
header{padding-bottom:24px;border-bottom:1px solid #38516d}
strong{display:flex;align-items:center;gap:10px;font-size:20px}svg{width:42px;height:42px}
a{color:#9cd2ff;text-underline-offset:5px}a:hover{color:white}
header a{border-radius:32px;padding:8px 18px;border:1px solid #6583a6;background:#101f32;text-decoration:none}
h1{font-size:clamp(36px,6vw,58px);letter-spacing:-.03em;line-height:1.12;margin:44px 0 15px}
h2{margin:0 0 6px;font-size:20px;line-height:1.3}
p{color:#c9d9ec;margin:0}main>p{font-size:20px;max-width:60ch}
ul{list-style:none;margin:28px 0;padding:6px 22px;border-radius:18px;background:#182c45;border:1px solid #365470}
li{padding:14px 0;border-bottom:1px solid #334963}li:last-child{border:0}
kbd{font:600 15px/1.4 system-ui;color:#b1daff;background:#0b1c30;border:1px solid #415d78;padding:4px 10px;border-radius:7px;direction:ltr}
article{display:grid;gap:24px;grid-template-columns:repeat(auto-fit,minmax(min(280px,100%),1fr))}
nav{border-top:1px solid #38516d;margin-top:34px;padding-top:20px;font-size:15px}
"""
extra = (
    [
        ("Make the desktop yours", "Open Settings → Personalisation → Background. Turn on Time of day to change the wallpaper and colours together, or pick a scene to keep it."),
        ("Install an app", "Search the Store for Linux apps. For a Windows installer, open it in Files and follow the Windows mode prompts."),
        ("Check for updates", "Go to Settings → Updates → Check now. Choose Stable for everyday use. Beta lets you try changes before they reach Stable."),
        ("Get help", "If an app stops responding, press Ctrl + Shift + Esc to open Task Manager. Search Start for Report a problem to describe what happened.")
    ], [
        ("Find your files", "Open the Z: drive in Windows to reach shared folders such as Documents and Downloads. Save there to open the same file from sysVoid OS."),
        ("Open the Windows desktop", "Go to Settings → Windows apps → Windows mode. Under Troubleshooting, choose Windows desktop. Use Ctrl + Alt + Enter again to leave full screen."),
        ("Resume Windows", "Check the Windows mode button on the taskbar. Select Resume if Windows is paused. The first launch after a shutdown can take a little longer."),
        ("If an app won’t open", "Look on the Windows desktop for a prompt waiting for your input. If the issue continues, search Start in sysVoid OS for Report a problem and include the app name.")
    ])
for line in Path(__file__).with_name('languages.txt').read_text().splitlines():
    lang,quick,mode,start,files,settings,switch,lock,install,shared,full,more=map(escape,line.split('|'))
    loc = '' if lang=='en' else lang+'/'
    for win in (False,True):
        path = loc + ('windows/' if win else '')
        other = '/guide/'+loc+('' if win else 'windows/')
        detail = 'https://help.wildos.io/'+loc+('windows-mode/guide/' if win else 'getting-started/quick-guide/')
        rows = [(shared,'Z:'), (full,'Ctrl + Alt + Enter'), (switch,'Alt + Tab')] if win else [
            (files,'Win + E'),(settings,'Win + I'),(switch,'Alt + Tab'),(lock,'Win + L')]
        cards=''.join(f'<section><h2>{escape(h)}</h2><p>{escape(p)}</p></section>' for h,p in extra[win]) if lang=='en' else ''
        keys=''.join(f'<li>{label}<kbd>{key}</kbd></li>' for label,key in rows)
        title = mode if win else quick
        html=f"""<!doctype html>
<html lang="{lang}" dir="{'rtl' if lang=='ar' else 'ltr'}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title} · sysVoid OS</title><style>{css}</style></head><body>
<main><header><strong>{logo}sysVoid OS</strong><a href="{other}">{quick if win else mode}</a></header>
<h1>{title}</h1><p>{install if win else start}</p>
<ul>{keys}</ul><article>{cards}</article>
<nav><a href="{detail}">{more} ↗</a><a href="/guide/{'windows/' if win else ''}">English</a></nav>
</main></body></html>"""
        dest = out/path
        dest.mkdir(parents=True,exist_ok=True)
        (dest/'index.html').write_text(html)
