# mypy: allow-untyped-defs
"""Hidden regression tests for pytest issue #5997 (mutu-bench track U).

A reference to ``sys.stdout`` / ``sys.stderr`` (or their ``.buffer``) that was
taken before the test started -- at import, in a conftest, in a session
fixture -- is written to inside a test that uses ``capfd``/``capfdbinary``.
pytest shows that output in its "Captured ... call" report, but the fixture
does not return it.

Oracle: every inner test file below passes unchanged when the inner run uses
``-s`` (no global capture); a maintainer stated that capfd should handle this
case.  Each hidden test runs the inner file in a subprocess with the default
capture settings and requires it to pass.
"""

from __future__ import annotations

from _pytest.pytester import Pytester


def _run(pytester: Pytester, passed: int) -> None:
    result = pytester.runpytest_subprocess("-p", "no:cacheprovider")
    result.assert_outcomes(passed=passed)


def test_issue_example_saved_stdout_buffer(pytester: Pytester) -> None:
    """The maintainer's reproduction from the issue, unchanged."""
    pytester.makepyfile(
        """
        import sys

        x = sys.stdout.buffer

        def test(capfd):
            x.write(b'wat\\n')
            x.flush()
            assert capfd.readouterr().out
        """
    )
    _run(pytester, passed=1)


def test_saved_stderr_buffer(pytester: Pytester) -> None:
    pytester.makepyfile(
        """
        import sys

        err_buf = sys.stderr.buffer

        def test_err(capfd):
            err_buf.write(b"oops\\n")
            err_buf.flush()
            assert capfd.readouterr().err == "oops\\n"
        """
    )
    _run(pytester, passed=1)


def test_saved_text_stream(pytester: Pytester) -> None:
    pytester.makepyfile(
        """
        import sys

        out = sys.stdout

        def test_text(capfd):
            out.write("text line\\n")
            out.flush()
            assert capfd.readouterr().out == "text line\\n"
        """
    )
    _run(pytester, passed=1)


def test_saved_buffer_capfdbinary(pytester: Pytester) -> None:
    pytester.makepyfile(
        """
        import sys

        x = sys.stdout.buffer

        def test_bin(capfdbinary):
            x.write(b"\\x00bin\\n")
            x.flush()
            assert capfdbinary.readouterr().out == b"\\x00bin\\n"
        """
    )
    _run(pytester, passed=1)


def test_logging_handler_created_at_import(pytester: Pytester) -> None:
    """A StreamHandler bound to sys.stderr when the module is imported."""
    pytester.makepyfile(
        """
        import logging
        import sys

        log = logging.getLogger("hidden_5997")
        log.addHandler(logging.StreamHandler(sys.stderr))
        log.setLevel(logging.INFO)
        log.propagate = False

        def test_log(capfd):
            log.warning("handler message")
            assert capfd.readouterr().err == "handler message\\n"
        """
    )
    _run(pytester, passed=1)


def test_stream_saved_by_session_fixture(pytester: Pytester) -> None:
    """The reference is taken during fixture setup, not at import."""
    pytester.makepyfile(
        """
        import sys
        import pytest

        @pytest.fixture(scope="session")
        def report_stream():
            return sys.stderr

        def test_report(report_stream, capfd):
            print("report", file=report_stream, flush=True)
            assert capfd.readouterr().err == "report\\n"
        """
    )
    _run(pytester, passed=1)


def test_stream_saved_in_conftest(pytester: Pytester) -> None:
    """The reference is taken while the rootdir conftest.py is loaded."""
    pytester.makeconftest(
        """
        import sys

        SAVED = sys.stdout
        """
    )
    pytester.makepyfile(
        """
        import conftest

        def test_conftest_saved(capfd):
            conftest.SAVED.write("from conftest\\n")
            conftest.SAVED.flush()
            assert capfd.readouterr().out == "from conftest\\n"
        """
    )
    _run(pytester, passed=1)


def test_saved_buffer_in_consecutive_tests(pytester: Pytester) -> None:
    """Each capfd test sees exactly its own output, also after a test without capfd."""
    pytester.makepyfile(
        """
        import sys

        x = sys.stdout.buffer

        def test_first(capfd):
            x.write(b"one\\n")
            x.flush()
            assert capfd.readouterr().out == "one\\n"

        def test_plain():
            x.write(b"between\\n")
            x.flush()

        def test_second(capfd):
            x.write(b"two\\n")
            x.flush()
            assert capfd.readouterr().out == "two\\n"
        """
    )
    _run(pytester, passed=3)
