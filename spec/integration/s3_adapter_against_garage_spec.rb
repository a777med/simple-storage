require "rails_helper"
require "securerandom"
require "socket"

# Test SimpleDrive::Storage::S3Adapter real S3 on localhost:3900
#
# Opt in with:
#   RUN_INTEGRATION=1 bundle exec rspec spec/integration
RSpec.describe "S3Adapter against a real Garage server", :integration do
  let(:endpoint) { "http://localhost:3900" }
  let(:bucket) { "simple-drive" }
  let(:region) { "garage" }
  let(:access_key_id) { "GKDEVDEVDEVDEVDEVDEVD" }
  let(:secret_access_key) { "DEVSECRETDEVSECRETDEVSECRETDEVSECRETDEVS" }

  let(:adapter) do
    SimpleDrive::Storage::S3Adapter.new(
      endpoint: endpoint,
      bucket: bucket,
      region: region,
      access_key_id: access_key_id,
      secret_access_key: secret_access_key
    )
  end

  before do
    # rails_helper.rb sets WebMock.disable_net_connect!; this spec needs real HTTP.
    WebMock.allow_net_connect!
  end

  after do
    WebMock.disable_net_connect!
  end

  def garage_reachable?
    socket = Socket.tcp("localhost", 3900, connect_timeout: 1)
    socket.close
    true
  rescue StandardError
    false
  end

  it "round-trips random bytes through a real Garage server" do
    unless garage_reachable?
      skip(
        "Garage is not reachable at localhost:3900. Start it with:\n" \
        "  docker compose up -d garage garage-bootstrap"
      )
    end

    id = "integration-test-#{SecureRandom.hex(8)}"
    data = SecureRandom.random_bytes(64)

    expect(adapter.store(id: id, data: data)).to be(true)
    expect(adapter.fetch(id: id)).to eq(data)
    expect(adapter.fetch(id: "nonexistent-#{SecureRandom.hex(8)}")).to be_nil
  end
end
