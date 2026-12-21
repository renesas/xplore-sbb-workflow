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

# Check supported boards against centrally managed ARTIFACT_VERSION.
if [[ -s "$SUBMODULE_DIR/metadata.r365.xml" ]]; then
  if ! python3 - "$SUBMODULE_DIR" <<'PYXML'
import os, sys, re
from pathlib import Path
import xml.etree.ElementTree as ET
base = Path(sys.argv[1]); errors=[]
try:
    root=ET.parse(base/'metadata.r365.xml').getroot()
except ET.ParseError as e:
    sys.exit(f'Invalid metadata XML: {e}')
boards=root.findall('./descriptiveMetadata/anatomicalMetadata/supportedBoards/board')
if not boards: errors.append('No supported boards found')
expected=os.getenv('ARTIFACT_VERSION','').strip()
if not expected: errors.append('Central ARTIFACT_VERSION is missing')
seen=set()
for i,board in enumerate(boards,1):
    name=(board.findtext('name') or '').strip()
    directory=(board.findtext('projectDirectory') or '').strip()
    version=(board.findtext('artifactVersion') or '').strip()
    if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]*',name): errors.append(f'Board {i}: invalid name {name!r}')
    if name in seen: errors.append(f'Board {i}: duplicate name {name!r}')
    seen.add(name)
    path=Path(directory)
    if not directory or path.is_absolute() or '..' in path.parts or not (base/'examples/vscode'/path).is_dir():
        errors.append(f'Board {i} ({name}): invalid or missing projectDirectory {directory!r}')
    if not version or (expected and version != expected):
        errors.append(f'Board {i} ({name}): artifactVersion {version!r} does not match {expected!r}')
for error in errors: print('Metadata validation error:',error,file=sys.stderr)
sys.exit(bool(errors))
PYXML
  then status=1; fi
fi
exit $status
 
