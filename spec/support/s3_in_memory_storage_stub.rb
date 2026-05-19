module S3InMemoryStorageStub
  # Fake in-memory storage stub – (HTTP mock)
  def stub_s3_in_memory_storage(endpoint:, bucket:)
    stored = {}
    # match PUT with URL http://localhost:3900/simple-drive/<key>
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
end

RSpec.configure do |config|
  config.include S3InMemoryStorageStub
end
