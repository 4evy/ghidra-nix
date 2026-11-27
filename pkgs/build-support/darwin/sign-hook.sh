# Replace signing only after all setup hooks have loaded signingUtils
# Keep its signature requirement checks and the standard output traversal
preFixupHooks+=(useRcodesign)

useRcodesign() {
    sign() {
        local file="$1"
        local tmpdir
        tmpdir=$(mktemp -d)
        cp -p -- "$file" "$tmpdir/$(basename "$file")"
        @rcodesign@/bin/rcodesign sign --config-file /dev/null \
            "$tmpdir/$(basename "$file")"
        mv -- "$tmpdir/$(basename "$file")" "$file"
        rmdir -- "$tmpdir"
    }
}
