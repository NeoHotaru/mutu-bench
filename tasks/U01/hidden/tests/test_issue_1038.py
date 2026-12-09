# SPDX-License-Identifier: MIT
"""
Hidden regression tests for attrs issue #1038 (mutu-bench track U).

Zero-argument ``super()`` (and the implicit ``__class__`` cell it uses) inside
a *decorated* method of a slotted class.

Oracle for every test: the very same class definitions built with
``slots=False``.  A dict class is not replaced by attrs, so its ``__class__``
cell already points at the final class and the methods behave as written
(the issue and the maintainer both name ``slots=False`` / ``super(B, self)``
as the working forms).  Each test computes the expected value from that
dict-class build and requires the slotted build to give the same value while
still being a slotted class.
"""

import functools

import attrs


def _assert_slotted(cls):
    assert "__slots__" in cls.__dict__
    assert not hasattr(cls(), "__dict__")


# 1. The reproduction from the issue: a plain closure decorator without
#    functools.wraps.


def decorated(method):
    def wrapped(self, *args, **kwargs):
        return method(self, *args, **kwargs)

    return wrapped


def _issue_classes(slots):
    calls = []

    @attrs.define(slots=slots)
    class A:
        def f(self):
            calls.append("A.f")

    @attrs.define(slots=slots)
    class B(A):
        @decorated
        def f(self):
            super().f()
            calls.append("B.f")

    return B, calls


def test_issue_example():
    """
    The issue's code: B().f() must call A.f through super() instead of
    raising TypeError, exactly like the slots=False class.
    """
    DictB, dict_calls = _issue_classes(slots=False)
    DictB().f()

    B, calls = _issue_classes(slots=True)
    B().f()

    assert calls == dict_calls == ["A.f", "B.f"]
    _assert_slotted(B)


# 2. A decorator written with functools.wraps, arguments passed through.


def logged(func):
    @functools.wraps(func)
    def wrapper(*args, **kwargs):
        return func(*args, **kwargs)

    return wrapper


def _wraps_classes(slots):
    @attrs.define(slots=slots)
    class Base:
        x: int = 1

        def scale(self, n, *, by=2):
            return (self.x + n) * by

    @attrs.define(slots=slots)
    class Child(Base):
        y: int = 10

        @logged
        def scale(self, n, *, by=2):
            return super().scale(n, by=by) + self.y

    return Child


def test_functools_wraps_decorator():
    expected = _wraps_classes(slots=False)(x=3).scale(4, by=5)

    Child = _wraps_classes(slots=True)

    assert Child(x=3).scale(4, by=5) == expected == 45
    _assert_slotted(Child)


# 3. Two stacked decorators from a decorator factory (closures two levels
#    deep, no functools.wraps).


def tagged(tag):
    def decorator(func):
        def wrapper(self, *args, **kwargs):
            return f"{tag}({func(self, *args, **kwargs)})"

        return wrapper

    return decorator


def _stacked_classes(slots):
    @attrs.define(slots=slots)
    class Base:
        def name(self):
            return "Base"

    @attrs.define(slots=slots)
    class Child(Base):
        @tagged("outer")
        @tagged("inner")
        def name(self):
            return "Child>" + super().name()

    return Child


def test_stacked_decorator_factories():
    expected = _stacked_classes(slots=False)().name()

    Child = _stacked_classes(slots=True)

    assert Child().name() == expected == "outer(inner(Child>Base))"
    _assert_slotted(Child)


# 4. A decorated function wrapped in classmethod.


def _classmethod_classes(slots):
    @attrs.define(slots=slots)
    class Base:
        x: int = 0

        @classmethod
        def create(cls, v):
            return cls(x=v)

    @attrs.define(slots=slots)
    class Child(Base):
        @classmethod
        @logged
        def create(cls, v):
            return super().create(v * 10)

    return Child


def test_decorated_classmethod():
    DictChild = _classmethod_classes(slots=False)
    dict_made = DictChild.create(4)
    assert type(dict_made) is DictChild

    Child = _classmethod_classes(slots=True)
    made = Child.create(4)

    assert type(made) is Child
    assert made.x == dict_made.x == 40
    _assert_slotted(Child)


# 5. A decorated function used as a property getter.


def _property_classes(slots):
    @attrs.define(slots=slots)
    class Base:
        name: str = "base"

        @property
        def label(self):
            return "<" + self.name + ">"

    @attrs.define(slots=slots)
    class Child(Base):
        @property
        @logged
        def label(self):
            return super().label.upper()

    return Child


def test_decorated_property():
    expected = _property_classes(slots=False)(name="abc").label

    Child = _property_classes(slots=True)

    assert Child(name="abc").label == expected == "<ABC>"
    _assert_slotted(Child)


# 6. functools.cache: the wrapper is not a Python function and has no
#    closure of its own (raised in the issue thread as the same problem).


def _cache_classes(slots):
    @attrs.define(slots=slots, frozen=True)
    class Base:
        x: int = 1

        def total(self, n):
            return self.x + n

    @attrs.define(slots=slots, frozen=True)
    class Child(Base):
        @functools.cache
        def total(self, n):
            return super().total(n) * 2

    return Child


def test_functools_cache_method():
    expected = _cache_classes(slots=False)(x=5).total(2)

    Child = _cache_classes(slots=True)
    c = Child(x=5)

    assert c.total(2) == expected == 14
    assert c.total(2) == 14
    _assert_slotted(Child)


# 7. The __class__ cell itself, read in a decorated method (no super()).


def _dunder_class_classes(slots):
    @attrs.define(slots=slots)
    class Base:
        pass

    @attrs.define(slots=slots)
    class Child(Base):
        @logged
        def which(self):
            return __class__

    return Child


def test_dunder_class_in_decorated_method():
    DictChild = _dunder_class_classes(slots=False)
    assert DictChild().which() is DictChild

    Child = _dunder_class_classes(slots=True)

    assert Child().which() is Child
    _assert_slotted(Child)
