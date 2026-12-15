"""Validate palette inventory, exact source extraction, and selected contrast pairs."""
import re, json
from pathlib import Path
root = Path(__file__).resolve().parents[1]
text = (root / "assets" / "palettes.css").read_text(encoding="utf-8")
source = (root / "references" / "bidar" / "themes.css").read_text(encoding="utf-8")
select = re.compile(r'html\[data-mode="(dark|light)"\]\[data-theme="([a-z-]+)"\]\s*\{([^}]+)\}')
def properties(body, prefix): return {k:v.strip() for k,v in re.findall(r'--'+prefix+r'-([a-z0-9-]+):\s*([^;]+);',body)}
def blocks(s,prefix):
    result={}
    for mode,key,body in select.findall(s):
        if (mode,key) in result: raise ValueError("duplicate selector "+mode+"/"+key)
        result[(mode,key)] = properties(body,prefix)
    return result
def lum(hex):
    n=[int(hex[i:i+2],16)/255 for i in (1,3,5)]
    n=[v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in n]
    return sum(a*b for a,b in zip(n,(.2126,.7152,.0722)))
def cr(a,b):
    x,y=sorted([lum(a),lum(b)])
    return (y+.05)/(x+.05)
original=blocks(source,'ds')
actual=blocks(text,'ca')
required=set('accent accent-solid accent-2 accent-3 solid-end gradient-primary gradient-primary-hover gradient-metric focus-ring focus-border glow mesh-1 mesh-2'.split())
names=set('indigo teal amber rose emerald slate cyrus-gold sapphire amethyst copper forest aurora'.split())
assert len(original)==12
assert set(actual)=={(mode,key) for mode in ('light','dark') for key in names}
for selector,vals in original.items():
    assert all(actual[selector].get(k)==v for k,v in vals.items()), f"Source differs: {selector}"
results=[]
for (mode,key),v in sorted(actual.items()):
    assert required<=set(v), f"Missing keys: {mode}/{key}"
    stops=[v['accent-solid']]+re.findall(r'#[0-9a-fA-F]{6}',v['gradient-primary']+' '+v['gradient-primary-hover'])
    button=min(cr(c,"#ffffff") for c in stops)
    background=["#10192e","#060a14"] if mode=="dark" else ["#ffffff","#f4f7fc"]
    link=min(cr(v["accent"],surface) for surface in background)
    assert button>=4.5 and link>=4.5, f"Insufficient contrast {mode}/{key}: {button:.2f} {link:.2f}"
    results.append({'mode':mode,'palette':key,'min_white_on_button_stops':round(button,2),'min_accent_on_resume_base':round(link,2)})
preview=(root/'examples'/'preview.html').read_text(encoding='utf-8')
assert set(re.findall(r'data-ca-palette="([a-z-]+)"',preview))==names
for name in ['adapter-hr.css','adapter-bg.css','base.css','3d.css','theme-controller.js']:
    assert (root/'assets'/name).is_file()
print(json.dumps({'status':'PASS','families':12,'combinations':len(actual),'exact_original_combinations':len(original),'min_button_contrast':min(r['min_white_on_button_stops'] for r in results),'min_accent_contrast':min(r['min_accent_on_resume_base'] for r in results),'results':results},indent=2))
