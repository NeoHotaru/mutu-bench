The following bug was reported against attrs (the Python library), whose repository is checked out in `/work`. Below is the issue as it reads on the project's tracker on 2026-12-09: the report and every comment, in order, with each author shown by role instead of username. The issue is still open. Fix the bug.

# TypeError when calling super() in decorated method

Labels: Bug

**Reported by a user, 2022-10-06**

Following code:
```python
import attrs


def decorated(method):
    def wrapped(self, *args, **kwargs):
        return method(self, *args, **kwargs)

    return wrapped


@attrs.define()
class A:
    def f(self):
        pass


@attrs.define()
class B(A):
    @decorated
    def f(self):
        super().f()


B().f()
```
raises following error
```
TypeError: super(type, obj): obj must be an instance or subtype of type
```
If I use `super(B, self)`, everything works just fine.

---

**Comment by a maintainer, 2022-10-06**

This problem is related to cell rewriting for slotted classes. Put simply we have to cheat a bit to make them work by rewriting method contents.

You get the same behavior with dataclasses:

```python
@dataclasses.dataclass(slots=True)
class C:
    @decorated
    def f(self):
        super().f()
```

```
TypeError: super(type, obj): obj must be an instance or subtype of type
```

Short fixes:

- don't use super that way
- disable slots (`@attrs.define(slots=False)`)

Long-term fixes:

- open a bug on CPython for the dataclasses case and we'll steal it from them
- convince @Tinche to fix it for attrs right away ;)

I'm a bit dubious if it's actually possible to fix tho. :-/ **Maybe**, if `functools.wraps` is used and we follow the `__wrapped__` attributes?

---

**Comment by the reporter (user), 2022-10-06**

Thanks for the quick response! I'll use `super(B, self)` for now.

---

**Comment by a user, 2025-06-20**

I made a few experiments:

**Environment:**

- python: 3.12.10
- attrs: 25.3.0
- wrapt: 1.17.2

<details>

<summary> Same bug as above (click to expand) </summary>

```python
from collections.abc import Callable

import attrs


def decorator[**P, T](func: Callable[P, T]) -> Callable[P, T]:
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> T:
        print("wrapper()")
        return func(*args, **kwargs)

    return wrapper


@attrs.define
class A:
    def fun(self) -> None:
        print("A.fun()")


@attrs.define
class B(A):
    @decorator
    def fun(self) -> None:
        super().fun()
        print("B.fun()")


b = B()
b.fun()  # TypeError: super(type, obj): obj must be an instance or subtype of type
```

</details>

<details>

<summary> To my surprise, it works. (click to expand) </summary>

```python
from collections.abc import Callable

import attrs


def decorator[**P, T](func: Callable[P, T]) -> Callable[P, T]:
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> T:
        print("wrapper()")
        return func(*args, **kwargs)

    return wrapper


@attrs.define
class A:
    def fun(self) -> None:
        print("A.fun()")


@attrs.define
class B(A):
    @decorator
    def fun(self) -> None:
        super().fun()
        print("B.fun()")

    def fun_b(self) -> None:
        super().fun()  # ! won't work without this line
        print("B.fun_b()")


b = B()
b.fun()  # It works!
```

</details>

<details>

<summary> wrapt makes everything just fine (click to expand) </summary>

```python
from typing import Any

import attrs
import wrapt


@wrapt.decorator
def decorator(wrapped, instance, args, kwargs) -> Any:
    print("decorator()")
    return wrapped(*args, **kwargs)


@attrs.define
class A:
    def fun(self) -> None:
        print("A.fun()")


@attrs.define
class B(A):
    @decorator
    def fun(self) -> None:
        super().fun()
        print("B.fun()")


b = B()
b.fun()  # It works!
```

</details>

Quoting from [`wrapt`](https://github.com/GrahamDumpleton/wrapt):

> The **wrapt** module focuses very much on correctness. It therefore goes way beyond existing mechanisms such as `functools.wraps()` to ensure that decorators preserve introspectability, signatures, type checking abilities etc. The decorators that can be constructed using this module will work in far more scenarios than typical decorators and provide more predictable and consistent behavior.

I don't know how [`wrapt`](https://github.com/GrahamDumpleton/wrapt) works. Hope this is useful for this issue.

---

**Comment by the same maintainer as above, 2025-07-27**

Yeah I've been using wrapt a lot too. The frustrating part is that currently we have to choose between runtime correctness (wrapt) and good type hints (functools). At least AFAIK, there's no way to use ParamSpec. :(

---

**Comment by a contributor, 2025-09-24**

There's already special-cased support updating cells/closures/`__class__` for `@staticmethod` and `@classmethod` (3040bdab), `@property` (9de675f4), and `@cached_property` (597c3a8a). Those decorators are all built-in, but obviously this is a recurring problem with decorator/wrapper-like facilities, `attrs`, `__slots__`, and `super()`.

Even with all of those special cases, there's currently  no support for `functools._lru_cache_wrapper` (the product of `@functools.[lru_]cache`), so caching methods can't use the zero-arg form of `super()`.

Perhaps the solution is to examine each layer in the `__wrapped__` chain. Any cell, anywhere having the not-yet-attrs-processed class as its value can (and likely must) be updated, regardless of how it's discovered. Following the `__wrapped__` chain seems like a reasonable approach that should catch just about everything (other than `<property>.fget/fset/fdel`), eliminating the need for the special cases added in 3040bdab and 597c3a8a.

A less-than-beautiful solution which would work perfectly (at least, on CPython) would be to loop through `gc.get_referrers(old_class)` and amend every `cell: CellType` having `cell.cell_value is old_class`. That's probably much too slow for production, but it might be useful when testing that nothing has been missed.

---

**Comment by the same contributor as above, 2025-09-24**

Another approach for testing: use a weak reference to verify the old class gets cleaned up. 

A dead weakref is proof an object has been freed, but a live weakref isn't conclusive: the object might actually be live, or it might be unreachable but caught in a reference cycle. Calling `gc.collect()` removes the ambiguity, but it's very slow. Since refcounting is usually enough to trigger deletion (no GC run required), I usually check the weakref first; only if it's live would I call `gc.collect()` and check again.

---

Fix the bug in `/work`. Your work is checked with hidden regression tests, together with the project's existing tests.
