require "rails_helper"

RSpec.describe SimpleDrive::Storage::S3Adapter do
  let(:endpoint) { "http://localhost:3900" }
  let(:bucket) { "simple-drive" }
  let(:region) { "garage" }
  let(:access_key_id) { "GKDEVDEVDEVDEVDEVDEVD" }
  let(:secret_access_key) { "DEVSECRETDEVSECRETDEVSECRETDEVSECRETDEVS" }

  let(:adapter) do
    described_class.new(
      endpoint: endpoint,
      bucket: bucket,
      region: region,
      access_key_id: access_key_id,
      secret_access_key: secret_access_key
    )
  end

  # Fake in-memory storage stub – (HTTP mock)
  before do
    stored = {}
    # matche PUT with URL http://localhost:3900/simple-drive/<key>
    stub_request(:put, %r{\A#{Regexp.escape(endpoint)}/#{Regexp.escape(bucket)}/.+\z})
      .to_return do |req|
        stored[req.uri.path] = req.body
        { status: 200, body: "" }
      end
    # match GET with URL http://localhost:3900/simple-drive/<key>
    stub_request(:get, %r{\A#{Regexp.escape(endpoint)}/#{Regexp.escape(bucket)}/.+\z})
      .to_return do |req|
        if stored.key?(req.uri.path)
          { status: 200, body: stored[req.uri.path] }
        else
          { status: 404, body: "" }
        end
      end
  end

  include_examples "a storage adapter"

  describe "#backend_name" do
    it 'returns "s3"' do
      expect(adapter.backend_name).to eq("s3")
    end
  end

  describe "#store" do
    let(:expected_key) { SimpleDrive::StorageKey.for("hello.txt") }
    let(:expected_url) { "#{endpoint}/#{bucket}/#{expected_key}" }

    it "issues PUT to /<bucket>/<key>" do
      adapter.store(id: "hello.txt", data: "Hello")
      expect(WebMock).to have_requested(:put, expected_url).once
    end

    it "sends a SigV4 Authorization header" do
      adapter.store(id: "hello.txt", data: "Hello")
      expect(WebMock).to have_requested(:put, expected_url)
        .with { |req| req.headers["Authorization"] =~ /AWS4-HMAC-SHA256/ }
    end

    it "returns true on 200" do
      expect(adapter.store(id: "hello.txt", data: "Hello")).to be(true)
    end

    it "raises Storage::Error on 5xx" do
      stub_request(:put, expected_url).to_return(status: 500, body: "server error")
      expect { adapter.store(id: "hello.txt", data: "Hello") }
        .to raise_error(SimpleDrive::Storage::Error) do |err|
          expect(err.status).to eq(500)
          expect(err.body).to eq("server error")
        end
    end

    it "raises Storage::Error on 403" do
      stub_request(:put, expected_url).to_return(status: 403, body: "")
      expect { adapter.store(id: "hello.txt", data: "Hello") }
        .to raise_error(SimpleDrive::Storage::Error) { |err| expect(err.status).to eq(403) }
    end

    it "raises Storage::Error on network failure" do
      stub_request(:put, expected_url).to_raise(Errno::ECONNREFUSED)
      expect { adapter.store(id: "hello.txt", data: "Hello") }
        .to raise_error(SimpleDrive::Storage::Error)
    end
  end

  describe "#fetch" do
    let(:expected_key) { SimpleDrive::StorageKey.for("hello.txt") }
    let(:expected_url) { "#{endpoint}/#{bucket}/#{expected_key}" }

    it "returns the response body on 200" do
      stub_request(:get, expected_url).to_return(status: 200, body: "Hello")
      expect(adapter.fetch(id: "hello.txt")).to eq("Hello")
    end

    it "returns nil on 404" do
      stub_request(:get, expected_url).to_return(status: 404, body: "")
      expect(adapter.fetch(id: "hello.txt")).to be_nil
    end

    it "raises Storage::Error on 500" do
      stub_request(:get, expected_url).to_return(status: 500, body: "")
      expect { adapter.fetch(id: "hello.txt") }
        .to raise_error(SimpleDrive::Storage::Error) { |err| expect(err.status).to eq(500) }
    end

    it "raises Storage::Error on network failure" do
      stub_request(:get, expected_url).to_raise(Errno::ECONNREFUSED)
      expect { adapter.fetch(id: "hello.txt") }
        .to raise_error(SimpleDrive::Storage::Error)
    end
  end

  describe "URL construction" do
    it "builds the right URL even when the endpoint has a trailing slash" do
      slashy_adapter = described_class.new(
        endpoint: "http://localhost:3900/",
        bucket: bucket,
        region: region,
        access_key_id: access_key_id,
        secret_access_key: secret_access_key
      )
      expected_key = SimpleDrive::StorageKey.for("hello.txt")
      expected_url = "http://localhost:3900/#{bucket}/#{expected_key}"

      stub_request(:put, expected_url).to_return(status: 200, body: "")

      slashy_adapter.store(id: "hello.txt", data: "Hello")
      expect(WebMock).to have_requested(:put, expected_url).once
    end

    it "preserves an endpoint base path when one is configured" do
      proxied_adapter = described_class.new(
        endpoint: "http://proxy.local/s3",
        bucket: bucket,
        region: region,
        access_key_id: access_key_id,
        secret_access_key: secret_access_key
      )
      expected_key = SimpleDrive::StorageKey.for("hello.txt")
      expected_url = "http://proxy.local/s3/#{bucket}/#{expected_key}"

      stub_request(:put, expected_url).to_return(status: 200, body: "")

      proxied_adapter.store(id: "hello.txt", data: "Hello")
      expect(WebMock).to have_requested(:put, expected_url).once
    end
  end
end
