require "rails_helper"
require Rails.root.join("lib/simple_drive/storage/local_adapter")
require "tmpdir"

RSpec.describe SimpleDrive::Storage::LocalAdapter do
  describe "#store and #fetch" do
    it "stores and retrieves binary data by id" do
      Dir.mktmpdir do |dir|
        adapter = described_class.new(root_path: dir)
        adapter.store(id: "hello.txt", data: "Hello")
        expect(adapter.fetch(id: "hello.txt")).to eq("Hello")
      end
    end
  end
end
