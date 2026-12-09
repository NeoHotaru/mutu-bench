// Variant: a floating figure that does not fit on the page where it is written and is laid out on
// the next page; the list of figures (outline) shows the page counter at the figure's location.
#import "common.typ": report
#set page(width: 10cm, height: 12cm, numbering: "1")

#outline(title: [Figures], target: figure.where(kind: image))

#lorem(75)

#figure(
  [#rect(width: 6cm, height: 5cm) <tall-body>],
  placement: auto,
  caption: [A tall figure],
) <tall>

See @tall. #lorem(40)

#context [#metadata((report(<tall>, <tall-body>),)) <u04-result>]
