-module(u05_ffi).
-export([print/1, int_to_string/1]).

print(String) ->
    io:put_chars([String, "\n"]),
    nil.

int_to_string(Int) ->
    integer_to_binary(Int).
