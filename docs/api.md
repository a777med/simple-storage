# API

Two endpoints, JSON in and JSON out. Blob bytes travel base64-encoded.

## Upload a blob

```
POST /v1/blobs
Content-Type: application/json

{
  "id":   "hello.txt",
  "data": "SGVsbG8sIHdvcmxkIQ=="
}
```

`id` is any client-chosen string (it may contain slashes, e.g. `folder/file.txt`).
`data` is the raw blob bytes, base64-encoded (strict, no newlines).

Success — `201 Created`:

```json
{ "id": "hello.txt", "size": 13, "created_at": "2026-05-19T10:00:00Z" }
```

Errors:

| Status | Body                                  | When                                       |
| ------ | ------------------------------------- | ------------------------------------------ |
| 409    | `{ "error": "blob_already_exists" }`  | An entry with this `id` was already stored |
| 422    | `{ "error": "id_required" }`          | `id` missing                               |
| 422    | `{ "error": "data_required" }`        | `data` missing                             |
| 422    | `{ "error": "invalid_id" }`           | `id` is not a string                       |
| 422    | `{ "error": "invalid_base64" }`       | `data` is not a string or not valid base64 |
| 422    | `{ "error": "invalid_record" }`       | Validation failed for another reason       |
| 503    | `{ "error": "storage_unavailable" }`  | The configured storage backend failed      |

## Fetch a blob

```
GET /v1/blobs/<id>
```

The `<id>` segment may contain slashes — the route is a glob, so `GET /v1/blobs/folder/file.txt` resolves to id `folder/file.txt`.

Success — `200 OK`:

```json
{
  "id": "hello.txt",
  "data": "SGVsbG8sIHdvcmxkIQ==",
  "size": 13,
  "created_at": "2026-05-19T10:00:00Z"
}
```

Errors:

| Status | Body                              | When                                                         |
| ------ | --------------------------------- | ------------------------------------------------------------ |
| 404    | `{ "error": "blob_not_found" }`   | No metadata row exists for this id                           |
| 500    | `{ "error": "blob_data_missing" }`| Metadata row exists but the backend has no bytes for the key |
| 500    | `{ "error": "blob_corrupted" }`   | Backend bytes do not match the SHA-256 recorded at upload    |
| 503    | `{ "error": "storage_unavailable" }` | The configured storage backend failed                     |

## Quick example

```bash
curl -X POST http://localhost:3000/v1/blobs \
  -H 'Content-Type: application/json' \
  -d '{"id":"hello.txt","data":"SGVsbG8sIHdvcmxkIQ=="}'

curl http://localhost:3000/v1/blobs/hello.txt
```
