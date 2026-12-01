"""Compile actual game sources and run portable behavior tests using Roblox Luau.

The CLI sandbox has no dofile. Bundle literal source-module loads into functions,
leaving the tested module bodies and test assertions unchanged. This executes
Luau semantics, but does not simulate Roblox services, physics or clients.
"""
import argparse
from pathlib import Path
import re
import subprocess
import tempfile

def bundle_test(path):
    def module(match):
        relative = match.group(1)
        if not re.fullmatch(r"src/[A-Za-z0-9_.-]+[.]lua", relative):
            raise ValueError(f"Unsupported test module path: {relative}")
        source = Path(relative).read_text()
        return "(function()\n" + source + "\nend)()"
    text = re.sub(r'dofile\("([^"]+)"\)', module, path.read_text())
    if "dofile(" in text:
        raise ValueError(f"Unbundled dofile call in {path}")
    return text

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bin", required=True, type=Path)
    options = parser.parse_args()
    compiler = options.bin / "luau-compile"
    interpreter = options.bin / "luau"
    sources = sorted(Path("src").glob("*.lua"))
    tests = sorted(Path("tests").glob("*_test.lua"))
    if not sources or not tests:
        raise RuntimeError("No source files or behavior tests found")
    for path in sources:
        subprocess.run([str(compiler), str(path)], stdout=subprocess.DEVNULL, check=True)
    print(f"PASS: compiled {len(sources)} source files with Roblox Luau", flush=True)
    harnesses = sorted(Path("tests/studio").glob("*.lua"))
    for path in harnesses:
        subprocess.run([str(compiler), str(path)], stdout=subprocess.DEVNULL, check=True)
    print(f"PASS: compiled {len(harnesses)} Studio harness files (engine execution is separate)", flush=True)
    with tempfile.TemporaryDirectory(prefix="storm-luau-") as directory:
        for path in tests:
            bundled = Path(directory) / path.name
            bundled.write_text(bundle_test(path))
            print(f"Running {path} with Roblox Luau", flush=True)
            subprocess.run([str(interpreter), str(bundled)], check=True)
    print(f"PASS: {len(tests)} behavior suites in Roblox Luau", flush=True)

if __name__ == "__main__":
    main()
