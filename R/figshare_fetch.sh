#!/bin/sh
# Usage: figshare_fetch.sh ITEM NAME OUT
# Downloads file NAME of Figshare item ITEM through its private link and checks the md5.
# FIGSHARE_DIR holds one id table per item, named *.<ITEM>.tsv (columns item, name, id, size, md5, status), and private_links.tsv (item, private_link).
set -eu
item=$1 name=$2 out=$3
dir=${FIGSHARE_DIR:?set FIGSHARE_DIR to the directory with the Figshare id tables and private_links.tsv}
tsv=$(ls "$dir"/*."$item".tsv | head -1)
row=$(awk -F'\t' -v n="$name" '$2 == n {print; exit}' "$tsv")
[ -n "$row" ] || { echo "$name is not in $tsv" >&2; exit 1; }
id=$(echo "$row" | cut -f3)
md5=$(echo "$row" | cut -f5)
token=$(awk -F'\t' -v i="$item" '$1 == i {n = split($2, a, "/"); print a[n]}' "$dir/private_links.tsv")
[ -n "$token" ] || { echo "no private link for item $item" >&2; exit 1; }
curl -fsSL --retry 3 -A 'Mozilla/5.0 (X11; Linux x86_64)' -o "$out.part" \
  "https://ndownloader.figshare.com/files/$id?private_link=$token"
if [ "$(md5sum < "$out.part" | cut -d' ' -f1)" != "$md5" ]; then
  rm -f "$out.part"
  echo "md5 mismatch for $name" >&2
  exit 1
fi
mv "$out.part" "$out"
