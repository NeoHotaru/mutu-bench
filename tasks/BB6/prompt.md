The following two bugs were reported against the repository in `/work` (the Rust implementation of Apache Arrow, `arrow-rs`). Fix both of them.
Your work is checked with hidden regression tests for each problem, together with the repository's existing tests.

---

## Problem 1: Row format orders union values differently from `lexsort`

### Describe the bug

The arrow-row docs say rows "compare the same as when using `lexsort`". For union columns they do not, in two cases:

1. With `descending: true`, the type ids sort descending but the values within one type stay ascending.
2. A row whose selected child is null sorts by its type id, among that type's values. `lexsort` treats it as a null row and places it by `nulls_first`, because `UnionArray::logical_nulls` reports it as null.

### To Reproduce

```rust
use std::sync::Arc;
use arrow_array::{Array, ArrayRef, Int32Array, UnionArray};
use arrow_ord::sort::{lexsort_to_indices, SortColumn};
use arrow_row::{RowConverter, SortField};
use arrow_schema::{DataType, Field, SortOptions, UnionFields};

fn orders(union: &ArrayRef, opts: SortOptions) -> (Vec<u32>, Vec<u32>) {
    let conv = RowConverter::new(vec![SortField::new_with_options(union.data_type().clone(), opts)]).unwrap();
    let rows = conv.convert_columns(&[union.clone()]).unwrap();
    let mut by_rows: Vec<u32> = (0..union.len() as u32).collect();
    by_rows.sort_by(|&a, &b| rows.row(a as usize).cmp(&rows.row(b as usize)));
    let lex = lexsort_to_indices(&[SortColumn { values: union.clone(), options: Some(opts) }], None).unwrap();
    (by_rows, lex.values().to_vec())
}

fn main() {
    let fields = UnionFields::try_new([0, 1], [Field::new("a", DataType::Int32, true), Field::new("b", DataType::Int32, true)]).unwrap();
    // Rows: a=1, a=2, a=null, b=0
    let a: ArrayRef = Arc::new(Int32Array::from(vec![Some(1), Some(2), None, Some(0)]));
    let b: ArrayRef = Arc::new(Int32Array::from(vec![Some(0), Some(0), Some(0), Some(0)]));
    let union: ArrayRef = Arc::new(UnionArray::try_new(fields, vec![0i8, 0, 0, 1].into(), None, vec![a, b]).unwrap());

    let descending = SortOptions { descending: true, nulls_first: false };
    println!("{:?}", orders(&union, descending));
    // ([3, 2, 0, 1], [3, 1, 0, 2]): rows put a null, 1, 2 inside type a; lexsort puts a=2, a=1, then the null last

    let nulls_last = SortOptions { descending: false, nulls_first: false };
    println!("{:?}", orders(&union, nulls_last));
    // ([0, 1, 2, 3], [0, 1, 3, 2]): rows keep the null row with type a; lexsort puts it last
}
```

### Expected behavior

Sorting by rows gives the same order as `lexsort_to_indices`: `[3, 1, 0, 2]` and `[0, 1, 3, 2]`.

### Additional context

The Union Ordering section of the docs does not say where null rows go.

Found with property-based tests that build arrays in every physical layout the Arrow format allows.

### Note from the maintainers

Rows must still decode with `RowConverter::convert_rows` into valid arrays that encode to the same rows
again. Union rows that are logically null compare equal to each other whatever their type id (as they
do for `lexsort`), so a null union row may come back from decoding under a different type id than it
had; it must still decode as a null. Non-null rows keep their type id and value.

---

## Problem 2: `merge` and `merge_n` panic on dictionaries whose combined values overflow the key type

### Describe the bug

`merge` and `merge_n` (in `arrow-select`) panic on dictionary inputs whose combined values overflow the key type. They panic even when every input has the same values.

### To Reproduce

```rust
use std::sync::Arc;

use arrow_array::types::Int8Type;
use arrow_array::{BooleanArray, DictionaryArray, Int8Array, StringArray};
use arrow_select::merge::{merge, merge_n};

fn main() {
    // 100 values each, the same in both, so a merged dictionary fits Int8 keys
    let values: Vec<String> = (0..100).map(|i| format!("v{i}")).collect();
    let dict = || {
        DictionaryArray::<Int8Type>::try_new(Int8Array::from(vec![0]), Arc::new(StringArray::from(values.clone())))
            .unwrap()
    };
    let _ = merge(&BooleanArray::from(vec![true, false]), &dict(), &dict());
    // panics: MutableArrayData::new is infallible: DictionaryKeyOverflowError
    let _ = merge_n(&[&dict(), &dict()], &[0usize, 1]);
    // panics: MutableArrayData::new is infallible: DictionaryKeyOverflowError
}
```

### Expected behavior

A merged dictionary, as `concat` and `interleave` produce, or an error if it does not fit.

### Additional context

Found with property-based tests that build arrays in every physical layout the Arrow format allows.
