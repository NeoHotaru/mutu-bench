The following feature was requested for simdjson, whose repository is checked out in `/work`. Implement it.

---

# On-Demand getters for narrower integers and for `std::float32_t` / `std::float64_t`

The On-Demand API reads numbers as `uint64_t`, `int64_t`, `uint32_t`, `int32_t`, `double` and `float`. It has no
getters for 8-bit and 16-bit integers, and none for the C++23 fixed-width floating-point types. Please add them.

## Narrower integers

- Add `get_uint8()`, `get_int8()`, `get_uint16()` and `get_int16()` to `ondemand::value`, `ondemand::document` and
  `ondemand::document_reference`, and to their `simdjson_result` wrappers (`simdjson_result<ondemand::value>`,
  `simdjson_result<ondemand::document>`, `simdjson_result<ondemand::document_reference>`). They return
  `simdjson_result<uint8_t>`, `simdjson_result<int8_t>`, `simdjson_result<uint16_t>` and `simdjson_result<int16_t>`.
- `get<T>()` and `get(T&)` accept `uint8_t`, `int8_t`, `uint16_t` and `int16_t` as well.
- An integer that does not fit in the requested type is `NUMBER_OUT_OF_RANGE`. Otherwise the new getters behave like
  `get_uint32()` and `get_int32()`: a value that is not an integer (a number such as `1.0` or `1e2`, a string, a
  boolean, `null`, an array, an object) is `INCORRECT_TYPE`, and a negative number passed to an unsigned getter is
  `INCORRECT_TYPE`, as it is for `get_uint32()`.

## `std::float32_t` and `std::float64_t`

- When `<stdfloat>` provides them, add `get_float32()` (returning `simdjson_result<std::float32_t>`) and
  `get_float64()` (returning `simdjson_result<std::float64_t>`) to the same six classes, and accept `std::float32_t`
  and `std::float64_t` in `get<T>()` and `get(T&)`.
- Define the macros `SIMDJSON_SUPPORTS_FLOAT32_T` and `SIMDJSON_SUPPORTS_FLOAT64_T` to `1` when these getters are
  available and to `0` otherwise, so that user code can test them with `#if`.
- `get_float32()` gives the binary32 value nearest to the JSON number, as `get_float()` does (rounded once, never
  through binary64 first), and fails with the same errors as `get_float()`. `get_float64()` gives the same value and
  the same errors as `get_double()`.
- `std::float32_t` read through the generic C++20 deserialization (a direct `simdjson::deserialize(value, x)` call,
  or a container such as `get<std::vector<std::float32_t>>()`) is the nearest binary32 value too. Today such a value
  is rounded twice.

Out of scope, matching the existing 32-bit getters: no DOM API and no `_in_string` variants. The amalgamated single
header in `singleheader/` does not need to be regenerated.

## Build and checking

`/work/build` is a configured and built developer build (`-DSIMDJSON_DEVELOPER_MODE=ON -DSIMDJSON_CXX_STANDARD=23`,
GCC 14.3 on the `PATH`, C++23, so `<stdfloat>` provides both types). Your work is checked with hidden tests built in
that configuration, and the existing test suite (`ctest` in `/work/build`) must keep passing.
