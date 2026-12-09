// typst#4359, the issue's reproduction as written (top float on a small page).
#import "common.typ": report
#set page(height: 2.2cm, width: 8cm)

@figure

#figure(
  [#rect()<actual>],
  placement: top,
  caption: [A rectangle]
) <figure>

`figure:` #context query(<figure>).first().location().position() \
`rect:  ` #context query(<actual>).first().location().position()

#context [#metadata((report(<figure>, <actual>),)) <u04-result>]
