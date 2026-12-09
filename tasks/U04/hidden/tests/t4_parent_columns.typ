// Variant: two floating figures in a two-column page. One is parent-scoped (spans both columns at
// the top of the page) and written in the second column; the other floats to the bottom of its column.
#import "common.typ": report
#set page(width: 16cm, height: 14cm, columns: 2)

#lorem(150)

#figure(
  [#rect(width: 12cm, height: 2cm) <wide-body>],
  placement: top,
  scope: "parent",
  caption: [A wide figure],
) <wide>

#figure(
  [#circle(radius: 1cm) <small-body>],
  placement: bottom,
  caption: [A small figure],
) <small>

Compare @wide with @small. #lorem(30)

#context [#metadata((report(<wide>, <wide-body>), report(<small>, <small-body>))) <u04-result>]
