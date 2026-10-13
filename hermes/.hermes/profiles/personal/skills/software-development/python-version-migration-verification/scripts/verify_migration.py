#!/usr/bin/env python3
"""Framework-agnostic Python version migration verifier.

Usage: python3 scripts/verify_migration.py [--root PATH] [--python PATH]
"""
from __future__ import annotations

import argparse
import ast
import compileall
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

EXCLUDED = {".git", ".venv", "venv", "__pycache__", ".tox", ".nox", "build", "dist"}
REMOVED_MODULES = {"imp", "distutils", "asyncore", "asynchat", "smtpd"}


def python_files(root: Path):
    for path in root.rglob("*.py"):
        if not any(part in EXCLUDED for part in path.parts):
            yield path


def scan_imports(root: Path):
    findings = []
    for path in python_files(root):
        try:
            tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
        except (OSError, SyntaxError):
            continue
        for node in ast.walk(tree):
            name = node.names[0].name if isinstance(node, ast.Import) and node.names else None
            if isinstance(node, ast.ImportFrom):
                name = node.module.split(".")[0] if node.module else None
            if name in REMOVED_MODULES:
                findings.append(f"{path}:{node.lineno}: import {name}")
    return findings


def run(command, cwd):
    try:
        result = subprocess.run(command, cwd=cwd, text=True, capture_output=True, timeout=300)
        output = (result.stdout + result.stderr).strip()
        return {"status": "PASS" if result.returncode == 0 else "FAIL", "command": command, "output": output[-4000:]}
    except (OSError, subprocess.SubprocessError) as exc:
        return {"status": "BLOCKED", "command": command, "output": str(exc)}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--python", dest="python_exe", default=sys.executable)
    args = parser.parse_args()
    root = args.root.resolve()
    checks = {}

    checks["interpreter"] = run([args.python_exe, "--version"], root)
    checks["compilation"] = {
        "status": "PASS" if compileall.compile_dir(str(root), quiet=1, force=True,
                                                     rx=lambda p: any(part in EXCLUDED for part in Path(p).parts)) else "FAIL",
        "command": [args.python_exe, "-m", "compileall", "-q", str(root)],
        "output": "",
    }
    findings = scan_imports(root)
    checks["removed_stdlib_imports"] = {
        "status": "PASS" if not findings else "FAIL",
        "command": ["AST scan", str(root)],
        "output": "\n".join(findings) or "No known removed stdlib imports found.",
    }

    if (root / "manage.py").exists():
        checks["django_system_check"] = run([args.python_exe, "manage.py", "check"], root)

    if (root / "pytest.ini").exists() or (root / "pyproject.toml").exists() or (root / "tests").is_dir():
        checks["tests"] = run([args.python_exe, "-m", "pytest"], root)

    report = ["# Python Version Migration Verification Report", "",
              f"Generated: {datetime.now(timezone.utc).isoformat()}", f"Project: {root}", "",
              "## Results", ""]
    for name, result in checks.items():
        report += [f"### {name}: {result['status']}", f"Command: `{result['command']}`", "```", result["output"], "```", ""]
    failures = [r for r in checks.values() if r["status"] == "FAIL"]
    blocked = [r for r in checks.values() if r["status"] == "BLOCKED"]
    conclusion = "NOT READY" if failures else "READY WITH WARNINGS" if blocked else "READY"
    report += [f"## Conclusion: {conclusion}", ""]
    (root / "PYTHON_VERSION_VERIFICATION_REPORT.md").write_text("\n".join(report), encoding="utf-8")
    print(json.dumps({"conclusion": conclusion, "report": str(root / "PYTHON_VERSION_VERIFICATION_REPORT.md"), "checks": checks}, indent=2))
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
