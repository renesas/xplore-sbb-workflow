#!/bin/bash
status=0
SUBMODULE_DIR="$1"
BASENAME="$(basename "$SUBMODULE_DIR")"

if [[ $# -ne 1 || ! -d "$1" ]]; then
  echo "Usage: $0 <existing-sbb-directory>" >&2
  exit 2
fi

INDEX_EXISTS="$(find "$SUBMODULE_DIR" -type f -name "index.html" | wc -l)"
WORKFLOW_FILE="$SUBMODULE_DIR/.github/workflows/build-deploy-github-page.yml"
if [[ $INDEX_EXISTS -eq 0 && ! -f "$WORKFLOW_FILE" ]]; then
  echo "$BASENAME doesn't have either an index.html or a .github/workflows/build-deploy-github-page.yml file."
  status=1
fi

if ! [[ -s "$SUBMODULE_DIR/LICENSE" ]]; then
  echo "$BASENAME doesn't have a license file with text in it."
  status=1
fi

if ! [[ -s "$SUBMODULE_DIR/metadata.r365.xml" ]]; then
  echo "$BASENAME doesn't have a metadata file."
  status=1
fi

if ! [[ -e "$SUBMODULE_DIR/doc" || -e $SUBMODULE_DIR/docs ]]; then
  echo "$BASENAME doesn't have a doc or docs directory."
  status=1
fi

if [[ -z "$(ls -A "$SUBMODULE_DIR/examples/vscode" 2>/dev/null)" ]]; then
  echo "$BASENAME doesn't have an examples/vscode directory with files in it."
  status=1
else
  # hex check
  HEX_EXISTS="$(find "$SUBMODULE_DIR/examples/vscode" -name '*.hex' | wc -l)"
  if [[ $HEX_EXISTS == 0 ]]; then
    echo "$BASENAME doesn't have hex files"
    status=1
  fi;

  # README check
  for PROJECT in "$SUBMODULE_DIR"/examples/vscode/*; do
    if [[ -s "$PROJECT/README.md" && -s "$SUBMODULE_DIR/README.md" ]]; then
      README_COMP=$(cmp --silent "$SUBMODULE_DIR"/README.md "$PROJECT"/README.md)
      if [[ $README_COMP != 0 ]]; then
        echo "$BASENAME has a README.md, but its example projects have a README with different content from the base README.md."
        status=1
        break
      fi;
    fi;
  done;

fi

HAS_PES_WORD="$(find "$SUBMODULE_DIR" \( -iname '*.md' -o -iname "*.txt" -o -iname "*.xml" \) -execdir grep "\bPES\b" {} + | wc -c)"

if ! [[ $HAS_PES_WORD -eq 0 ]]; then
  echo "$BASENAME uses PES nomenclature."
  status=1
fi

# Validate supported board metadata and artifact version using Python's XML parser.
# ARTIFACT_VERSION is supplied by the calling environment (for example, GitHub Actions vars).
if [[ -s "$SUBMODULE_DIR/metadata.r365.xml" ]]; then
  if ! python3 - "$SUBMODULE_DIR/metadata.r365.xml" "$SUBMODULE_DIR" <<'PYXML'
import os
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

metadata, root_dir = sys.argv[1:]
errors = []
try:
    root = ET.parse(metadata).getroot()
except ET.ParseError as exc:
    print(f"Invalid metadata XML: {exc}", file=sys.stderr)
    sys.exit(1)

boards = root.findall('./descriptiveMetadata/anatomicalMetadata/supportedBoards/board')
if not boards:
    errors.append('Missing supportedBoards/board entries')
seen = set()
expected_version = os.environ.get('ARTIFACT_VERSION', '').strip()
if not expected_version:
    errors.append('ARTIFACT_VERSION environment variable is not set')
for index, board in enumerate(boards, 1):
    name = (board.findtext('name') or '').strip()
    directory = (board.findtext('projectDirectory') or '').strip()
    version = (board.findtext('artifactVersion') or '').strip()
    label = f'board #{index}'
    if not name:
        errors.append(f'{label}: missing or empty <name>')
    elif not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]*', name):
        errors.append(f'{label}: invalid board <name> {name!r}')
    elif name in seen:
        errors.append(f'{label}: duplicate board <name> {name!r}')
    seen.add(name)
    if not directory:
        errors.append(f'{label} ({name}): missing <projectDirectory>')
    elif Path(directory).is_absolute() or '..' in Path(directory).parts:
        errors.append(f'{label} ({name}): unsafe <projectDirectory> {directory!r}')
    elif not (Path(root_dir) / 'examples' / 'vscode' / directory).is_dir():
        errors.append(f'{label} ({name}): project directory not found under examples/vscode: {directory}')
    if not version:
        errors.append(f'{label} ({name}): missing <artifactVersion>')
    elif expected_version and version != expected_version:
        errors.append(f'{label} ({name}): artifactVersion {version!r} != ARTIFACT_VERSION {expected_version!r}')
for error in errors:
    print(f'Metadata validation error: {error}', file=sys.stderr)
sys.exit(1 if errors else 0)
PYXML
  then
    status=1
  fi
fi
exit $status
 
