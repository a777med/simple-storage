# frozen_string_literal: true

require "rails_helper"
require "stringio"

RSpec.describe SimpleDrive::Storage::FtpAdapter do
  let(:host) { "ftp.example.com" }
  let(:port) { 21 }
  let(:username) { "simple" }
  let(:password) { "secret" }
  let(:root) { "simple_drive" }
  let(:passive) { true }

  let(:adapter) do
    described_class.new(
      host: host,
      port: port,
      username: username,
      password: password,
      root: root,
      passive: passive
    )
  end

  let(:ftp) { instance_double(Net::FTP) }
  let(:remote_files) { {} }

  before do
    allow(Net::FTP).to receive(:new).and_return(ftp)
    allow(ftp).to receive(:connect)
    allow(ftp).to receive(:close)
    allow(ftp).to receive(:passive=)
    allow(ftp).to receive(:login)
    allow(ftp).to receive(:binary=)
    allow(ftp).to receive(:mkdir)
    allow(ftp).to receive(:storbinary) do |command, io, _blocksize|
      remote_files[command.delete_prefix("STOR ")] = io.read
    end
    allow(ftp).to receive(:retrbinary) do |command, _blocksize, &block|
      path = command.delete_prefix("RETR ")
      raise Net::FTPPermError unless remote_files.key?(path)

      block.call(remote_files.fetch(path))
    end
  end

  include_examples "a storage adapter"

  describe "#backend_name" do
    it 'returns "ftp"' do
      expect(adapter.backend_name).to eq("ftp")
    end
  end

  describe "#store" do
    let(:key) { SimpleDrive::StorageKey.for("hello.txt") }
    let(:expected_path) { "simple_drive/#{key}" }

    it "creates parent directories and uploads via STOR" do
      adapter.store(id: "hello.txt", data: "Hello")

      expect(ftp).to have_received(:mkdir).with("simple_drive")
      expect(ftp).to have_received(:mkdir).with("simple_drive/#{key.split('/').first}")
      expect(ftp).to have_received(:storbinary)
        .with("STOR #{expected_path}", instance_of(StringIO), 1024)
    end
  end

  describe "root path normalization" do
    it "strips trailing slashes from root" do
      slashy = described_class.new(
        host: host,
        username: username,
        password: password,
        root: "simple_drive///"
      )

      allow(ftp).to receive(:retrbinary)
        .with("RETR simple_drive/#{SimpleDrive::StorageKey.for('hello.txt')}", 1024) { |_, _, &block| block.call("x") }

      slashy.fetch(id: "hello.txt")
    end
  end
end
