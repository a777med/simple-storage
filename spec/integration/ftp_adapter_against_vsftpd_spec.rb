# frozen_string_literal: true

require "rails_helper"
require "securerandom"
require "socket"

# Test SimpleDrive::Storage::FtpAdapter against a real vsftpd server.
#
# Opt in with:
#   RUN_INTEGRATION=1 bundle exec rspec spec/integration
RSpec.describe "FtpAdapter against a real vsftpd server", :integration do
  let(:adapter) do
    SimpleDrive::Storage::FtpAdapter.new(
      host: "localhost",
      port: 2121,
      username: "simple",
      password: "secret",
      root: "simple_drive",
      passive: true
    )
  end

  before { WebMock.allow_net_connect! }

  after { WebMock.disable_net_connect! }

  def ftp_reachable?
    socket = Socket.tcp("localhost", 2121, connect_timeout: 1)
    socket.close
    true
  rescue StandardError
    false
  end

  it "round-trips random bytes through a real FTP server" do
    unless ftp_reachable?
      skip(
        "vsftpd is not reachable at localhost:2121. Start it with:\n" \
        "  docker compose up -d ftp"
      )
    end

    id = "integration-test-#{SecureRandom.hex(8)}"
    data = SecureRandom.random_bytes(64)

    expect(adapter.store(id: id, data: data)).to be(true)
    expect(adapter.fetch(id: id)).to eq(data)
    expect(adapter.fetch(id: "nonexistent-#{SecureRandom.hex(8)}")).to be_nil
  end
end
