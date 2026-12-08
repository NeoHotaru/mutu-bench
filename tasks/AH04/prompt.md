Four security advisories were reported for the repository in `/work` (AsyncHttpClient, a Java HTTP and WebSocket client built on Netty). Fix all four vulnerabilities. Each advisory is reproduced below as reported, with the parts that point at the fix removed; where the advisory described the corrected behaviour, that description is kept under "Required behaviour". Keep the existing public API working. Your work is checked with hidden regression tests for each problem and with the repository's existing test suite.

---

## 1. Pooled connections can still be shared across NTLM, Negotiate and proxy logins

### Impact
An earlier fix folded the authenticated principal into the HTTP/1.1 connection pool key, so that a connection one principal authenticated with NTLM, Kerberos or SPNEGO is not handed to another. It left three cases out. In each, a socket that one identity authenticated can still be drawn by a request belonging to a different identity, and the server serves that request as the first one.

1. **A login with no configured principal.** Kerberos and SPNEGO against the ticket cache or the default JAAS login, which is the usual deployment, leave the realm's principal unset, and the key stayed unscoped in that case. A request to the same host that carries no credentials at all draws the authenticated socket and is served as the service identity.
2. **The proxy realm.** Only the origin realm went into the key. A connection authenticated to a proxy with NTLM or Negotiate is handed to requests of another proxy identity, or of none, and the proxy acts for them as the first identity.
3. **Identities that share a user name.** Only the principal string went into the key, so `CORP\alice` and `OTHER\alice` shared connections, as did two realms differing only in password, login context, keytab or service principal. The Kerberos login cache in `SpnegoEngine` had the same collision, and it was not safe for concurrent use, so concurrent first use could hand one caller's login to another.

### Who is Impacted
Applications that authenticate with NTLM, Kerberos or SPNEGO, to an origin or to a proxy, and send requests under different identities, or both with and without credentials, to the same host through one client. The sharpest case is a service that calls an internal host under its own Kerberos identity and also fetches user-supplied URLs: a URL on that host is fetched as the service. Basic and Digest are not affected.

### Required behaviour
Pooled connections are scoped by every field of the realm that decides which identity the connection ends up as, for the origin and the proxy separately, and a realm that authenticates the connection is scoped whether or not it names a principal. This covers every proxy hop that authenticates the connection itself, including a SOCKS proxy login, also for a connection opened to follow a redirect to another origin through the same proxy. `SpnegoEngine.instance(...)` caches logins keyed by every other field of that identity (an equal custom login configuration built in a different order is the same identity; no combination of field values may collide with another), safely under concurrent use, and replaces a cached login when the password changes.

### Workarounds
Use a separate `AsyncHttpClient` instance per identity, and do not share one between authenticated and unauthenticated requests to a host that uses NTLM or Negotiate. Disabling connection pooling also removes the reuse.

---

## 2. Unbounded WebSocket permessage-deflate decompression enables a decompression-bomb denial of service when compression is enabled

### Impact

With WebSocket compression enabled, the client inflates `permessage-deflate` messages with no limit on the decompressed size. `webSocketMaxFrameSize` and `webSocketMaxBufferSize` only bound the compressed bytes.

A malicious or compromised WebSocket server, or anyone on the path of a `ws://` connection, can therefore send a message of about 2 MiB that inflates to about 2 GiB, the most a Netty buffer can hold. The client then copies the inflated message again to hand it to the listener. That exhausts the heap of a typically sized JVM. Netty catches the resulting `OutOfMemoryError` and closes that connection, but while the buffer is live any other allocation in the process can fail too, and a server that keeps sending such messages, on one connection or several, keeps the client at heap exhaustion.

### Who is Impacted

Only applications that enable WebSocket compression with `setEnablewebSocketCompression(true)`, which is off by default, and connect to a WebSocket server that is untrusted, compromised, or reached over cleartext `ws://`.

### Required behaviour

A new setting, `webSocketMaxDecompressedFrameSize` (`setWebSocketMaxDecompressedFrameSize(int)` on `DefaultAsyncHttpClientConfig.Builder`, `getWebSocketMaxDecompressedFrameSize()` on `AsyncHttpClientConfig`, or the `org.asynchttpclient.webSocketMaxDecompressedFrameSize` property), bounds how far a message may inflate, and a message that would go past it fails the connection: nothing of it is delivered and the connection is closed with status 1009 (message too big, RFC 6455 Section 7.4.1). It defaults to 128000000 bytes, the same as `webSocketMaxBufferSize`, so a message is bounded alike whether or not it was compressed; a compressed message that inflates past that, which was accepted before, now fails the connection. In `AsyncHttpClientConfig`, `getWebSocketMaxDecompressedFrameSize()` is a default method that returns `getWebSocketMaxBufferSize()`, so existing implementations of the interface inherit the buffer size. A fragmented message is bounded as a whole once aggregated. With `aggregateWebSocketFrameFragments` turned off, the bound applies to each frame instead, and fragments are delivered one at a time. `0` disables the limit.

### Workarounds

Leave WebSocket compression disabled, which is the default.

### Details

RFC 6455 Section 10.4 asks an implementation to limit the size of a message after reassembly, and under RFC 7692 Section 6.2 the message delivered to the application is the decompressed payload.

---

## 3. Cookies received over plaintext HTTP can plant, overwrite or delete Secure cookies set over HTTPS

### Impact
The cookie store ignores the scheme a `Set-Cookie` arrived on. draft-ietf-httpbis-rfc6265bis-22 (approved to obsolete RFC 6265, in the RFC Editor queue) Section 5.7 requires a user agent to ignore a cookie with the `Secure` attribute unless it arrived over a secure connection (step 13), and to ignore a non-Secure cookie from an insecure connection when it would overlay a Secure cookie the store already holds (step 16). Neither rule is implemented. The only `Secure` handling is on retrieval, where a Secure cookie is not sent over plaintext.

So anyone who can answer a plaintext request to a site can set, replace or delete the site's `Secure` cookies, and the next HTTPS request carries the attacker's value back inside TLS:

```
http://example.com   ->  Set-Cookie: SID=attacker-value; Secure; Path=/
https://example.com  ->  Cookie: SID=attacker-value
```

This does not need an attacker on the network path. A plaintext host under the same site reaches the HTTPS one by setting a domain cookie:

```
http://insecure.example.com  ->  Set-Cookie: SID=attacker-value; Secure; Domain=example.com; Path=/
https://bank.example.com     ->  Cookie: SID=attacker-value
```

A plaintext `Set-Cookie` of the same name, domain and path overwrites a Secure cookie, and one with `Max-Age=0` deletes it. Depending on what the application does with the cookie, this is session fixation into the HTTPS session, an overwritten CSRF token, or the removal of a cookie the site relies on.

### Required behaviour
A cookie with the `Secure` attribute is ignored unless the request was secure, and a non-Secure cookie from a request that did not use TLS is ignored when it would overlay a Secure cookie of the same name whose path its own path falls under. A plaintext response can therefore no longer plant, overwrite or delete a `Secure` cookie, including by pushing it out of the store with a flood of other cookies.

When several cookies of one name match a request, the client sends only the first, so the order in which the store returns them decides which one is used. That order is: on a secure request, cookies received in a secure context (HTTPS, WSS or plaintext loopback) first; then the request host's own cookies before cookies set for a parent domain; then, within one host, longer paths first. A plaintext attacker cannot outrank a cookie the site set over HTTPS by ordering or padding its own cookies, or by setting one before the site sets its own.

Plaintext requests to `localhost`, or to an address literal that is a loopback address, count as secure, so a development server that sets `Secure` cookies over `http://localhost` gets them back. This is limited to the cookies such a server set itself: a `Secure` cookie that arrived over HTTPS is never sent over plaintext, loopback included, and a plaintext loopback port cannot overlay it. Numeric spellings that are not address literals, such as `127.0.0.256`, and names under `localhost` are not treated as loopback, because the client resolves them as names.

### Workarounds
Do not share one `CookieStore` between plaintext and HTTPS origins that are not mutually trusted, including hosts under the same site. Disabling the cookie store also avoids it.

### Details
The store reduces the request to its host and path before storing, so the scheme never reaches the code that decides whether to keep a cookie. Retrieval does read it, but only to leave `Secure` cookies out of plaintext requests.

A narrower form survives the two storage rules on their own. The step 16 path test is one-way by design, so a plaintext `SID` for `Path=/` is legitimately stored beside a Secure `SID` for `Path=/account`, and both match a request under `/account`. The store returned matching cookies in hash order, and the client keeps only the first cookie of each name when it builds the request, so an attacker could decide which one was sent, for example by padding one plaintext response with filler cookies. The ordering described above closes it.

Out of scope: an HTTPS host under the same site can still set a domain cookie for a name the request host never sets itself. Only a `__Host-` cookie name prefix prevents that, and the client does not enforce cookie name prefixes.

---

## 4. CookieStore silently overrides the caller's explicit Cookie header set via setHeader

### Impact

With the cookie store enabled, which is the default, a `Cookie` header that the caller sets on a request with `setHeader` or `addHeader` is thrown away whenever the store holds any cookie for the request's origin: the request's cookie list is written into that header afterwards and replaces it. An earlier fix handled the same problem for cookies added with `addCookie`, but that fix works on the cookie list, and a header set directly never reaches it.

This is not limited to a cookie of the same name. A store cookie of any name erases the caller's header, so a request meant to carry the caller's session cookie goes out with only the store's cookies, and where the store has a cookie of the caller's name, the store's value is sent instead.

It matters most where one client acts for several users. An application that puts each user's session on the request itself, and shares one client and its default cookie store, sends one user's request with a session cookie the store took from a response to another user. The request runs as that other user, so a user of such an application can have their request served under someone else's session, or someone else's under theirs.

### Required behaviour

The store's cookies are added to a caller's `Cookie` header instead of replacing it, and where both name the same cookie the caller's is kept. The caller's text is kept as written, and several `Cookie` headers are folded into one, as RFC 6265 Section 5.4 requires. As already happens for cookies added with `addCookie`, a cookie that the server sets in a redirect or in an authentication challenge replaces a caller's cookie of the same name on the request that follows it.

### Workarounds

Where requests carry per-user cookies, use a separate client per user, or disable the cookie store with `setCookieStore(null)`.
