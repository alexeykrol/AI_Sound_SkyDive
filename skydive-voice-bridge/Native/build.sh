#!/bin/bash
# Build tools only. The shipped app contains no Python code or interpreter.
set -euo pipefail
cd "$(dirname "$0")/.."
project=$PWD
python=${PYTHON:-python3.13}
mkdir -p .build/lab/{Runtime,App}
grep -E '^mlx(-metal)?==' requirements.lock >.build/lab/mlx.lock
"$python" -m pip download --disable-pip-version-check --require-hashes --no-deps --only-binary=:all: \
    -r .build/lab/mlx.lock -d .build/lab/wheels
"$python" - <<'PY'
from pathlib import Path
import hashlib, zipfile
lab = Path(".build/lab")
for line in (lab/"mlx.lock").read_text().splitlines():
    name, digest = line.split(" --hash=sha256:")
    wheel, = (lab/"wheels").glob(name.replace("-","_").replace("==","-")+"-*.whl")
    if hashlib.sha256(wheel.read_bytes()).hexdigest() != digest:
        raise ValueError("Invalid MLX wheel")
    with zipfile.ZipFile(wheel) as z:
        for path in z.namelist():
            if path.startswith(("mlx/include/", "mlx/lib/")) and not path.endswith("/"):
                target = lab/"Runtime"/path[4:]
                target.parent.mkdir(parents=True, exist_ok=True)
                blob = z.read(path)
                if not target.exists() or target.read_bytes() != blob:
                    target.write_bytes(blob)
                if target.suffix == ".dylib":
                    target.chmod(0o755)
            if path.endswith(".dist-info/licenses/LICENSE"):
                (lab/(name.split("==")[0]+".license")).write_bytes(z.read(path))
PY
cd .build/lab
checkout() {
    local path=$1 repo=$2 sha=$3
    if [[ ! -e "$path/.git" ]]; then
        git init -q "$path"
        git -C "$path" fetch --depth=1 "https://github.com/$repo.git" "$sha"
        git -C "$path" checkout --quiet --detach "$sha"
    fi
    [[ "$(git -C "$path" rev-parse HEAD)" == "$sha" ]] || exit 1
}
checkout mlx-swift ml-explore/mlx-swift 19601207e9a0de51e03ee6ec0c3c5f3784275075
bridge=mlx-swift/Source/Cmlx/mlx-c
checkout "$bridge" ml-explore/mlx-c ebc88f10caa1b625e6b581437a8dea6df8a70085
checkout swift-numerics apple/swift-numerics 0c0290ff6b24942dadb83a929ffaaa1481df04a2
checkout mlx-audio-swift Blaizzy/mlx-audio-swift ea001a1087a813abd1d73d7267fb9f807bddb319
patch="$project/Native/mlx-0.32.5.patch"
if ! git -C "$bridge" apply --reverse --check "$patch" 2>/dev/null; then
    git -C "$bridge" apply "$patch"
fi
for file in mlx-swift/LICENSE "$bridge/LICENSE" swift-numerics/LICENSE.txt mlx-audio-swift/LICENSE mlx.license mlx-metal.license; do
    echo "$file"
    cat "$file"
    echo
done > Notices.txt
cp ../../Native/Package.swift .
cp ../../Native/{QwenTokenizer,Entry}.swift App/
cd "$project"
"$python" Native/prepare-model.py
(cd .build/lab && swift build -c release -j 8)
Native/build-app.sh
