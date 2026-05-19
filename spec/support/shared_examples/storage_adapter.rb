RSpec.shared_examples "a storage adapter" do
  describe "the storage adapter contract" do
    it "round-trips bytes byte-for-byte through store then fetch" do
      adapter.store(id: "hello.txt", data: "Hello, world!")
      expect(adapter.fetch(id: "hello.txt")).to eq("Hello, world!")
    end

    it "returns nil when fetching an unstored id" do
      expect(adapter.fetch(id: "never-stored.txt")).to be_nil
    end

    it "exposes a non-empty String backend_name" do
      expect(adapter.backend_name).to be_a(String)
      expect(adapter.backend_name).not_to be_empty
    end
  end
end
