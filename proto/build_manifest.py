#!/usr/bin/env python3
"""Writes manifest.js: loads every pages/**/*.js in order (core first), then Proto.start()."""
import pathlib, json
root = pathlib.Path(__file__).resolve().parent
files = sorted(p.relative_to(root).as_posix() for p in root.glob('pages/**/*.js'))
files.sort(key=lambda f: (0 if f.startswith('pages/core/') else 1, f))
js = """(function(){var files=%s;var i=0;function next(){if(i>=files.length){Proto.start();return;}var s=document.createElement('script');s.src=files[i++];s.onload=next;s.onerror=function(){console.error('failed',s.src);next();};document.body.appendChild(s);}next();})();
""" % json.dumps(files)
(root / 'manifest.js').write_text(js)
print(len(files), 'page modules')
