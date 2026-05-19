# Simple Drive

A small Rails API for storing and retrieving binary blobs. See [docs/api.md](docs/api.md) for the HTTP API.

## TODO

- [ ] Stream blob bytes instead of passing whole in-memory strings – handles larger files and reduces memory footprint.
- [ ] Pool connections for the FTP and S3 backends.
- [ ] Sweep orphan objects on remote backends — a process crash between the storage write and the DB commit can leave bytes with no metadata row pointing at them. OR use outbox pattern.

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

## Running with S3-compatible storage locally

Simple Drive can store blobs in any S3-compatible object store instead of the local disk. A ready-to-run [Garage](https://garagehq.deuxfleurs.fr/) stack is included for local development so no cloud account is required.

Start the storage server and seed it with a bucket and credentials:

```
docker compose up -d garage garage-bootstrap

export SIMPLE_DRIVE_STORAGE_BACKEND=s3
export SIMPLE_DRIVE_S3_ENDPOINT=http://localhost:3900
export SIMPLE_DRIVE_S3_BUCKET=simple-drive
export AWS_ACCESS_KEY_ID=GKDEVDEVDEVDEVDEVDEVD
export AWS_SECRET_ACCESS_KEY=DEVSECRETDEVSECRETDEVSECRETDEVSECRETDEVS
bin/rails s
```

S3 uses the same key layout as local storage. Omit `SIMPLE_DRIVE_STORAGE_BACKEND` (or set it to `local`) for the disk backend.

Integration tests against Garage:

```bash
RUN_INTEGRATION=1 bundle exec rspec spec/integration
```

## Running with FTP locally

A [vsftpd](https://security.appspot.com/vsftpd.html) container is included for local FTP storage:

```
docker compose up -d ftp

export SIMPLE_DRIVE_STORAGE_BACKEND=ftp
export SIMPLE_DRIVE_FTP_HOST=localhost
export SIMPLE_DRIVE_FTP_PORT=2121
export SIMPLE_DRIVE_FTP_USERNAME=simple
export SIMPLE_DRIVE_FTP_PASSWORD=secret
export SIMPLE_DRIVE_FTP_ROOT=simple_drive
bin/rails s
```

FTP uses the same key layout as local and S3 storage.
