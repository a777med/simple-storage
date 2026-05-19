require "rails_helper"
require "tmpdir"

RSpec.describe "V1::Blobs", type: :request do
  describe "POST /v1/blobs" do
    let(:storage_root) { Dir.mktmpdir }

    before do
      @original_storage = V1::BlobsController.storage
      V1::BlobsController.storage = SimpleDrive::Storage::LocalAdapter.new(root_path: storage_root)
    end

    after do
      V1::BlobsController.storage = @original_storage
      FileUtils.rm_rf(storage_root)
    end

    context "without bearer token" do
      it "returns unauthorized" do
        post "/v1/blobs", params: {
          id: "hello.txt",
          data: "SGVsbG8="
        }.to_json, headers: json_headers

        expect(response).to have_http_status(:unauthorized)

        expect(response.body).to eq("HTTP Token: Access denied.\n")
      end
    end

    context "with valid request" do
      it "stores the blob and creates blob metadata" do
        expect {
          post "/v1/blobs", params: {
            id: "hello.txt",
            data: "SGVsbG8="
          }.to_json, headers: authenticated_json_headers
        }.to change { BlobEntry.count }.by(1)

        expect(response).to have_http_status(:created)

        blob_entry = BlobEntry.last
        expect(blob_entry.blob_id).to eq("hello.txt")
        expect(blob_entry.size_bytes).to eq(5)
        expect(blob_entry.storage_backend).to eq("local")
        expect(blob_entry.checksum).to eq("185f8db32271fe25f561a6fc938b2e264306ec304eda518007d1764826381969")

        stored_data = V1::BlobsController.storage.fetch(id: "hello.txt")
        expect(stored_data).to eq("Hello")

        body = response.parsed_body
        expect(body).to include({
          "id" => "hello.txt",
          "size" => 5
        })

        expect(body["created_at"]).to be_present
      end
    end

    context "with invalid base64" do
      it "returns unprocessable content" do
        expect {
          post "/v1/blobs", params: {
            id: "bad.txt",
            data: "not valid base64!!!"
          }.to_json, headers: authenticated_json_headers
        }.not_to change { BlobEntry.count }

        expect(response).to have_http_status(:unprocessable_content)

        body = response.parsed_body
        expect(body).to eq({
          "error" => "invalid_base64"
        })
      end
    end

    context "without id" do
      it "returns unprocessable content" do
        post "/v1/blobs", params: {
          data: "SGVsbG8="
        }.to_json, headers: authenticated_json_headers

        expect(response).to have_http_status(:unprocessable_content)

        body = response.parsed_body
        expect(body).to eq({
          "error" => "id_required"
        })
      end
    end

    context "when id is already taken" do
      it "returns conflict" do
        create_blob_entry("hello.txt", "SGVsbG8=")
        post "/v1/blobs", params: {
          id: "hello.txt",
          data: "SGVsbG8="
        }.to_json, headers: authenticated_json_headers

        expect(response).to have_http_status(:conflict)

        body = response.parsed_body
        expect(body).to eq({
          "error" => "blob_already_exists"
        })
      end
    end

    context "without data" do
      it "returns unprocessable content" do
        post "/v1/blobs", params: {
          id: "hello.txt"
        }.to_json, headers: authenticated_json_headers

        expect(response).to have_http_status(:unprocessable_content)

        body = response.parsed_body
        expect(body).to eq({
          "error" => "data_required"
        })
      end
    end

    context "when the storage backend raises" do
      it "returns 503 storage_unavailable and rolls back the metadata row" do
        allow(V1::BlobsController.storage).to receive(:store)
          .and_raise(SimpleDrive::Storage::Error.new("backend exploded"))

        expect {
          post "/v1/blobs", params: {
            id: "hello.txt",
            data: "SGVsbG8="
          }.to_json, headers: authenticated_json_headers
        }.not_to change { BlobEntry.count }

        expect(response).to have_http_status(:service_unavailable)
        expect(response.parsed_body).to eq({ "error" => "storage_unavailable" })
      end
    end
  end

  describe "GET /v1/blobs/:id" do
    it "returns the blob" do
      create_blob_entry("hello.txt", "SGVsbG8=")
      get "/v1/blobs/hello.txt", headers: authenticated_json_headers
      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body).to include(
        "id" => "hello.txt",
        "data" => "SGVsbG8=",
        "size" => 5
      )
      expect(body["created_at"]).to be_present
    end

    it "returns a blob with a path-like id" do
      create_blob_entry("folder/hello.txt", "SGVsbG8=")
      get "/v1/blobs/folder/hello.txt", headers: authenticated_json_headers
      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body).to include(
        "id" => "folder/hello.txt",
        "data" => "SGVsbG8=",
        "size" => 5
      )
    end

    it "returns not found when metadata does not exist" do
      get "/v1/blobs/missing.txt", headers: authenticated_json_headers

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).to eq({
        "error" => "blob_not_found"
      })
    end

    it "returns 503 storage_unavailable when the backend raises" do
      create_blob_entry("hello.txt", "SGVsbG8=")
      allow(V1::BlobsController.storage).to receive(:fetch)
        .and_raise(SimpleDrive::Storage::Error.new("backend exploded"))

      get "/v1/blobs/hello.txt", headers: authenticated_json_headers

      expect(response).to have_http_status(:service_unavailable)
      expect(response.parsed_body).to eq({ "error" => "storage_unavailable" })
    end

    it "returns blob_corrupted when stored bytes do not match the recorded checksum" do
      create_blob_entry("hello.txt", "SGVsbG8=")
      BlobEntry.find_by!(blob_id: "hello.txt").update_column(:checksum, "0" * 64)

      get "/v1/blobs/hello.txt", headers: authenticated_json_headers

      expect(response).to have_http_status(:internal_server_error)
      expect(response.parsed_body).to eq({
        "error" => "blob_corrupted"
      })
    end
  end

  describe "with database storage backend" do
    before do
      @original_storage = V1::BlobsController.storage
      V1::BlobsController.storage = SimpleDrive::Storage::DatabaseAdapter.new
    end

    after { V1::BlobsController.storage = @original_storage }

    describe "POST /v1/blobs" do
      it "stores the blob in the database and creates blob metadata" do
        expect {
          post "/v1/blobs", params: {
            id: "hello.txt",
            data: "SGVsbG8="
          }.to_json, headers: authenticated_json_headers
        }.to change { BlobEntry.count }.by(1)
          .and change { DatabaseBlobObject.count }.by(1)

        expect(response).to have_http_status(:created)
        expect(BlobEntry.last.storage_backend).to eq("database")
        expect(DatabaseBlobObject.find_by!(blob_id: "hello.txt").data).to eq("Hello")
      end
    end

    describe "GET /v1/blobs/:id" do
      it "returns the blob" do
        create_blob_entry("hello.txt", "SGVsbG8=")

        get "/v1/blobs/hello.txt", headers: authenticated_json_headers

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include(
          "id" => "hello.txt",
          "data" => "SGVsbG8=",
          "size" => 5
        )
      end
    end
  end

  describe "with s3 storage backend" do
    let(:endpoint) { "http://localhost:3900" }
    let(:bucket) { "simple-drive" }
    let(:region) { "garage" }
    let(:access_key_id) { "GKDEVDEVDEVDEVDEVDEVD" }
    let(:secret_access_key) { "DEVSECRETDEVSECRETDEVSECRETDEVSECRETDEVS" }
    let(:s3_adapter) do
      SimpleDrive::Storage::S3Adapter.new(
        endpoint: endpoint,
        bucket: bucket,
        region: region,
        access_key_id: access_key_id,
        secret_access_key: secret_access_key
      )
    end

    before do
      @original_storage = V1::BlobsController.storage
      V1::BlobsController.storage = s3_adapter
      stub_s3_in_memory_storage(endpoint: endpoint, bucket: bucket)
    end

    after { V1::BlobsController.storage = @original_storage }

    describe "POST /v1/blobs" do
      it "stores the blob in S3 and creates blob metadata" do
        expected_url = "#{endpoint}/#{bucket}/#{SimpleDrive::StorageKey.for("hello.txt")}"

        expect {
          post "/v1/blobs", params: {
            id: "hello.txt",
            data: "SGVsbG8="
          }.to_json, headers: authenticated_json_headers
        }.to change { BlobEntry.count }.by(1)

        expect(response).to have_http_status(:created)
        expect(BlobEntry.last.storage_backend).to eq("s3")
        expect(WebMock).to have_requested(:put, expected_url).once
      end
    end

    describe "GET /v1/blobs/:id" do
      it "returns the blob" do
        create_blob_entry("hello.txt", "SGVsbG8=")

        get "/v1/blobs/hello.txt", headers: authenticated_json_headers

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include(
          "id" => "hello.txt",
          "data" => "SGVsbG8=",
          "size" => 5
        )
      end
    end
  end

  def json_headers
    {
      "Content-Type" => "application/json"
    }
  end

  def authenticated_json_headers
    json_headers.merge({
      "Authorization" => "Bearer dev-token"
    })
  end

  def create_blob_entry(blob_id, data)
    post "/v1/blobs", params: {
      id: blob_id,
      data: data
    }.to_json, headers: authenticated_json_headers
  end
end
