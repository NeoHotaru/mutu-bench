// Hidden tests for A7: the cases of upstream fix 780911d8 (test/test.js) that fail on the base.
// Copied verbatim from the upstream describe block; see guards.js for the cases that already pass on
// the base, and VALIDATION.md for the one upstream case that was trimmed.
var assert = require('assert')
var proxyaddr = require('..')

describe('proxyaddr.compile(trust) IPv4-mapped IPv6 subnets', function () {
  it('should not trust arbitrary IPv4 for a short-prefix mapped subnet', function () {
    var trust = proxyaddr.compile(['::ffff:10.0.0.0/8'])
    assert.strictEqual(trust('8.8.8.8'), false)
    assert.strictEqual(trust('203.0.113.9'), false)
    assert.strictEqual(trust('0.0.0.0'), false)
    assert.strictEqual(trust('10.0.0.1'), false)
  })

  it('should reject a mapped subnet whose prefix is below 96', function () {
    var trust = proxyaddr.compile(['::ffff:0.0.0.0/95'])
    assert.strictEqual(trust('8.8.8.8'), false)
  })

  it('should not trust IPv4 for an IPv6 subnet with zero leading bits', function () {
    var trust = proxyaddr.compile(['::/1'])
    assert.strictEqual(trust('8.8.8.8'), false)
    assert.strictEqual(trust('::ffff:8.8.8.8'), false)
    assert.strictEqual(trust('::ffff:10.0.0.1'), false)
  })

  it('should neutralize a short-prefix mapped subnet in a multi-subnet list', function () {
    var trust = proxyaddr.compile(['::ffff:10.0.0.0/8', '10.0.0.0/8'])
    assert.strictEqual(trust('10.0.0.1'), true)
    assert.strictEqual(trust('8.8.8.8'), false)
  })

  it('should not believe X-Forwarded-For from an untrusted socket peer', function () {
    var req = createReq('127.0.0.1', {
      'x-forwarded-for': '9.9.9.9'
    })
    assert.strictEqual(proxyaddr(req, ['::ffff:10.0.0.0/8']), '127.0.0.1')
  })

  it('should not trust an IPv4-mapped candidate for a short-prefix mapped subnet', function () {
    var trust = proxyaddr.compile(['::ffff:10.0.0.0/8'])
    assert.strictEqual(trust('::ffff:8.8.8.8'), false)
    assert.strictEqual(trust('::ffff:1.2.3.4'), false)
    assert.strictEqual(trust('::ffff:10.0.0.1'), false)
  })

  it('should not believe X-Forwarded-For from an untrusted IPv4-mapped socket peer', function () {
    var req = createReq('::ffff:8.8.8.8', {
      'x-forwarded-for': '9.9.9.9'
    })
    assert.strictEqual(proxyaddr(req, ['::ffff:10.0.0.0/8']), '::ffff:8.8.8.8')
  })
})

function createReq (socketAddr, headers) {
  return {
    connection: {
      remoteAddress: socketAddr
    },
    headers: headers || {}
  }
}
