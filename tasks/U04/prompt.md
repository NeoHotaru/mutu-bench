# References to floating figures point to wrong location

This is an open issue in the Typst repository (the typesetting system; Rust workspace in `/work`). The
issue thread follows as it reads today, with each commenter's role instead of their name.

---

**Issue (opened by a contributor, 2024-06-09; labels: bug, introspection)**

### Description

The location of a floating figure is set to where it is created, but not where it is actually laid out.
This is visible in the `location` function, and also noticeable when clicking on a reference only to not end up at the figure.

```typ
#set page(height: 2.2cm, width: 8cm)

@figure

#figure(
  [#rect()<actual>],
  placement: top,
  caption: [A rectangle]
) <figure>

`figure:` #context query(<figure>).first().location().position() \
`rect:  ` #context query(<actual>).first().location().position()
```

_Tried with 0.11.1 on the webapp, and on main with f91cad7d_

### Operating system

Web app, Windows

### Typst version

- [X] I am using the latest version of Typst

---

**Maintainer (2024-06-10):**

Closely related to a comment on another issue (#4322, "Figure numbers are reused in figure's caption").
That comment, by the same maintainer, reads:

> Okay, so this is actually very different from #2480. The problem is that the figure counter is already stepped in-flow, independently of the floating figures, but the `counter.display(it.numbering)` displays the counter _at the current location_ rather than at the figure's location. The `figure.caption` show rule doesn't provide location context, so `counter.display` runs into the compatibility behaviour of displaying at the current location. The internal code uses the  `figure_location` field stored in the caption to display the counters, but it isn't exposed at the moment ...

---

**Maintainer (2024-12-04):**

This is pretty hard to fix because the location must be in-flow for counters to resolve correctly.

---

**User (2025-03-07):**

I encountered the some problem on 0.13.0

---

**User (2025-03-21):**

I encountered the some problem on 0.13.1 😢

---

**User (2025-03-21):**

I've found a workaround, by using `place(top: float: true, figure(...))`, the location would be ok for the case in the issue(not sure for other cases). Not working with a show-set and I have no idea why.

---

**User (2025-03-22):**

> I've found a workaround, by using `place(top: float: true, figure(...))`, the location would be ok for the case in the issue(not sure for other cases). Not working with a show-set and I have no idea why.

This method works well for me. 👍
Here is a complete example:
```typst
#place(bottom, scope: "parent", float: true, [
#figure(
// ...
)<fig:name>
])
```

---

**Contributor (the issue's author, 2025-04-23):**

A possible workaround is to create a show rule on `ref` so that it links to the figure's _body_ instead of the figure itself. It's a bit convoluted, as it then also requires a show rule on floating figures to make getting the body's location even possible, but it seems to work.

(Note that this creates a nested figure, so any show rules using relative sizes such as `show figure: set text(size: 0.8em)` are applied twice, which in this case leads to a text size of `0.64em`)

<details>
<summary><b>The show rules</b></summary>

```typ
#show figure: it => {
  if it.placement == none { return it }

  // Re-wrap placed figures to include metadata containing
  // the body's location.
  place(it.placement, float: true, scope: it.scope, block(width: 100%, {
    let fields = it.fields()
    let body = fields.remove("body")
    let label = fields.remove("label")
    let counter = fields.remove("counter")

    // Need to step back to keep the same number in the new figure.
    counter.update(n => n - 1)

    let meta = context metadata((
      figure-location: it.location(),
      body-location: here()
    ))
    
    figure(meta + body, ..fields, placement: none)
  })
}

#show ref: it => {
  let fig = it.element
  if fig == none { return it }
  if fig.func() != figure { return it }
  if fig.numbering == none { return it }
  if fig.placement == none { return it }

  // Rebuild reference from scratch.
  let num = numbering(fig.numbering, ..fig.counter.at(fig.location()))
  let supplement = (if it.supplement == auto { fig } else { it }).supplement
  if supplement not in (text(""), [], none) { supplement += [~] }

  // Use location of figure's body for linking.
  let location = query(metadata).find(data => (
    type(data.value) == dictionary
    and data.value.at("figure-location", default: none) == fig.location()
  )).value.body-location
  
  link(location, [#supplement#num])
}
```

</details>

---

**User (2025-05-05):**

Still getting this issue using the following code, where the aqua figure is placed on page 1 and the orange figure on page 2 in all cases:

```
#set page(numbering: "1")

#outline(title: "List of figures", target: figure.where(kind: image))

#figure(
  placement: auto,
  box(fill: aqua, width: 90%, height: 50%),
  caption: [This is an aqua figure.]
)
#figure(
  placement: auto,
  box(fill: orange, width: 90%, height: 50%),
  caption: [This is an orange figure.]
)
```

| Typst version  | Figure 1 claimed page number | Figure 2 claimed page number
| ------------- | ------------- | -------------|
| 0.10.0  | 1  | 1 |
| 0.11.1  | 1  | 1 |
| 0.12.0  | 2  | 2 |
| 0.13.0  | 2  | 2 |
| 0.13.1  | 2  | 2|

---

I used the following fix inspired by the workaround comment above to successfully correct the outlined page numbers of my 102 (😢) figures in my thesis:

```
#place(auto, scope: "parent", float: true, [
// figure goes here
])
```

I can confirm that subpar environments have the same issue as figures and are solved in the same way. Also, I get better placement by using only the place command above and removing the "placement: auto" from the figure or subpar environment.

---

**User (2025-05-15):**

Faced the same issue in `v0.13.1`, the `place` workaround worked for me!

---

**User (2025-10-29):**

Facing the same issue in `v0.14.0`

---

**Contributor (2025-11-21):**

> **The show rules**

The workaround does the job, but the code is broken without `)`. It's also not working for `"parent"` scope figures.

<details><summary>Fixed and formatted</summary>

```typ
#show figure: it => {
  if it.placement == none { return it }

  // Re-wrap placed figures to include metadata containing
  // the body's location.
  place(it.placement, float: true, scope: it.scope, block(width: 100%, {
    let fields = it.fields()
    _ = fields.remove("scope")
    let body = fields.remove("body")
    let label = fields.remove("label")
    let counter = fields.remove("counter")

    // Need to step back to keep the same number in the new figure.
    counter.update(n => n - 1)

    let meta = context metadata((
      figure-location: it.location(),
      body-location: here(),
    ))

    figure(meta + body, ..fields, placement: none)
  }))
}

#show ref: it => {
  let fig = it.element
  if fig == none { return it }
  if fig.func() != figure { return it }
  if fig.numbering == none { return it }
  if fig.placement == none { return it }

  // Rebuild reference from scratch.
  let num = numbering(fig.numbering, ..fig.counter.at(fig.location()))
  let supplement = (if it.supplement == auto { fig } else { it }).supplement
  if supplement not in (text(""), [], none) { supplement += [~] }

  // Use location of figure's body for linking.
  let location = query(metadata)
    .find(data => (
      type(data.value) == dictionary
        and data.value.at("figure-location", default: none) == fig.location()
    ))
    .value
    .body-location

  link(location, [#supplement#num])
}
```

</details>

---

**User (2026-04-27):**

Facing the same issue in `v0.14.2`.

---

**Maintainer (2026-04-27):**

There is no need to bump the issue unless something changes.

---

**User (2026-07-16):**

I tried incorporating the `place` solution into a show rule, but failed:

```typst
#show figure: it => place(auto, scope: "parent", float: true, it)
```

Is that what people meant when they said they couldn't get it working as a show-rule?

The only fix is manually wrapping every single figure?

---

**User (2026-07-17):**

My current workaround patches references using a show rule to link to the caption of the figure. This works by querying for all captions and then filtering captions by checking whether it belongs to this figure (counter type, counter value, numbering style, caption body).
Works for me, and did not require me to patch all figure calls.
It would be nicer if I could reference the body of the rendered figure (as the caption is usually below the figure, but this is good enough for now).
```typst
#show ref: r => {
  if r.element.func() != figure {
    return r
  }
  if r.element.kind not in (image, table, raw) {
    return r
  }

  let fig = r.element
  let fig-ctr-val = fig.counter.at(fig.location())
  let captions = query(figure.caption).filter(
    c =>
      fig.counter == c.counter
      and fig.numbering == c.numbering
      and c.counter.at(c.location()) == fig-ctr-val
      and c.body == fig.caption.body
  )
  if captions.len() == 0 {
    // text(red)[PATCH REF ERROR: no caption found]
    // r
    panic("INTERNAL ERROR: no caption found for figure", r.target)
  } else if captions.len() == 1 {
    assert(r.form == "normal", message: "Only normal reference is implemented")
    // text(green)[PATCH REF SUCCESS (was #r)]
    link(
      captions.first().location(),
      [#fig.supplement~#fig.counter.display(at: fig.location())]
    )
  } else {
    panic("INTERNAL ERROR: multiple captions found for figure", r.target, captions)
  }
}
```

<details><summary>Support for subpar</summary>
To support subpar (subfigures) the following seems to work (assuming default reference style)

```typst
#let sub-figure-counter = counter("__subpar:sub-figure-counter")
#let render-label(fig, found-caption) = {
  let fig-ctr-val = fig.counter.at(fig.location())
  
  let subfig-ctr-fig = sub-figure-counter.at(fig.location())
  let subfig-ctr-caption = sub-figure-counter.at(found-caption.location())

  if subfig-ctr-fig.first()+1 == subfig-ctr-caption.first() {
    // [#fig.supplement~#numbering(fig.numbering, ..fig-ctr-val, ..subfig-ctr-caption)]
    [#fig.supplement~#numbering("1a", fig-ctr-val.first()-1, ..subfig-ctr-caption)]
  } else {
    [#fig.supplement~#fig.counter.display(at: fig.location())]
  }
}
```
To use it, replace the link with the following:
```typst
      link(
        captions.first().location(),
        render-label(fig, captions.first()),
      )
```
</details>

---

**User (2026-10-14):**

That workaround from the previous comment works well enough for me for now, but I needed to add:
```typst
if r.element == none {
  return r
}
```
At the beginning, since I was getting an error (maybe coming from my bibliography references?

---

## Your task

Fix this bug in the Typst source code in `/work`. The fix is checked by hidden regression tests and by
the project's existing test suite (`cargo test --workspace`), which must keep passing. The workspace is
pre-built (`cargo build` for the `typst` CLI, `cargo test --workspace --no-run` for the tests) and
works offline.
