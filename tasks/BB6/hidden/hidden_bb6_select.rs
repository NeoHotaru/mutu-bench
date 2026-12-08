// Hidden tests for BB6, problem 2 (apache/arrow-rs issue #11834: merge / merge_n panic on dictionaries
// whose combined values overflow the key type). The two tests fix PR #11925 added to `mod tests` of
// arrow-select/src/merge.rs, unchanged, moved into their own module, which the grader registers with
// `#[cfg(test)] mod hidden_bb6;` in arrow-select/src/lib.rs.
use crate::merge::{merge, merge_n};
use arrow_array::cast::AsArray;
use arrow_array::types::Int8Type;
use arrow_array::{Array, ArrayRef, BooleanArray, Datum, DictionaryArray, Int8Array, Scalar, StringArray};
use std::sync::Arc;

    /// Two dictionaries of 100 values, the same in both. Concatenating them
    /// overflows Int8 keys, but the merged dictionary fits
    fn overflowing_dictionary(keys: Vec<Option<i8>>) -> ArrayRef {
        let values: Vec<String> = (0..100).map(|i| format!("v{i}")).collect();
        Arc::new(
            DictionaryArray::<Int8Type>::try_new(
                Int8Array::from(keys),
                Arc::new(StringArray::from(values)),
            )
            .unwrap(),
        )
    }

    fn dictionary_strings(array: &dyn Array) -> Vec<Option<&str>> {
        array
            .as_dictionary::<Int8Type>()
            .downcast_dict::<StringArray>()
            .unwrap()
            .into_iter()
            .collect()
    }

    #[test]
    fn test_merge_dictionaries_whose_combined_values_overflow_the_key_type() {
        let mask = BooleanArray::from(vec![Some(true), Some(false), None, Some(true), Some(false)]);
        let truthy = overflowing_dictionary(vec![Some(0), None, Some(2)]);
        let falsy = overflowing_dictionary(vec![Some(10), Some(20), Some(30)]);
        let truthy_scalar = Scalar::new(overflowing_dictionary(vec![Some(7)]));
        let falsy_scalar = Scalar::new(overflowing_dictionary(vec![Some(5)]));

        let check =
            |truthy_datum: &dyn Datum, falsy_datum: &dyn Datum, expected: [Option<&str>; 5]| {
                let merged = merge(&mask, truthy_datum, falsy_datum).unwrap();
                assert_eq!(merged.data_type(), truthy.data_type());
                assert_eq!(dictionary_strings(merged.as_ref()), expected);
            };
        check(
            &truthy,
            &falsy,
            [Some("v0"), Some("v10"), Some("v20"), None, Some("v30")],
        );
        check(
            &truthy,
            &falsy_scalar,
            [Some("v0"), Some("v5"), Some("v5"), None, Some("v5")],
        );
        check(
            &truthy_scalar,
            &falsy,
            [
                Some("v7"),
                Some("v10"),
                Some("v20"),
                Some("v7"),
                Some("v30"),
            ],
        );
    }

    #[test]
    fn test_merge_n_dictionaries_whose_combined_values_overflow_the_key_type() {
        let a = overflowing_dictionary(vec![Some(0), Some(1)]);
        let b = overflowing_dictionary(vec![Some(50), None]);
        let indices = vec![Some(1), None, Some(0), Some(0), Some(1), None];

        let merged = merge_n(&[a.as_ref(), b.as_ref()], &indices).unwrap();

        assert_eq!(merged.data_type(), a.data_type());
        assert_eq!(
            dictionary_strings(merged.as_ref()),
            [Some("v50"), None, Some("v0"), Some("v1"), None, None]
        );
    }
