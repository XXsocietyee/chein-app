#!/usr/bin/env python3
"""Bundle the prototype into dist/: index.html (all CSS + JS inline), assets.js and refs.js (images as data URIs).

Pages keep using plain paths like 'assets/clubs-a/x.jpg' or 'refs/A01.jpg'; a small runtime resolver swaps them for
the inlined data URIs as nodes appear (img src, srcset, inline background images). CSS url(assets/...) literals are
replaced at build time. Usage: python3 build_bundle.py  → dist/{index.html,assets.js,refs.js}
"""
import base64, json, mimetypes, pathlib, re

root = pathlib.Path(__file__).resolve().parent
dist = root / 'dist'
dist.mkdir(exist_ok=True)
MIME = {'.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.png': 'image/png', '.webp': 'image/webp', '.svg': 'image/svg+xml', '.gif': 'image/gif', '.mp3': 'audio/mpeg', '.json': 'application/json'}


def uri(p):
    mt = MIME.get(p.suffix.lower()) or mimetypes.guess_type(p.name)[0] or 'application/octet-stream'
    return f'data:{mt};base64,' + base64.b64encode(p.read_bytes()).decode()


def table(folder):
    out = {}
    for p in sorted((root / folder).rglob('*')):
        if p.is_file() and not p.name.startswith('.'):
            out[p.relative_to(root).as_posix()] = uri(p)
    return out


assets = table('assets')
refs = table('refs')
(dist / 'assets.js').write_text('window.__A=Object.assign(window.__A||{},' + json.dumps(assets) + ');window.__resolveAll&&window.__resolveAll();\n')
(dist / 'refs.js').write_text('window.__A=Object.assign(window.__A||{},' + json.dumps(refs) + ');window.__resolveAll&&window.__resolveAll();\n')

css = (root / 'proto.css').read_text()
css = re.sub(r'url\((["\']?)(assets/[^)"\']+)\1\)', lambda m: f'url("{assets.get(m.group(2), m.group(2))}")', css)

pages = sorted(p.relative_to(root).as_posix() for p in root.glob('pages/**/*.js'))
# Files that must load after every other file of their folder (their names do not sort last).
LOAD_LAST = {'pages/channel/zz-city-lobby.js'}
pages.sort(key=lambda f: (0 if f.startswith('pages/core/') else 1, f.rsplit('/', 1)[0] + '/\uffff' + f.rsplit('/', 1)[1] if f in LOAD_LAST else f))
scripts = [(root / 'proto.js').read_text(), (root / 'data.js').read_text()] + ([(root / 'i18n.js').read_text()] if (root / 'i18n.js').exists() else []) + [f'/* {f} */\n' + (root / f).read_text() for f in pages]

resolver = r"""
(function(){
  var A=function(){return window.__A||{};};
  function fix(v){ if(!v) return v; var a=A(); return v.replace(/(?:\.\/)?((?:assets|refs)\/[^"')\s,]+)/g,function(m,p){return a[p]||m;}); }
  function fixEl(el){
    if(el.nodeType!==1) return;
    var list=[el].concat(Array.prototype.slice.call(el.querySelectorAll('[src],[srcset],[style],image,use')));
    list.forEach(function(n){
      ['src','srcset','href','xlink:href'].forEach(function(at){var v=n.getAttribute&&n.getAttribute(at); if(v&&/(assets|refs)\//.test(v)&&v.indexOf('data:')!==0){var f=fix(v); if(f!==v) n.setAttribute(at,f);}});
      var s=n.getAttribute&&n.getAttribute('style'); if(s&&/(assets|refs)\//.test(s)){var fs=fix(s); if(fs!==s) n.setAttribute('style',fs);}
    });
  }
  window.__resolveAll=function(){fixEl(document.body);};
  new MutationObserver(function(ms){ms.forEach(function(m){ if(m.type==='attributes') fixEl(m.target); m.addedNodes&&Array.prototype.forEach.call(m.addedNodes,fixEl); });})
    .observe(document.documentElement,{subtree:true,childList:true,attributes:true,attributeFilter:['src','srcset','style','href']});
  var _Image=window.Image; // canvas/game code that loads Image() objects by path
  window.Image=function(w,h){var im=new _Image(w,h); var d=Object.getOwnPropertyDescriptor(HTMLImageElement.prototype,'src');
    Object.defineProperty(im,'src',{get:function(){return d.get.call(im);},set:function(v){d.set.call(im,fix(String(v)));}}); return im;};
  window.__assetURL=function(p){return A()[p]||p;};
})();
"""

body = (root / 'index.html').read_text()
m = re.search(r'<body>(.*?)</body>', body, re.S)
inner = m.group(1)
inner = re.sub(r'<script src="[^"]+"></script>\s*', '', inner)
title = re.search(r'<title>.*?</title>', body).group(0)
html = (f'{title}\n<meta name="claude:viewport-fit-sides" content="cover">\n<style>\n{css}\n</style>\n'
        + inner
        + f'\n<script>{resolver}</script>\n<script src="assets.js"></script>\n<script src="refs.js"></script>\n'
        + '<script>\n' + '\n;\n'.join(scripts) + '\n;Proto.start();\n</script>\n')
(dist / 'index.html').write_text(html)
for f in ('index.html', 'assets.js', 'refs.js'):
    print(f, round((dist / f).stat().st_size / 1e6, 2), 'MB')
print(len(pages), 'page modules,', len(assets), 'assets,', len(refs), 'refs')
