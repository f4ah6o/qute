const assert = require('node:assert/strict')
const { execFileSync } = require('node:child_process')

if (!process.argv[2]) {
  console.error('usage: node compare.cjs <generated-p1-binary>')
  process.exit(2)
}

function mix(a, b, n) {
  const x = (a + b) | 0
  return (x << n) | (x >>> -n)
}

const inputs = []
const expected = []
function addCase(a, b, n) {
  inputs.push([a, b, n].join(' '))
  expected.push(mix(a, b, n))
}

const edges = [
  -2147483648, -2147483647, -33, -32, -31, -1, 0,
  1, 30, 31, 32, 33, 2147483646, 2147483647,
]
for (const a of edges)
  for (const b of edges)
    for (const n of edges) addCase(a, b, n)

let seed = 0x12345678
function next() {
  seed ^= seed << 13
  seed ^= seed >>> 17
  seed ^= seed << 5
  return seed | 0
}
for (let i = 0; i < 100000; ++i) addCase(next(), next(), next())

const lines = execFileSync(process.argv[2], {
  encoding: 'utf8',
  input: inputs.join('\n') + '\n',
  maxBuffer: 8 * 1024 * 1024,
}).trimEnd().split('\n')
assert.equal(lines.length, expected.length)
for (const [i, value] of expected.entries()) {
  assert.equal(lines[i], String(value), 'generated qute_fn_0 input ' + inputs[i])
}
console.log('PASS: ' + lines.length + ' integer cases (MoonBit P1 generated C11)')
