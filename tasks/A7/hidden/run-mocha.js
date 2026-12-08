// Runs mocha test files through the API (no .mocharc / package.json "mocha" config from the candidate
// is loaded) and writes {passed: [titles], failed: [titles], error} to a JSON file. The human-readable
// spec output still goes to stdout.
//   node run-mocha.js <out.json> <test files...>
'use strict'
var fs = require('fs')
var path = require('path')
var out = process.argv[2]
var res = { passed: [], failed: [], error: null }
function save () { fs.writeFileSync(out, JSON.stringify(res)) }
try {
  var Mocha = require('/work/node_modules/mocha')
  var mocha = new Mocha({ reporter: 'spec', checkLeaks: true, timeout: 10000 })
  process.argv.slice(3).forEach(function (f) { mocha.addFile(path.resolve(f)) })
  var runner = mocha.run(function () { save(); process.exit(0) })
  runner.on('pass', function (t) { res.passed.push(t.fullTitle()) })
  runner.on('fail', function (t, err) {
    res.failed.push(t.fullTitle() + ' :: ' + String(err && err.message).slice(0, 200))
  })
} catch (e) {
  res.error = String(e && e.stack ? e.stack : e).slice(0, 500)
  save()
  process.exit(0)
}
