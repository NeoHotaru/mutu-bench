The following feature was requested for Fiber (`github.com/gofiber/fiber/v3`), whose repository is checked out in
`/work`. Implement it.

---

# Let `proxy.DoRedirects` and the Fiber client drop extra sensitive headers on a redirect

`proxy.DoRedirects` and the Fiber client (`client` package) drop a fixed set of sensitive request headers
(`Authorization`, `Proxy-Authorization`, `Proxy-Authenticate`, `WWW-Authenticate`, `Cookie`, `Cookie2`) when a
redirect leaves the trusted target, and forward every other header. That matches `net/http` and fasthttp, but an
application has no way to name credentials of its own, such as an `X-Api-Key`: they are forwarded to whatever host
the redirect points at. Add an opt-in list of extra header names to drop, `RedirectSensitiveHeaders`. Nothing
changes until it is set.

The two keep their current boundaries: the proxy treats a redirect that changes the origin (scheme, host or port)
as leaving the target, the client a redirect to another host.

## Proxy

- New field `RedirectSensitiveHeaders []string` on `proxy.SecurityPolicy`: request headers, beyond the built-in
  set, that `DoRedirects` drops when a redirect changes the origin (scheme, host or port). Redirects within the
  same origin keep them. `DefaultSecurityPolicy()` leaves it `nil`.
- Names match case-insensitively, and a listed header is removed whatever case it is stored under (also when
  header normalizing is disabled and the same header is present under several spellings).
- Like the built-in set, a header dropped on one hop stays dropped for the rest of the chain, even if a later
  redirect comes back to the first origin. The handler's own request keeps its headers.
- The list is normalized and copied together with `AllowedSchemes` whenever a policy is installed
  (`WithSecurityPolicy`) or resolved: names are trimmed of surrounding whitespace, blank names are dropped, and the
  installed policy shares no memory with the caller's slice (changing either one later does not affect the other).

## Client

New API:

```go
func (c *Client) SetRedirectSensitiveHeaders(names ...string) *Client
func (c *Client) RedirectSensitiveHeaders() []string
func (r *Request) SetRedirectSensitiveHeaders(names ...string) *Request
func (r *Request) RedirectSensitiveHeaders() []string

type Config struct {
	// ... existing fields ...
	RedirectSensitiveHeaders []string
}
```

- The setters trim each name, drop blank ones and keep their own copy (the caller's slice can change afterwards
  without effect). A call replaces the previous list; a call with no names, or only blank ones, clears it.
- The getters return `nil` when the list is empty, and otherwise a copy (changing it does not change the list).
- `Client.Reset()` and `Request.Reset()` clear the list.
- A non-empty `Config.RedirectSensitiveHeaders` sets the request's list. A `nil` or empty one leaves the request's
  own names alone, as the other `Config` fields do.
- When a request follows redirects and a redirect leaves the host, the names listed on the client and the names
  listed on the request together are dropped from that hop on, in addition to the built-in set. Names match
  case-insensitively. Redirects within the same host keep the headers, and the request the caller built keeps
  them too. `Client.DoRedirects` uses the client's list.

Your work is checked with hidden tests of the proxy and the client, and the existing tests must keep passing.
