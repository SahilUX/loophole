import os, re, sys, html
# Builds index.html from the screenshots: python3 make_index.py <this folder>
root = sys.argv[1]
shots = [l.split('|')[0] for l in open(os.path.join(root,'take.sh')).read().split("SHOTS='")[1].split("'")[0].strip().splitlines()]
NOTES = {('iphone','today'): 'The before, light shot of Today came out blank: it was taken before the first frame drew. The dark one shows the same page.'}
SECTION_NOTES = {'duo': 'The dark after shots on the Duo were taken before the selected iOS tab changed from amber to ink in dark mode (it is ink on every tab now, as in the iPhone shots).'}
devices = [('iphone','iPhone 17 Pro (iOS 27.2 simulator)'),('duo','iPhone Duo (iOS 27.2 simulator)'),('android','Pixel 9 (Android emulator)')]
out = ['''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Loophole: native navigation, before and after</title>
<style>
body{font:16px/1.45 system-ui,sans-serif;margin:0 auto;max-width:1400px;padding:24px;color:#111;background:#fff}
h1{font-size:32px;margin:0 0 8px}h2{margin:48px 0 8px;font-size:24px}h3{margin:28px 0 8px;font-size:17px}
p{max-width:760px;color:#555}nav a{margin-right:16px;color:#111}
.row{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;align-items:start}
figure{margin:0}figure img{width:100%;border-radius:12px;border:1px solid #ddd;display:block}
figcaption{font-size:13px;color:#555;margin-top:4px}
@media (max-width:800px){.row{grid-template-columns:repeat(2,1fr)}}
</style>
<h1>Loophole: native navigation and standard components</h1>
<p>Every page of the app in demo mode, before and after the change, in light and dark. Demo mode makes up every reading; nothing here comes from a ring. Taken with <code>take.sh</code> through the app's screenshot tour.</p>
<nav>''']
present = [(d,l) for d,l in devices if os.path.isdir(os.path.join(root,d))]
out.append(' '.join(f'<a href="#{d}">{html.escape(l)}</a>' for d,l in present)+'</nav>')
for d,label in present:
    out.append(f'<h2 id="{d}">{html.escape(label)}</h2>')
    if d in SECTION_NOTES: out.append(f'<p>{html.escape(SECTION_NOTES[d])}</p>')
    names = shots
    extra = sorted({re.sub(r'-(light|dark)\.jpg$','',f) for k in ('before','after') if os.path.isdir(os.path.join(root,d,k)) for f in os.listdir(os.path.join(root,d,k)) if f.endswith('.jpg')} - set(shots))
    for n in names + extra:
        cells=[]
        for th in ('light','dark'):
            for k in ('before','after'):
                p=f'{d}/{k}/{n}-{th}.jpg'
                if os.path.exists(os.path.join(root,p)):
                    cells.append(f'<figure><img loading="lazy" src="{p}" alt="{n}, {k}, {th}"><figcaption>{k}, {th}</figcaption></figure>')
                else:
                    cells.append(f'<figure><figcaption>{k}, {th}: not taken</figcaption></figure>')
        if all('not taken' in c for c in cells): continue
        note = NOTES.get((d,n))
        out.append(f'<h3>{html.escape(n)}</h3>'+(f'<p>{html.escape(note)}</p>' if note else '')+'<div class="row">'+''.join(cells)+'</div>')
open(os.path.join(root,'index.html'),'w').write('\n'.join(out)+'\n')
print('ok')
