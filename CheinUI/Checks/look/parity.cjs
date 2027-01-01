// Run from CheinUI. The checkout is read-only. No app or network services.
const path = require('node:path')
const { execFileSync } = require('node:child_process')
const fs = require('node:fs')
const mp = path.resolve(process.argv[2])
const at = name => require(path.join(mp, 'pages', name))
const { reach, inside } = at('playrun/components/run-duel/engine/reach.js')
const { choiceSkin } = at('playrun/skins/choice.js')
const city = at('play/utils/city-bg.js')
const { LOOKS, PALS } = at('playrun/core/look.js')
const scene = at('playrun/components/scene-pic/scene.js')
const pet = [], boards = [], streets = [], scenes = []
for (const width of [320, 390, 430]) for (const height of [140, 186, 230]) {
  for (const clip of 'idle walk walkr walkf walkb walkq sniff cheer sad talk poke'.split(' ')) {
    const p = inside({x: -0.2, near: 1}, height, reach('peng', clip), width, null, 1.02, 0)
    pet.push({width, height, clip, x: (1 + p.x) * width / 2, scale: p.near})
  }
}
for (const palette of PALS) {
  for (const look of LOOKS) {
    for (const [width, height, dz, dx] of [[320, 568, 0, 0], [390, 844, 0.6, -2], [430, 932, 2, 6]]) {
      const f = scene.fit(width, height), set = scene.setOf(look, palette)
      const boxes = scene.boxes(set, f).map((b, i) => {
        const d = scene.drift(set, i, f, {dz, dx})
        return [f.cx + (b.x - f.cx) * d.k + d.x, f.hor + (b.y - f.hor) * d.k, b.w * d.k, b.h * d.k]
      })
      scenes.push({look, palette, width, height, dz, dx, boxes, urls: scene.NAMES.map(n => scene.url(look, palette, n))})
    }
    const s = choiceSkin(look, palette, true)
    boards.push({look, palette, dot: s.style === 'choice-dot', mark: s.mark || s.stop, fill: s.sheet || s.grounds[1].b,
      background: s.grounds?.[0].b, foreground: s.grounds?.[0].f})
  }
  for (const index of [-1, 0, 1, 2, 3, 7]) {
    const look = {style: 'CYBER', palette}
    streets.push({palette, index, still: city.cityBgFor(look, index), loop: city.cityVideoFor(look)})
  }
}
const sr = 'Sources/L22StoryRun'
const pkg = sr + '/StoryRunLogic'
const bin = execFileSync('swift', ['build','--package-path',pkg,'--show-bin-path'], {encoding:'utf8'}).trim()
const objects = ['SRCore','SRSkins','SRQuestions'].flatMap(name => {
  const d = path.join(bin, name + '.build')
  return fs.readdirSync(d).filter(f => f.endsWith('.swift.o')).map(f => path.join(d, f))
})
const out = path.join(bin, 'LookParity')
execFileSync('swiftc', ['-use-ld=lld', '-I', path.join(bin,'Modules'), '-Xlinker','-l_FoundationICU',
  'Checks/look/main.swift', sr+'/Dice/Shared/Logic/DiceShared.swift', sr+'/Pet/Body/Logic/SRPetReach.swift',
  sr+'/Pet/Ground/Logic/SRGroundPicture.swift', ...objects, '-o', out], {stdio:'inherit'})
execFileSync(out, [], {input: JSON.stringify({pet, boards, streets, scenes}), stdio:['pipe','inherit','inherit']})
