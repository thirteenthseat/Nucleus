#!/usr/bin/env python3
"""Verify that subsystems have documentation and that documents lead somewhere real."""

from __future__ import annotations

import argparse
import json
import os
import re
from pathlib import Path

from console_report import ConsoleReport, add_console_arguments


def discover_directories(root: Path, relative: str) -> set[str]:
	base = root / relative
	if not base.is_dir():
		return set()
	return {
		path.relative_to(root).as_posix()
		for path in base.iterdir()
		if path.is_dir()
	}


LINK = re.compile(r"\[[^\]\n]*\]\(([^)\s]+)\)")
# A path written in the text, without wildcards or placeholders.
WRITTEN = re.compile(
	r"(?<![\w/.])(?:res://)?((?:addons/nucleus|docs|examples|scripts|tests|tools)/[\w./-]+\.\w+)"
	r"(?![\w*<{$-])"
)
# What a guide asks to create, or what only exists in a package or a pull request.
NOT_HERE = {
	"addons/nucleus/installation_profile.json",
	"addons/nucleus/RELEASE_MANIFEST.json",
	"docs/policies/api_change_decision.md",
}
# It tells the old paths on purpose.
OLD_PATHS = "docs/guides/addon_migration.md"


def check_documents(root: Path, coverage: dict[str, list[str]]) -> tuple[list[str], int]:
	"""Broken links, paths and classes that do not exist, and documents that nobody links."""
	errors: list[str] = []
	pages = [root / "README.md", root / "AGENTS.md"]
	for folder in ("docs", "examples", "addons/nucleus"):
		pages += sorted((root / folder).rglob("*.md"))
	pages = [page for page in pages if page.is_file()]
	linked = {name for documents in coverage.values() for name in documents}
	api = root / "docs/api_surface.json"
	classes = set()
	if api.is_file():
		classes = set(json.loads(api.read_text(encoding="utf-8"))["classes"])
	for page in pages:
		name = page.relative_to(root).as_posix()
		text = page.read_text(encoding="utf-8")
		for uri in LINK.findall(re.sub(r"```.*?```", "", text, flags=re.S)):
			if re.match(r"https?:|mailto:|#", uri):
				continue
			target = Path(os.path.normpath(page.parent / uri.split("#")[0]))
			if not target.exists():
				errors.append(f"{name}: broken link {uri}")
			elif target.is_relative_to(root):
				linked.add(target.relative_to(root).as_posix())
		if name != OLD_PATHS:
			for path in sorted(set(WRITTEN.findall(text)) - NOT_HERE):
				if not (root / path).exists():
					errors.append(f"{name}: {path} does not exist")
		for word in sorted(set(re.findall(r"`(Nucleus[A-Z]\w+)`", text))):
			if classes and word not in classes and word not in AUTOLOADS:
				errors.append(f"{name}: there is no {word}")
	for page in pages:
		name = page.relative_to(root).as_posix()
		if name.startswith("docs/") and name != "docs/README.md" and name not in linked:
			errors.append(f"{name}: no document links it")
	return errors, len(pages)


AUTOLOADS = {
	"NucleusApp", "NucleusAudio", "NucleusInput", "NucleusSave", "NucleusSceneFlow",
	"NucleusSettings",
}


def main() -> int:
	parser = argparse.ArgumentParser()
	parser.add_argument("--root", type=Path, default=Path.cwd())
	add_console_arguments(parser)
	args = parser.parse_args()
	root = args.root.resolve()
	report = ConsoleReport("Documentation coverage", args)

	manifest_path = root / "docs" / "documentation_coverage.json"
	if not manifest_path.is_file():
		report.metric("Manifest", "MISSING")
		return report.finish(["missing docs/documentation_coverage.json"])

	try:
		manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
		coverage: dict[str, list[str]] = manifest.get("coverage", {})
	except (OSError, UnicodeError, ValueError, AttributeError, TypeError) as exc:
		return report.finish([f"docs/documentation_coverage.json: unable to load ({exc})"])

	discovered: set[str] = set()
	discovered |= discover_directories(root, "addons/nucleus/core")
	discovered |= discover_directories(root, "addons/nucleus/modules")
	discovered |= discover_directories(root, "addons/nucleus/components/gameplay")
	discovered |= discover_directories(root, "addons/nucleus/components/ui")
	discovered |= discover_directories(root, "addons/nucleus/components/world")

	errors: list[str] = []
	mapped = set(coverage)

	for subsystem in sorted(discovered - mapped):
		errors.append(f"unmapped subsystem: {subsystem}")

	for subsystem in sorted(mapped - discovered):
		errors.append(f"manifest references missing subsystem: {subsystem}")

	target_count = 0
	for subsystem, documents in sorted(coverage.items()):
		if not documents:
			errors.append(f"{subsystem}: no documentation targets")
			continue

		for document in documents:
			target_count += 1
			if not (root / document).is_file():
				errors.append(f"{subsystem}: missing documentation file {document}")

	found, page_count = check_documents(root, coverage)
	errors += found
	report.metric("Documents", f"{page_count} pages with their links, paths and classes")
	report.metric("Discovered", f"{len(discovered)} top-level subsystems")
	report.fraction("Coverage", len(discovered & mapped), len(discovered))
	report.metric("Manifest", f"{len(mapped)} mapped subsystems")
	report.metric("Documentation links", f"{target_count} declared targets verified")
	report.metric("Unmapped", str(len(discovered - mapped)))
	report.metric("Stale mappings", str(len(mapped - discovered)))
	report.hint("Update docs/documentation_coverage.json when adding a subsystem.")
	return report.finish(errors)


if __name__ == "__main__":
	raise SystemExit(main())
