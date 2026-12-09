// Shared by the U04 hidden tests: positions as plain numbers (points), read with `typst eval --in`.
#let pos(loc) = {
  let p = loc.position()
  (page: p.page, x: p.x / 1pt, y: p.y / 1pt)
}
// One record per checked figure: where its location says it is, where its body is laid out, the figure
// number at its location and the page counter (what an outline shows) at its location.
#let report(fig-label, body-label) = {
  let fig = query(fig-label).first()
  let body = locate(body-label)
  (
    fig: pos(fig.location()),
    body: pos(body),
    num: fig.counter.at(fig.location()),
    page-counter: counter(page).at(fig.location()),
    body-page-counter: counter(page).at(body),
  )
}
