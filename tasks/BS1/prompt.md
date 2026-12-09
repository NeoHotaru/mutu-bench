The following bug was reported against the repository in `/work` (Nushell). Fix it.
Your work is checked with hidden regression tests, together with the repository's existing tests.

---

## `finally` in nested `try` doesn't run

### Describe the bug

This pattern doesn't trigger `finally`:

```nushell
try { 
  try { error make bad } finally { print "not working" } # finally is skipped
} catch {
  "outer"
}
``` 

### How to reproduce

Run the code above

### Expected behavior

I expected nu to print "not working"

---

## Related cases found by the maintainers

While looking into this report, the maintainers found more problems in how `try` / `catch` / `finally` are
left. All of the following must behave as in the "Expected" column:

| Code | Before | Expected |
|---|---|---|
| `try { error make {msg: a} } finally { print f }; print AFTER` | prints `f`, then `AFTER`, *then* raises the error | `f`, then the error |
| `def foo [] { try { return 1 } finally { print f }; print AFTER; 2 }` | prints `f`, `AFTER`, returns 1 | `f`, returns 1 |
| `try { try { err } catch { error make {msg: b} } finally { print f } } catch { … }` | `f` never printed | `f`, then outer catch |
| `try { try { err } finally { error make {msg: b} } } catch {\|e\| print $e.msg }` | prints `a` (finally never ran) | prints `b` |
| `try { try { try { err } finally { print 1 } } finally { print 2 } } catch { print 3 }` | only `3` | `1`, `2`, `3` |
| `for x in [1 2] { try { break } finally { print f } }` | `f` never printed | `f` |
| `try { for x in [1] { try { break } finally {} }; error make {msg: x} } catch { print caught }` | `break` popped the **outer catch** instead, error escapes | `caught` |
| `for x in [1 2] { try { break } finally { print f } }; try { error make {msg: x} } catch {}` | the stale `finally` fires on the later, unrelated error | nothing extra |

(`err` stands for an error such as `error make {msg: a}`.)

Expected behaviour in short: `finally` always runs, in the right order, however a `try` block is left.

- A `finally` block inside a nested `try` must run when an outer `try { } catch { }` catches the error. Every
  `finally` between the error and the `catch` that handles it runs, innermost first.
- After an error or `return` inside `try { } finally { }`, the statements following the `try` expression must not
  keep executing before the error or return takes effect.
- `finally` must also run when the error is raised inside a `catch` block or inside another `finally` block and
  then caught further out. An error raised in `finally` replaces the original error, as before.
- `break` and `continue` inside `try { } finally { }` run the `finally` block on their way to the loop. They must
  not skip it, must not pop an enclosing `catch` handler, and must not leave a handler behind that fires on a
  later, unrelated error in the same block.
- `$in` inside a `finally` block is always defined: the value produced by `try`/`catch` on success, the error
  record on the error path, and `nothing` for `return`, `exit`, `break` and `continue`. The block's optional
  parameter (`finally {|x| ... }`) receives the same value.

Examples of the expected behaviour:

```nushell
> try { try { error make {msg: bad} } finally { print "inner finally" } } catch { print "outer catch" }
inner finally
outer catch

> try { try { try { error make {msg: a} } finally { print 1 } } finally { print 2 } } catch { print 3 }
1
2
3

> try { try { error make {msg: a} } finally { error make {msg: b} } } catch {|e| print $e.msg }
b

> for x in [1 2] { try { break } finally { print "finally" } }; print "done"
finally
done

> for x in [1 2] { try { continue } finally { print $"finally ($x)" } }; print "done"
finally 1
finally 2
done

> def foo [] { try { return 1 } finally { print "f" }; print "AFTER"; 2 }; foo
f
1

> try { error make {msg: a} } finally { print "f" }; print "AFTER"
f
Error: nu::shell::error
  × a
```
