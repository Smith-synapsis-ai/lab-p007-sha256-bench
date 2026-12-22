"""Tiny check helper for Python probe programs (Smith Lab, LAB-P007)."""
import re
import sys
import traceback

HEX64 = re.compile(r"^[0-9a-f]{64}$")


def _clean(s):
    return str(s).replace("|", "/").replace("\n", " ")[:350]


def check(name, ok, detail="", main=True):
    print(f"CHECK|{1 if ok else 0}|{_clean(name)}|{_clean(detail)}|{1 if main else 0}", flush=True)
    return ok


def step(name, fn, main=True):
    """Run fn(); it returns (ok, detail) or raises. Returns (ok, value-or-None)."""
    try:
        ok, detail = fn()
        check(name, ok, detail, main)
        return ok
    except Exception as e:  # noqa: BLE001
        traceback.print_exc()
        check(name, False, f"{type(e).__name__}: {e}", main)
        return False


def short(h):
    return f"{h[:8]}…{h[-4:]}" if h and len(h) > 12 else str(h)


def done():
    print("DONE", flush=True)
    sys.exit(0)
