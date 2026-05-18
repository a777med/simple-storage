require "rails_helper"
require "tmpdir"

RSpec.describe "V1::Blobs", type: :request do
  describe "POST /v1/blobs" do
    around do |example|
      Dir.mktmpdir do |dir|
        previous_storage_root = ENV["SIMPLE_DRIVE_LOCAL_STORAGE_ROOT"]
        ENV["SIMPLE_DRIVE_LOCAL_STORAGE_ROOT"] = dir
        SimpleDrive.reset_storage!
        example.run
      ensure
        ENV["SIMPLE_DRIVE_LOCAL_STORAGE_ROOT"] = previous_storage_root
        SimpleDrive.reset_storage!
      end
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

        stored_data = SimpleDrive.storage.fetch(id: "hello.txt")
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
