#!/usr/bin/env python3
"""Run the SwanList performance suite in Release and summarize its measurements."""

import argparse
from collections import defaultdict
from pathlib import Path
import statistics
import subprocess
import sys


def parse_arguments():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-n", "--iterations", type=int, default=5)
    parser.add_argument("-o", "--output", type=Path, default=Path("BENCHMARK_REPORT.md"))
    parser.add_argument("--scratch-path", type=Path)
    args = parser.parse_args()
    if args.iterations < 1:
        parser.error("--iterations must be greater than zero")
    return args


def run_tests(command):
    result = subprocess.run(command, capture_output=True, text=True)
    output = result.stdout + result.stderr
    if result.returncode:
        print(output, file=sys.stderr)
        raise SystemExit(result.returncode)

    samples = {}
    for line in output.splitlines():
        if line.startswith("SWANLIST_BENCHMARK "):
            _, workload, lock, duration = line.split()
            samples[workload, lock] = float(duration)
    if not samples:
        raise SystemExit("The test run returned no SwanList benchmark measurements.")
    return samples


def main():
    args = parse_arguments()
    package = Path(__file__).resolve().parents[1]
    command = [
        "swift", "test", "--package-path", str(package),
        "-c", "release", "--filter", "AllPerformanceTests",
    ]
    if args.scratch_path:
        command.extend(["--scratch-path", str(args.scratch_path.resolve())])

    print("Building the Release tests and running a warm-up.", flush=True)
    warmup = run_tests(command)
    measurements = defaultdict(list)

    for index in range(1, args.iterations + 1):
        print(f"Sample {index}/{args.iterations}", flush=True)
        sample = run_tests([*command, "--skip-build"])
        if sample.keys() != warmup.keys():
            raise SystemExit("A benchmark run returned a different set of measurements.")
        for key, elapsed in sample.items():
            measurements[key].append(elapsed)

    report = [
        "# SwanList benchmark results",
        "",
        f"Release build on macOS, with {args.iterations} measured runs after one warm-up.",
        "",
        "| Workload | Lock | Median | Min | Max |",
        "| --- | --- | ---: | ---: | ---: |",
    ]
    for (workload, lock), timings in sorted(measurements.items()):
        report.append(
            f"| {workload} | `{lock}` | {statistics.median(timings):.6f} s | "
            f"{min(timings):.6f} s | {max(timings):.6f} s |"
        )

    report.extend([
        "",
        "`concurrent-long-read-handlers` uses a synthetic wait inside each handler to measure "
        "read-lock overlap. `concurrent-traversal` measures list scans without a delay.",
    ])
    text = "\n".join(report) + "\n"
    args.output.write_text(text, encoding="utf-8")
    print(text, end="")


if __name__ == "__main__":
    main()
