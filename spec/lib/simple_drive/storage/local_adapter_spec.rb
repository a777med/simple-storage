require "rails_helper"
require "tmpdir"

RSpec.describe SimpleDrive::Storage::LocalAdapter do
  let(:storage_root) { Dir.mktmpdir }
  let(:adapter) { described_class.new(root_path: storage_root) }

  after { FileUtils.rm_rf(storage_root) }

  include_examples "a storage adapter"

  describe "#backend_name" do
    it 'returns "local"' do
      expect(adapter.backend_name).to eq("local")
    end
  end
end
