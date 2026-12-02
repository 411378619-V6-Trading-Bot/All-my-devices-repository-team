import argparse, json, hashlib, re, subprocess, shutil
from pathlib import Path
from datetime import datetime, timezone
from uuid import uuid4

SKIP = {".git", ".venv", "venv", "node_modules", "vendor", "dist", "build"}

def scan(root):
    root = Path(root).resolve()
    components, manifests, errors = [], [], []
    for p in root.rglob("*"):
        if not p.is_file() or any(x in SKIP for x in p.parts):
            continue
        rel = str(p.relative_to(root))
        name = p.name
        ecosystem = None
        packages = []
        try:
            if name == "requirements.txt":
                ecosystem = "pypi"
                for line in p.read_text(errors="replace").splitlines():
                    m = re.match(r"\\s*([A-Za-z0-9_.-]+)\\s*(?:==|>=|~=|<=)\\s*([\\w.*+-]+)", line)
                    if m:
                        packages.append((m.group(1), m.group(2)))
            elif name == "package.json":
                ecosystem = "npm"
                data = json.loads(p.read_text())
                for section in ("dependencies", "devDependencies", "optionalDependencies"):
                    packages += list((data.get(section) or {}).items())
            elif name == "package-lock.json":
                ecosystem = "npm"
                data = json.loads(p.read_text())
                for key, item in data.get("packages", {}).items():
                    if key.startswith("node_modules/"):
                        packages.append((key.split("node_modules/")[-1], item.get("version", "unknown")))
            elif name == "Cargo.lock":
                ecosystem = "cargo"
                import tomllib
                for item in tomllib.loads(p.read_text()).get("package", []):
                    packages.append((item["name"], item["version"]))
            elif name == "Gemfile.lock":
                ecosystem = "rubygems"
                for line in p.read_text(errors="replace").splitlines():
                    m = re.match(r"    ([\\w.-]+) \\(([^)]+)\\)", line)
                    if m:
                        packages.append(m.groups())
            elif name == "go.mod":
                ecosystem = "golang"
                for line in p.read_text(errors="replace").splitlines():
                    m = re.match(r"\\s*([^\\s]+/[^\\s]+)\\s+(v[\\w.+-]+)", line)
                    if m:
                        packages.append(m.groups())
            elif name == "composer.lock":
                ecosystem = "composer"
                data = json.loads(p.read_text())
                for section in ("packages", "packages-dev"):
                    packages += [(x["name"], x.get("version", "unknown")) for x in data.get(section, [])]
            elif name == "Pipfile.lock":
                ecosystem = "pypi"
                data = json.loads(p.read_text())
                for section in ("default", "develop"):
                    packages += [(n, v.get("version", "unknown").lstrip("=")) for n,v in data.get(section, {}).items()]
            elif name == "pyproject.toml":
                ecosystem = "pypi"
                import tomllib
                data = tomllib.loads(p.read_text())
                for dep in data.get("project", {}).get("dependencies", []):
                    m = re.match(r"([\\w.-]+)(?:.*?(?:==|>=|~=)([\\w.*+-]+))?", dep)
                    if m:
                        packages.append((m.group(1), m.group(2) or "unknown"))
            if ecosystem:
                manifests.append({"path": rel, "ecosystem": ecosystem,
                                  "sha256": hashlib.sha256(p.read_bytes()).hexdigest()})
                for n,v in packages:
                    components.append({"name": n, "version": str(v), "ecosystem": ecosystem,
                                       "manifest": rel})
        except Exception as e:
            errors.append({"file": rel, "error": str(e)})

    unique = {(x["ecosystem"], x["name"].lower(), x["version"], x["manifest"]): x for x in components}
    return {"root": str(root), "manifests": manifests,
            "components": list(unique.values()), "errors": errors}

def main():
    parser = argparse.ArgumentParser(description="GENX GEM")
    sub = parser.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("scan")
    s.add_argument("path", nargs="?", default=".")
    s.add_argument("--out", default="reports")
    s.add_argument("--osv", action="store_true")
    args = parser.parse_args()

    root, out = Path(args.path).resolve(), Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    inv = scan(root)
    nodes = [{"id": f"{x[ecosystem]}:{x[name]}@{x[version]}", **x} for x in inv["components"]]
    graph = {"nodes": nodes, "edges": [],
             "note": "Only verified dependency edges are included. No transitive paths are guessed."}

    bom = {"bomFormat": "CycloneDX", "specVersion": "1.6",
           "serialNumber": "urn:uuid:" + str(uuid4()), "version": 1,
           "metadata": {"timestamp": datetime.now(timezone.utc).isoformat(),
                        "component": {"type": "application", "name": root.name}},
           "components": [{"type": "library", "name": x["name"], "version": x["version"],
                           "purl": "pkg:" + x["ecosystem"] + "/" + x["name"] + "@" + x["version"]}
                          for x in inv["components"]]}

    audit = {"status": "not_installed"}
    if args.osv:
        exe = shutil.which("osv-scanner")
        if exe:
            result = subprocess.run([exe, "scan", "source", "-r", str(root), "--format", "json"],
                                    capture_output=True, text=True)
            audit = {"status": "completed" if result.returncode in (0,1) else "error",
                     "exit_code": result.returncode, "output": result.stdout or result.stderr}
        else:
            audit = {"status": "not_installed", "instruction": "Install OSV-Scanner separately."}

    reports = {"inventory.json": inv, "dependency-graph.json": graph,
               "bom.cdx.json": bom, "security-audit.json": audit}
    for filename, data in reports.items():
        (out / filename).write_text(json.dumps(data, indent=2) + "\\n")

    summary = {"repository": root.name, "manifests": len(inv["manifests"]),
               "dependencies": len(inv["components"]), "graph_nodes": len(nodes),
               "graph_edges": len(graph["edges"]), "errors": len(inv["errors"]),
               "osv": audit["status"], "reports": str(out)}
    (out / "summary.json").write_text(json.dumps(summary, indent=2) + "\\n")
    print(json.dumps(summary, indent=2))

if __name__ == "__main__":
    main()
