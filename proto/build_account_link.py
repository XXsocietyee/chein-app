#!/usr/bin/env python3
"""Builds proto/dist/account-link.html: the phone-linking journey as ONE self-contained file for the owner's review.

Only the pages the journey needs, only their images (data URIs) and only the dictionary entries they use. The file never
touches the network: image paths are swapped for data URIs before the HTML is parsed, and a CSP blocks everything else.
Usage: python3 build_account_link.py   (does not touch the other files in dist/)
"""
import base64, json, mimetypes, pathlib, re

root = pathlib.Path(__file__).resolve().parent


def uri(p):
    mt = {'.webp': 'image/webp', '.svg': 'image/svg+xml'}.get(p.suffix) or mimetypes.guess_type(p.name)[0]
    return f'data:{mt};base64,' + base64.b64encode(p.read_bytes()).decode()


MODULES = [
    'pages/core/phone-link.js', 'pages/core/roots.js', 'pages/core/zz-bg.js', 'pages/core/zz-en.js', 'pages/core/zz-flow.js',
    'pages/core/zz-phone-link-panel.js', 'pages/clubs-a/00-shared.js',
    'pages/channel/_shared.js', 'pages/channel/chat.js',
    'pages/member/0-dt.js', 'pages/member/00-base.js', 'pages/member/account.js', 'pages/member/settings.js', 'pages/member/zz-opt.js',
    'pages/miniprogram/mp-link.js',
    'pages/ticketing-a/0-dt.js', 'pages/ticketing-a/a-common.js', 'pages/ticketing-a/checkout.js',
    'pages/topic-template/0-dt.js', 'pages/topic-template/_common.js', 'pages/topic-template/flip.js', 'pages/topic-template/native.js', 'pages/topic-template/topic.js',
]
PAGES = ['home', 'me', 'login', 'settings', 'profile-edit', 'address-list', 'address-edit', 'privacy', 'legal', 'topic-detail',
         'checkout', 'checkout-success', 'im-chat', 'mp-checkout', 'mp-profile', 'mp-home']
ASSETS = [l for l in (root / 'account-link-assets.txt').read_text().split('\n') if l and not l.startswith('#')]

assets = {p: uri(root / p) for p in ASSETS}
css = re.sub(r'url\((["\']?)(assets/[^)"\']+)\1\)', lambda m: f'url("{assets.get(m.group(2), "data:,")}")', (root / 'proto.css').read_text())
src = [(root / 'proto.js').read_text(), (root / 'data.js').read_text()]
mods = [f'/* {f} */\n' + (root / f).read_text() for f in MODULES]
mods = [re.sub(r'\.style\.backgroundImage = ([^;]+);', r'.style.backgroundImage = __fix(\1);', m) for m in mods]
raw = (root / 'i18n.js').read_text()
en = json.loads(raw[raw.index('{'):raw.rindex('}') + 1])
index = (root / 'index.html').read_text()
hay = '\n'.join(src + mods) + index
en = {k: v for k, v in en.items() if k in hay}

early = r"""
(function(){ // image paths become data URIs before the HTML is parsed, so nothing is ever requested
  var A=window.__A,NONE='data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw==';
  function fix(v){return typeof v==='string'&&v.indexOf('assets/')<0&&v.indexOf('refs/')<0?v:String(v).replace(/(?:\.\/)?((?:assets|refs)\/[\w./-]+\.(?:jpg|jpeg|png|webp|svg|gif))/g,function(m,p){if(!A[p])(window.__miss=window.__miss||{})[p]=1;return A[p]||NONE;});}
  window.__fix=fix;
  ['innerHTML','outerHTML'].forEach(function(k){var d=Object.getOwnPropertyDescriptor(Element.prototype,k);Object.defineProperty(Element.prototype,k,{configurable:true,enumerable:true,get:d.get,set:function(v){d.set.call(this,fix(v));}});});
  var ia=Element.prototype.insertAdjacentHTML;Element.prototype.insertAdjacentHTML=function(p,h){return ia.call(this,p,fix(h));};
  var sa=Element.prototype.setAttribute;Element.prototype.setAttribute=function(k,v){return sa.call(this,k,/^(src|href|style|srcset)$/.test(k)?fix(v):v);};
  var sd=Object.getOwnPropertyDescriptor(HTMLImageElement.prototype,'src');Object.defineProperty(HTMLImageElement.prototype,'src',{configurable:true,enumerable:true,get:sd.get,set:function(v){sd.set.call(this,fix(v));}});
  var td=Object.getOwnPropertyDescriptor(Node.prototype,'textContent');Object.defineProperty(HTMLStyleElement.prototype,'textContent',{configurable:true,get:td.get,set:function(v){td.set.call(this,fix(v));}});
  var rs=history.replaceState;history.replaceState=function(){try{return rs.apply(history,arguments);}catch(e){}}; // a private page host may forbid it
})();
"""
late = f"""
(function(P){{
  var keep={json.dumps(PAGES)};
  Object.keys(P.pages).forEach(function(k){{if(keep.indexOf(k)<0)delete P.pages[k];}});
  P.order=P.order.filter(function(k){{return P.pages[k];}});
  P.missingText=function(){{return P.lang()==='en'?'Not part of this file':'不在这份文件里';}};
  var deep=/^#\\/[\\w-]+/.test(location.hash);
  P.start();
  if(!deep) P.link.go('mp','mp-start','checkout');
}})(window.Proto);
"""
layout = """
.tabbar.hide{visibility:hidden}
.home-hero{min-height:874px}[data-home-down]{display:none!important}
.panel{width:372px;flex:none}#pp-phone-link{order:-1}.panel .box:has(#pp-lang){order:-2}
@media (max-width:820px){html,body{height:auto}.panel{order:-1;overflow:visible;position:static;max-height:none;width:402px;max-width:100%}}
@media (max-width:460px){body{padding:0!important}.panel{padding:16px 16px 24px;width:100%}}
"""
inner = re.search(r'<body>(.*?)</body>', index, re.S).group(1)
inner = re.sub(r'<script src="[^"]+"></script>\s*', '', inner)
phone, panel = inner[:inner.index('<aside')], inner[inner.index('<aside'):]
boxes = re.findall(r'  <div class="box.*\n', panel)
keep = [b for b in boxes if 'pp-a11y' in b or 'pp-lang' in b]
rest = [b for b in boxes if b not in keep]
fix = lambda h: re.sub(r'assets/[\w./-]+\.(?:jpg|png|webp|svg)', lambda m: assets.get(m.group(0), 'data:,'), h)
html = f"""<!doctype html>
<html lang="zh-Hans">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'">
<title>手机号绑定 Phone linking</title>
<style>
{css}{layout}</style>
</head>
<body>{fix(phone)}<aside class="panel">
{''.join(keep)}</aside>
<div hidden><div id="pp-count"></div>{''.join(rest)}</div>
<script>window.__A={json.dumps(assets)};{early}</script>
<script>
""" + '\n;\n'.join([src[0], src[1], 'window.__EN=' + json.dumps(en, ensure_ascii=False)] + mods + [late]).replace('</script', '<\\/script') + '\n</script>\n</body>\n</html>\n'
out = root / 'dist' / 'account-link.html'
out.write_text(html)
print(out.name, round(out.stat().st_size / 1e6, 2), 'MB,', len(MODULES), 'modules,', len(assets), 'images,', len(en), 'translations')
