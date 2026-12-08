// Regression guards for A7: the cases of upstream fix 780911d8 that already pass on the base. They
// check that a fix does not over-block (valid mapped subnets, plain IPv4, ordinary IPv6). A failure
// here counts as a regression, not as a missed hidden test. Copied verbatim from upstream.
var assert = require('assert')
var proxyaddr = require('..')

describe('proxyaddr.compile(trust) IPv4-mapped IPv6 subnets (unchanged behaviour)', function () {
  it('should trust the intended block when written as a /104 mapped subnet', function () {
    var trust = proxyaddr.compile(['::ffff:10.0.0.0/104'])
    assert.strictEqual(trust('10.0.0.1'), true)
    assert.strictEqual(trust('8.8.8.8'), false)
  })

  it('should behave like the plain IPv4 subnet', function () {
    var trust = proxyaddr.compile(['10.0.0.0/8'])
    assert.strictEqual(trust('10.0.0.1'), true)
    assert.strictEqual(trust('8.8.8.8'), false)
  })

  it('should treat a /96 mapped subnet as all IPv4', function () {
    var trust = proxyaddr.compile(['::ffff:0.0.0.0/96'])
    assert.strictEqual(trust('10.0.0.1'), true)
    assert.strictEqual(trust('8.8.8.8'), true)
  })

  it('should honor a /97 mapped subnet as a proper subset of IPv4', function () {
    var trust = proxyaddr.compile(['::ffff:0.0.0.0/97'])
    assert.strictEqual(trust('8.8.8.8'), true)
    assert.strictEqual(trust('120.0.0.1'), true)
    assert.strictEqual(trust('200.0.0.1'), false)
  })

  it('should leave ordinary IPv6 subnets unaffected', function () {
    var trust = proxyaddr.compile(['fc00::/7'])
    assert.strictEqual(trust('8.8.8.8'), false)
    assert.strictEqual(trust('fc00::1'), true)
  })

  it('should leave the built-in uniquelocal name unaffected', function () {
    var trust = proxyaddr.compile('uniquelocal')
    assert.strictEqual(trust('10.0.0.1'), true)
    assert.strictEqual(trust('8.8.8.8'), false)
  })

  it('should trust an IPv4-mapped candidate for a /104 mapped subnet', function () {
    var trust = proxyaddr.compile(['::ffff:10.0.0.0/104'])
    assert.strictEqual(trust('::ffff:10.0.0.1'), true)
    assert.strictEqual(trust('::ffff:8.8.8.8'), false)
  })

  it('should match a mapped candidate identically to its IPv4 form', function () {
    var trust = proxyaddr.compile(['10.0.0.0/8'])
    assert.strictEqual(trust('::ffff:10.0.0.1'), true)
    assert.strictEqual(trust('::ffff:8.8.8.8'), false)
  })

  it('should not trust native IPv6 for a valid mapped subnet', function () {
    var trust = proxyaddr.compile(['::ffff:10.0.0.0/104'])
    assert.strictEqual(trust('::1'), false)
    assert.strictEqual(trust('10.0.0.1'), true)
  })

  it('should still trust native IPv6 within an ordinary IPv6 subnet', function () {
    var trust = proxyaddr.compile(['2001:db8::/32'])
    assert.strictEqual(trust('2001:db8::1'), true)
    assert.strictEqual(trust('::1'), false)
  })
})
