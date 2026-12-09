The following bug was reported against the repository in `/work` (Hugo, the static site generator). Fix it.
Your work is checked with hidden regression tests, together with the repository's existing tests.

---

# baseof.xml is not resolved as base template for RSS output format despite xml suffix

### What version of Hugo are you using (`hugo version`)?

<pre>
$ hugo version
hugo v0.169.0+extended+withdeploy darwin/arm64 BuildDate=2026-10-27T14:52:20Z VendorInfo=Homebrew
</pre>

### Does this issue reproduce with the latest release?

Yes

### Issue Description

`baseof.xml` is matched as the base template for custom XML formats (such as Atom), but Hugo fails to resolve `baseof.xml` as the base template for the built-in `RSS` output format. 

Instead, Hugo renders `list.rss.xml` in standalone mode without a base template. Because `list.rss.xml` wraps its template in `{{ define "main" }}`, standalone execution never invokes the block, silently producing an empty file (only whitespace) for `rss.xml`.

If `layouts/baseof.rss.xml` is explicitly created, it works immediately, indicating that `baseof.<outputFormat>.<suffix>` is checked, but the fallback to generic `baseof.<suffix>` (`baseof.xml`) fails for the built-in RSS format.

### Reproduction Steps

Run the following commands in an empty directory:

```bash
bash

# 1. Initialize test site and directories
mkdir -p hugo-baseof-repro/content hugo-baseof-repro/layouts
cd hugo-baseof-repro

# 2. Configure Atom and RSS output formats
cat << 'EOF' > hugo.toml
baseURL = 'https://example.com'
disableKinds = ['taxonomy', 'term', 'page', 'sitemap', 'robotsTXT']

[mediatypes.'application/atom+xml']
suffixes = ['xml']

[outputformats.atom]
basename = 'atom'
mediatype = 'application/atom+xml'
name = 'atom'

[outputformats.rss]
basename = 'rss'
mediatype = 'application/rss+xml'
name = 'rss'

[outputs]
home = ['atom', 'rss']
EOF

# 3. Create content
cat << 'EOF' > content/_index.md
+++
title = "Home"
+++
EOF

# 4. Create shared base template layouts/baseof.xml
cat << 'EOF' > layouts/baseof.xml
{{ `<?xml version="1.0" encoding="utf-8"?>` | safeHTML }}
{{ block "main" . }}{{ end }}
EOF

# 5. Create list templates defining "main"
cat << 'EOF' > layouts/list.atom.xml
{{ define "main" }}
<feed xmlns="http://www.w3.org/2005/Atom"><title>{{ .Title }}</title></feed>
{{ end }}
EOF

cat << 'EOF' > layouts/list.rss.xml
{{ define "main" }}
<rss version="2.0"><channel><title>{{ .Title }}</title></channel></rss>
{{ end }}
EOF

# 6. Build the site
hugo

# 7. Inspect outputs
echo "=== public/atom.xml ==="
cat public/atom.xml

echo "=== public/rss.xml ==="
cat public/rss.xml
```

### What did you expect to see?

Both `public/atom.xml` and `public/rss.xml` should use `layouts/baseof.xml` as their base template and render their contents:

```xml
=== public/atom.xml ===
<?xml version="1.0" encoding="utf-8"?>
<feed xmlns="http://www.w3.org/2005/Atom"><title>Home</title></feed>

=== public/rss.xml ===
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0"><channel><title>Home</title></channel></rss>
```

### What did you see instead?

`public/atom.xml` resolves `baseof.xml` correctly, but `public/rss.xml` fails to resolve `baseof.xml` and outputs an empty file containing only a newline:

```xml
=== public/atom.xml ===
<?xml version="1.0" encoding="utf-8"?>
<feed xmlns="http://www.w3.org/2005/Atom"><title>Home</title></feed>

=== public/rss.xml ===


```

---

Maintainer notes:

- The same applies to every template without an output format in its file name (for example `home.xml`,
  `list.xml`, `section.xml`, `baseof.xml`, partials): it must be usable by every configured output format whose
  media type has that suffix, and a template that names the output format (`home.rss.xml`, `baseof.rss.xml`)
  still wins over it. This must also hold when templates are edited while the server is running (rebuilds), and
  such a template counts as used (`--printUnusedTemplates`) when any of those formats uses it.
- Special purpose templates (the sitemap, the sitemap index and `robots.txt`) must not be replaced by such a
  template: a user's `all.xml` or `all.txt` (or `home.xml`, `list.xml`, ...) must not render `sitemap.xml` or
  `robots.txt` (today a user's `all.txt` renders `robots.txt`). A user's `layouts/sitemap.xml` or
  `layouts/robots.txt` still overrides them.
