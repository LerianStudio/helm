#!/usr/bin/env python3
"""The PrometheusRule the chart renders passes `promtool check rules` and the
product's promtool tests, and nobody hand-edited the generated files.

Standard library only. PROMTOOL points at a promtool binary; without it the
pinned release is downloaded (linux-amd64) and checked against its sha256.
"""
import hashlib
import io
import os
import pathlib
import platform
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request

CHART = pathlib.Path(__file__).resolve().parent.parent
RULES = CHART / "files" / "alerts" / "ccs-rules.yaml"
TESTS = CHART / "tests" / "alerts" / "ccs-rules.test.yaml"
BASE_VALUES = CHART / "tests" / "values" / "boot-contract.yaml"

VERSION = "3.14.0"
SHA256 = "f665c6da19eb7ba399c915d30c7d9793c9b417bf8a749b504bc470678631478d"


def check_generated(path):
    """Line 2 of a generated file carries the sha256 of everything after it."""
    _, header, body = path.read_text(encoding="utf-8").split("\n", 2)
    if header != "# body-sha256: " + hashlib.sha256(body.encode("utf-8")).hexdigest():
        sys.exit(f"{path.name}: the body does not match its sha256 header; "
                 "this is a generated file, do not edit it by hand")


def promtool(work):
    given = os.environ.get("PROMTOOL")
    if given:
        return given
    if platform.system() != "Linux" or platform.machine() != "x86_64":
        sys.exit(f"set PROMTOOL to a promtool {VERSION} binary (the download is linux-amd64 only)")
    name = f"prometheus-{VERSION}.linux-amd64"
    url = f"https://github.com/prometheus/prometheus/releases/download/v{VERSION}/{name}.tar.gz"
    with urllib.request.urlopen(url, timeout=300) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != SHA256:
        sys.exit("promtool tarball checksum mismatch")
    target = work / "promtool"
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        target.write_bytes(tar.extractfile(f"{name}/promtool").read())
    target.chmod(0o755)
    return str(target)


def render_spec():
    """The rendered PrometheusRule spec, as the lines of a Prometheus rules file."""
    args = [
        "helm", "template", "br-ccs", str(CHART), "-f", str(BASE_VALUES),
        "--set", "monitoring.prometheusRule.enabled=true",
        "--set-string", "brCcs.configmap.ENABLE_TELEMETRY=true",
        "--set-string", "brCcs.configmap.BATCH_SCHEDULER_ENABLED=true",
        "-s", "templates/prometheusrule.yaml",
    ]
    result = subprocess.run(args, capture_output=True, text=True, encoding="utf-8")
    if result.returncode != 0:
        sys.exit("helm template failed:\n" + result.stderr)
    lines = result.stdout.splitlines()
    return [line[2:] for line in lines[lines.index("spec:") + 1:]]


def without_annotations(spec):
    """The product tests expect alerts by labels only, so drop the annotations."""
    bare, skip = [], None
    for line in spec:
        indent = len(line) - len(line.lstrip())
        if skip is not None and (not line.strip() or indent > skip):
            continue
        skip = indent if line.strip() == "annotations:" else None
        if skip is None:
            bare.append(line)
    return bare


def main():
    check_generated(RULES)
    check_generated(TESTS)
    spec = render_spec()
    with tempfile.TemporaryDirectory() as tmp:
        work = pathlib.Path(tmp)
        (work / "groups.yaml").write_text("\n".join(spec) + "\n", encoding="utf-8")
        # The name the generated test file lists under rule_files.
        (work / "ccs-rules.bare.yaml").write_text(
            "\n".join(without_annotations(spec)) + "\n", encoding="utf-8")
        shutil.copy(TESTS, work / "ccs-rules.test.yaml")
        tool = promtool(work)
        subprocess.run([tool, "check", "rules", "groups.yaml"], cwd=work, check=True)
        subprocess.run([tool, "test", "rules", "ccs-rules.test.yaml"], cwd=work, check=True)


if __name__ == "__main__":
    main()
