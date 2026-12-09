// Variant: a table figure written at the start of the text but floated to the bottom of the page,
// referenced from the text.
#import "common.typ": report
#set page(width: 12cm, height: 14cm)

#figure(
  [#table(columns: 2, [Name], [Value], [a], [1], [b], [2]) <tbl-body>],
  placement: bottom,
  caption: [Values],
) <tbl>

As @tbl shows, the values are small. #lorem(60)

#context [#metadata((report(<tbl>, <tbl-body>),)) <u04-result>]
