require "rails_helper"

RSpec.describe SimpleDrive::Storage::DatabaseAdapter do
  let(:adapter) { described_class.new }

  include_examples "a storage adapter"

  describe "#backend_name" do
    it 'returns "database"' do
      expect(adapter.backend_name).to eq("database")
    end
  end
end
