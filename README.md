# Simple Drive

A small Rails API for storing and retrieving binary blobs.

## Storage layout

Blobs are written to disk under an id-addressed, sharded path. For a blob id `"hello.txt"`:

```
<storage_root>/73/734cad14909bedfafb5b273b6b0eb01fbfa639587d217f78ce9639bba41f4415
                ^^  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
                |   SHA-256 hex digest of the id (filename)
                first two hex chars of the digest (shard directory)
```

The id is hashed (not used directly as a path) for two reasons:

1. **Filesystem safety** — arbitrary user input like `"../etc/passwd"` or names containing slashes, spaces, or non-ASCII characters becomes a fixed 64-char hex string, so no path traversal and no filename-length surprises.
2. **Uniform distribution** — SHA-256 spreads ids evenly across the 256 possible two-char prefixes, so a single shard directory never accumulates a disproportionate share of blobs.

The two-character shard caps per-directory entries (~1/256 of total), which keeps filesystem lookups fast on ext4/APFS/NTFS up to a few million blobs. Git uses the same scheme for `.git/objects/`.

The storage root defaults to `storage/simple_drive/` under the Rails root and can be overridden with the `SIMPLE_DRIVE_LOCAL_STORAGE_ROOT` env var.
