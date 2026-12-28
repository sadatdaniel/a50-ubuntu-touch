#!/bin/bash
# Build vbmeta.img with Android's boot checks switched off, and vbmeta.tar for Odin's AP slot.
#
#   scripts/release/build-vbmeta.sh OUTDIR        (needs bash, curl, python3, openssl)
#
# Contains nothing of Samsung's: Android's own avbtool with AOSP's public test key and "--flags 3"
# (hashtree and verification disabled), as LineageOS and the A50 device trees do. It protects
# nothing, and only an unlocked bootloader accepts it.
set -euo pipefail
OUT=$(realpath -m "${1:?usage: $0 OUTDIR}"); mkdir -p "$OUT"
AVB=https://android.googlesource.com/platform/external/avb/+/5ac0c3a071d811846a62412383dd6e259f341e6e
EXPECTED=98960d1dd261dd41ef6be611dc3afa357fe08b5e475ce58f7f5329a264b25025   # vbmeta.img; the signature is deterministic

W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
curl -fsSL "$AVB/avbtool.py?format=TEXT" | base64 -d > "$W/avbtool.py"
curl -fsSL "$AVB/test/data/testkey_rsa4096.pem?format=TEXT" | base64 -d > "$W/testkey_rsa4096.pem"
sha256sum -c - <<SUMS
e5a664a38db623da00f080219bc0ee60a640a9dc4a872803616fae4938ac749b  $W/avbtool.py
6a224754880a57ab9cbd308267cd157d94cf05a1c8cb851aec4090e045d24121  $W/testkey_rsa4096.pem
SUMS
# Same key, algorithm and padding as AOSP's build/make/core/Makefile.
python3 "$W/avbtool.py" make_vbmeta_image --flags 3 --padding_size 4096 \
    --algorithm SHA256_RSA4096 --key "$W/testkey_rsa4096.pem" --output "$OUT/vbmeta.img"
python3 "$W/avbtool.py" verify_image --image "$OUT/vbmeta.img"
python3 "$W/avbtool.py" info_image --image "$OUT/vbmeta.img"
echo "$EXPECTED  $OUT/vbmeta.img" | sha256sum -c -
tar --format=ustar --owner=0 --group=0 --numeric-owner --mode=644 --mtime=@0 -C "$OUT" -cf "$OUT/vbmeta.tar" vbmeta.img
(cd "$OUT" && sha256sum vbmeta.img vbmeta.tar)
