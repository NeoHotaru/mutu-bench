// Hidden tests for BB6, problem 1 (apache/arrow-rs issue #11598: row format orders Union values
// differently from lexsort). Taken from fix PR #11771 (`mod tests` of arrow-row/src/lib.rs) and moved
// into their own module, which the grader registers with `#[cfg(test)] mod hidden_bb6;` in lib.rs.
//
// Kept and changed (see VALIDATION.md): the PR's ordering tests. Every assertion on the order and on
// row equality against `LexicographicalComparator` is kept, as is the round-trip check (decoded arrays
// are valid and encode to the same rows again). Assertions that pin down which type id a *null* Union
// row decodes to (a decoding policy the PR chose; the issue does not specify it) are removed. In
// union_selected_dictionary_values_and_nulls only the ordering check is kept (see the comment there).
// guard_* tests: the PR's updated versions of the existing tests test_sparse_union_with_nulls and
// test_dense_union_with_nulls; regression guards, not counted as hidden tests.
#![allow(unused_variables, dead_code)]
use super::*;
use arrow_array::types::*;
use arrow_buffer::NullBuffer;
use arrow_ord::sort::{LexicographicalComparator, SortColumn};

    fn all_sort_options() -> [SortOptions; 4] {
        [
            SortOptions {
                descending: false,
                nulls_first: false,
            },
            SortOptions {
                descending: false,
                nulls_first: true,
            },
            SortOptions {
                descending: true,
                nulls_first: false,
            },
            SortOptions {
                descending: true,
                nulls_first: true,
            },
        ]
    }

    // Keep the test data in terms of values: Int(None) is a null from the integer
    // field, while Str(None) is a null from the string field.
    #[derive(Clone, Copy)]
    enum UnionValue {
        Int(Option<i32>),
        Str(Option<&'static str>),
    }
    use UnionValue::{Int, Str};

    #[rustfmt::skip]
    const UNION_INPUT: [(UnionValue, UnionValue, Option<&str>); 7] = [
        // Union input      Expected after decoding    Following sort column
        (Int(Some(2)),      Int(Some(2)),              None),       // row 0
        (Str(Some("z")),    Str(Some("z")),            Some("z")),  // row 1
        (Int(None),         Int(None),                 Some("a")),  // row 2
        (Str(None),         Int(None),                 Some("a")),  // row 3
        (Int(Some(-1)),     Int(Some(-1)),             None),       // row 4
        (Str(Some("a")),    Str(Some("a")),            Some("z")),  // row 5
        (Str(Some("z")),    Str(Some("z")),            Some("a")),  // row 6
    ];

    fn int_string_fields() -> UnionFields {
        // Put integer first in the schema, but give string the smaller type ID.
        // Ordering uses type IDs; choosing a field for decoded nulls uses schema order.
        UnionFields::try_new(
            [127, 0],
            [
                Field::new("int", DataType::Int32, true),
                Field::new("str", DataType::Utf8, true),
            ],
        )
        .unwrap()
    }

    fn int_string_union(
        mode: UnionMode,
        fields: &UnionFields,
        values: &[UnionValue],
    ) -> UnionArray {
        let mut fields_iter = fields.iter();
        let int_id = fields_iter.next().unwrap().0;
        let str_id = fields_iter.next().unwrap().0;
        let mut type_ids = Vec::new();
        let mut offsets = Vec::new();
        let mut ints = Vec::new();
        let mut strings = Vec::new();
        for &value in values {
            // Dense children keep only their selected values. Sparse children have a
            // slot for every row, so fill the unselected child's slot with a null.
            match value {
                Int(value) => {
                    type_ids.push(int_id);
                    offsets.push(ints.len() as i32);
                    ints.push(value);
                    if mode == UnionMode::Sparse {
                        strings.push(None);
                    }
                }
                Str(value) => {
                    type_ids.push(str_id);
                    offsets.push(strings.len() as i32);
                    strings.push(value);
                    if mode == UnionMode::Sparse {
                        ints.push(None);
                    }
                }
            }
        }
        UnionArray::try_new(
            fields.clone(),
            type_ids.into(),
            (mode == UnionMode::Dense).then(|| offsets.into()),
            vec![
                Arc::new(Int32Array::from(ints)),
                Arc::new(StringArray::from(strings)),
            ],
        )
        .unwrap()
    }

    fn check_reencoding(columns: &[ArrayRef], options: &[SortOptions]) -> Vec<ArrayRef> {
        let fields = |columns: &[ArrayRef]| {
            columns
                .iter()
                .zip(options)
                .map(|(column, &options)| {
                    SortField::new_with_options(column.data_type().clone(), options)
                })
                .collect()
        };
        let converter = RowConverter::new(fields(columns)).unwrap();
        let rows = converter.convert_columns(columns).unwrap();
        let decoded = converter.convert_rows(&rows).unwrap();
        for column in &decoded {
            column.to_data().validate_full().unwrap();
        }

        // Nulls may change the selected Union field, and dictionaries decode to their
        // value types. Decoding and encoding again must preserve the comparison bytes.
        let converter = RowConverter::new(fields(&decoded)).unwrap();
        let reencoded = converter.convert_columns(&decoded).unwrap();
        assert_eq!(
            rows.try_into_binary().unwrap(),
            reencoded.try_into_binary().unwrap()
        );
        decoded
    }

    fn check_order_matches_native(columns: &[ArrayRef], options: &[SortOptions]) -> Rows {
        let fields = columns
            .iter()
            .zip(options)
            .map(|(column, &options)| {
                SortField::new_with_options(column.data_type().clone(), options)
            })
            .collect();
        let converter = RowConverter::new(fields).unwrap();
        let rows = converter.convert_columns(columns).unwrap();
        let sort_columns: Vec<_> = columns
            .iter()
            .zip(options)
            .map(|(values, &options)| SortColumn {
                values: values.clone(),
                options: Some(options),
            })
            .collect();
        let comparator = LexicographicalComparator::try_new(&sort_columns).unwrap();
        for i in 0..rows.num_rows() {
            for j in 0..rows.num_rows() {
                // Check equality too: differently tagged nulls must compare equal,
                // rather than merely happening to land next to each other in a sort.
                assert_eq!(
                    rows.row(i).cmp(&rows.row(j)),
                    comparator.compare(i, j),
                    "rows {i}, {j}, {options:?}, {:?}",
                    columns[0].data_type()
                );
            }
        }

        // Starting at row 1 catches code that incorrectly assumes an unsliced array.
        let sliced: Vec<_> = columns.iter().map(|c| c.slice(1, c.len() - 1)).collect();
        let sliced_rows = converter.convert_columns(&sliced).unwrap();
        for i in 0..sliced_rows.num_rows() {
            assert_eq!(sliced_rows.row(i), rows.row(i + 1));
        }
        rows
    }

    #[test]
    fn union_rows_follow_requested_sort_order() {
        // The integers below are row numbers in UNION_INPUT. The following column always sorts
        // descending, with its nulls last; these options apply to the Union column only.
        #[rustfmt::skip]
        const SORT_CASES: [(&str, SortOptions, [usize; 7]); 4] = [
            ("ascending, nulls first",  SortOptions { descending: false, nulls_first: true  }, [2, 3, 5, 1, 6, 4, 0]),
            ("ascending, nulls last",   SortOptions { descending: false, nulls_first: false }, [5, 1, 6, 4, 0, 2, 3]),
            ("descending, nulls first", SortOptions { descending: true,  nulls_first: true  }, [2, 3, 0, 4, 1, 6, 5]),
            ("descending, nulls last",  SortOptions { descending: true,  nulls_first: false }, [0, 4, 1, 6, 5, 2, 3]),
        ];

        let fields = int_string_fields();
        let input: Vec<_> = UNION_INPUT.iter().map(|row| row.0).collect();
        let tail: ArrayRef = Arc::new(StringArray::from_iter(UNION_INPUT.iter().map(|row| row.2)));
        for mode in [UnionMode::Dense, UnionMode::Sparse] {
            let union = int_string_union(mode, &fields, &input);
            let columns = [Arc::new(union) as ArrayRef, tail.clone()];
            for (name, options, expected_order) in SORT_CASES {
                let options = [
                    options,
                    SortOptions {
                        descending: true,
                        nulls_first: false,
                    },
                ];
                let rows = check_order_matches_native(&columns, &options);
                let mut order: Vec<_> = (0..UNION_INPUT.len()).collect();
                // A stable sort keeps the equal null rows 2 and 3 in their input order.
                // Rows 1 and 6 have the same Union value; the following column orders them.
                order.sort_by(|&a, &b| rows.row(a).cmp(&rows.row(b)));
                assert_eq!(order, expected_order, "{mode:?}, {name}");
                let decoded = check_reencoding(&columns, &options);
                assert_eq!(decoded[1].to_data(), tail.to_data());
            }
        }
    }

    #[test]
    fn union_selected_dictionary_values_and_nulls() {
        // Rows: dictionary NULL (valid key), dictionary "selected", integer 5.
        // The integer row checks null ordering across different type IDs.
        let dictionary: ArrayRef = Arc::new(
            DictionaryArray::<Int8Type>::try_new(
                Int8Array::from(vec![Some(1), Some(0), None]),
                Arc::new(StringArray::from(vec![Some("selected"), None])),
            )
            .unwrap(),
        );
        let structure = StructArray::new(
            vec![Field::new("value", dictionary.data_type().clone(), true)].into(),
            vec![dictionary.clone()],
            None,
        );
        let cases = [
            (
                dictionary,
                DataType::Utf8,
                Some(NullBuffer::from(vec![false, true, true])),
            ),
            (
                Arc::new(structure) as ArrayRef,
                DataType::Struct(vec![Field::new("value", DataType::Utf8, true)].into()),
                None,
            ),
        ];
        for (child, decoded_type, expected_nulls) in cases {
            let fields = UnionFields::try_new(
                [127, 3],
                [
                    Field::new("dictionary", child.data_type().clone(), true),
                    Field::new("int", DataType::Int32, true),
                ],
            )
            .unwrap();
            let decoded_fields = UnionFields::try_new(
                [127, 3],
                [
                    Field::new("dictionary", decoded_type, true),
                    Field::new("int", DataType::Int32, true),
                ],
            )
            .unwrap();
            for mode in [UnionMode::Dense, UnionMode::Sparse] {
                let union = UnionArray::try_new(
                    fields.clone(),
                    vec![127, 127, 3].into(),
                    (mode == UnionMode::Dense).then(|| vec![0, 1, 2].into()),
                    vec![
                        child.clone(),
                        Arc::new(Int32Array::from(vec![None, None, Some(5)])),
                    ],
                )
                .unwrap();
                let columns = [Arc::new(union) as ArrayRef];
                for options in all_sort_options() {
                    // BB6: only the ordering check is kept. The PR's decoding checks (round trip,
                    // decoded types and type ids) are removed: on the base, unions with dictionary
                    // children cannot be decoded at all (a separate problem the PR also fixed).
                    check_order_matches_native(&columns, &[options]);
                }
            }
        }
    }

    #[test]
    fn unions_inside_structs_and_lists_follow_same_ordering() {
        // Each container has seven rows. A null parent is different from a present
        // parent containing a Union null; an empty list is different from both.
        // Row     Struct field       List contents
        //  0      integer 2          [integer 2]
        //  1      NULL parent        NULL parent (hides string "z")
        //  2      integer NULL       []
        //  3      string NULL        [integer NULL, string NULL]
        //  4      integer -1         [integer -1]
        //  5      string "a"         [string "a"]
        //  6      string "z"         [string "z"]
        let values: Vec<_> = UNION_INPUT.iter().map(|row| row.0).collect();
        let tail: ArrayRef = Arc::new(StringArray::from_iter(UNION_INPUT.iter().map(|row| row.2)));
        for mode in [UnionMode::Dense, UnionMode::Sparse] {
            let union: ArrayRef = Arc::new(int_string_union(mode, &int_string_fields(), &values));
            let field = Arc::new(Field::new("union", union.data_type().clone(), true));
            let valid = Some(NullBuffer::from(vec![
                true, false, true, true, true, true, true,
            ]));
            let structure = StructArray::new(
                vec![field.clone()].into(),
                vec![union.clone()],
                valid.clone(),
            );
            let list = ListArray::new(
                field,
                OffsetBuffer::from_lengths([1, 1, 0, 2, 1, 1, 1]),
                union,
                valid,
            );
            for array in [Arc::new(structure) as ArrayRef, Arc::new(list)] {
                let columns = [array, tail.clone()];
                for options in all_sort_options() {
                    let options = [
                        options,
                        SortOptions {
                            descending: true,
                            nulls_first: false,
                        },
                    ];
                    check_order_matches_native(&columns, &options);
                    let decoded = check_reencoding(&columns, &options);
                    assert_eq!(decoded[1].to_data(), tail.to_data());
                }
            }
        }
    }

    #[test]
    fn unions_inside_unions_follow_same_ordering() {
        // Row  Selected value
        //  0   inner integer 2
        //  1   outer integer 5
        //  2   inner integer NULL
        //  3   inner string NULL
        //  4   outer integer NULL
        //  5   inner string "a"
        //  6   inner string "longer than one block"
        let tail: ArrayRef = Arc::new(StringArray::from(vec!["z", "b", "a", "a", "a", "m", "n"]));
        for inner_mode in [UnionMode::Dense, UnionMode::Sparse] {
            for outer_mode in [UnionMode::Dense, UnionMode::Sparse] {
                let (inner_values, outer_ints, outer_offsets) = match outer_mode {
                    UnionMode::Dense => (
                        vec![
                            Int(Some(2)),
                            Int(None),
                            Str(None),
                            Str(Some("a")),
                            Str(Some("longer than one block")),
                        ],
                        vec![Some(5), None],
                        Some(vec![0, 0, 1, 2, 1, 3, 4].into()),
                    ),
                    UnionMode::Sparse => (
                        vec![
                            Int(Some(2)),
                            Int(None),
                            Int(None),
                            Str(None),
                            Int(None),
                            Str(Some("a")),
                            Str(Some("longer than one block")),
                        ],
                        vec![None, Some(5), None, None, None, None, None],
                        None,
                    ),
                };
                let inner = int_string_union(inner_mode, &int_string_fields(), &inner_values);
                let fields = UnionFields::try_new(
                    [127, 3],
                    [
                        Field::new("inner", inner.data_type().clone(), true),
                        Field::new("int", DataType::Int32, true),
                    ],
                )
                .unwrap();
                let union = Arc::new(
                    UnionArray::try_new(
                        fields,
                        vec![127, 3, 127, 127, 3, 127, 127].into(),
                        outer_offsets,
                        vec![Arc::new(inner), Arc::new(Int32Array::from(outer_ints))],
                    )
                    .unwrap(),
                );
                let input_nulls = union.logical_nulls().unwrap();
                assert_eq!(
                    input_nulls,
                    NullBuffer::from(vec![true, true, false, false, false, true, true])
                );
                let columns = [union.clone() as ArrayRef, tail.clone()];
                for options in all_sort_options() {
                    let options = [
                        options,
                        SortOptions {
                            descending: true,
                            nulls_first: false,
                        },
                    ];
                    let context =
                        format!("{inner_mode:?} inner, {outer_mode:?} outer, {options:?}");
                    check_order_matches_native(&columns, &options);
                    let decoded = check_reencoding(&columns, &options);
                    let decoded_union = decoded[0].as_union();
                    assert_eq!(
                        decoded_union.logical_nulls().as_ref(),
                        Some(&input_nulls),
                        "{context}"
                    );
                    for row in 0..union.len() {
                        if input_nulls.is_valid(row) {
                            assert_eq!(
                                decoded_union.type_id(row),
                                union.type_id(row),
                                "{context}, row {row}"
                            );
                            assert_eq!(
                                decoded_union.value(row).to_data(),
                                union.value(row).to_data(),
                                "{context}, row {row}"
                            );
                        }
                    }
                    assert_eq!(decoded[1].to_data(), tail.to_data(), "{context}");
                }
            }
        }
    }

    #[test]
    fn guard_sparse_union_with_nulls() {
        // create a sparse union with Int32 (type_id = 0) and Utf8 (type_id = 1)
        let int_array = Int32Array::from(vec![Some(1), None, Some(3), None, Some(5)]);
        let str_array = StringArray::from(vec![None::<&str>; 5]);

        // [1, null (both children null), 3, null (both children null), 5]
        let type_ids = vec![0, 1, 0, 1, 0].into();

        let union_fields = [
            (0, Arc::new(Field::new("int", DataType::Int32, true))),
            (1, Arc::new(Field::new("str", DataType::Utf8, true))),
        ]
        .into_iter()
        .collect();

        let union_array = UnionArray::try_new(
            union_fields,
            type_ids,
            None,
            vec![Arc::new(int_array) as ArrayRef, Arc::new(str_array)],
        )
        .unwrap();

        let union_type = union_array.data_type().clone();
        let converter = RowConverter::new(vec![SortField::new(union_type)]).unwrap();

        let rows = converter
            .convert_columns(&[Arc::new(union_array.clone())])
            .unwrap();

        // round trip
        let back = converter.convert_rows(&rows).unwrap();
        let back_union = back[0].as_any().downcast_ref::<UnionArray>().unwrap();

        let nulls = union_array.logical_nulls();
        assert_eq!(nulls, back_union.logical_nulls());
        for i in 0..union_array.len() {
            if nulls.as_ref().is_none_or(|nulls| nulls.is_valid(i)) {
                assert_eq!(union_array.type_id(i), back_union.type_id(i));
            }
        }
    }

    #[test]
    fn guard_dense_union_with_nulls() {
        // create a dense union with Int32 (type_id = 0) and Utf8 (type_id = 1)
        let int_array = Int32Array::from(vec![Some(1), None, Some(5)]);
        let str_array = StringArray::from(vec![Some("a"), None]);

        // [1, "a", 5, null (str null), null (int null)]
        let type_ids = vec![0, 1, 0, 1, 0].into();
        let offsets = vec![0, 0, 1, 1, 2].into();

        let union_fields = [
            (0, Arc::new(Field::new("int", DataType::Int32, true))),
            (1, Arc::new(Field::new("str", DataType::Utf8, true))),
        ]
        .into_iter()
        .collect();

        let union_array = UnionArray::try_new(
            union_fields,
            type_ids,
            Some(offsets),
            vec![Arc::new(int_array) as ArrayRef, Arc::new(str_array)],
        )
        .unwrap();

        let union_type = union_array.data_type().clone();
        let converter = RowConverter::new(vec![SortField::new(union_type)]).unwrap();

        let rows = converter
            .convert_columns(&[Arc::new(union_array.clone())])
            .unwrap();

        // round trip
        let back = converter.convert_rows(&rows).unwrap();
        let back_union = back[0].as_any().downcast_ref::<UnionArray>().unwrap();

        let nulls = union_array.logical_nulls();
        assert_eq!(nulls, back_union.logical_nulls());
        for i in 0..union_array.len() {
            if nulls.as_ref().is_none_or(|nulls| nulls.is_valid(i)) {
                assert_eq!(union_array.type_id(i), back_union.type_id(i));
            }
        }
    }
