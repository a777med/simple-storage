require "rails_helper"

RSpec.describe SimpleDrive::StorageKey do
  describe ".for" do
    it "returns the README's worked example: hello.txt -> 73/734c..." do
      # SHA256("hello.txt") =
      #   734cad14909bedfafb5b273b6b0eb01fbfa639587d217f78ce9639bba41f4415
      key = described_class.for("hello.txt")
      expect(key).to eq(
        "73/" \
        "734cad14909bedfafb5b273b6b0eb01fbfa639587d217f78ce9639bba41f4415"
      )
    end

    it "treats path-like ids as opaque bytes, not paths" do
      # The slash is just a byte inside the input; the output remains "<2 hex chars>/<full digest>".
      key = described_class.for("folder/hello.txt")
      expect(key).to match(%r{\A[0-9a-f]{2}/[0-9a-f]{64}\z})
      expect(key).not_to include("folder")
    end

    it "is stable across unicode and traversal-style inputs" do
      key = described_class.for("../../etc/pässwd")
      expect(key).to match(%r{\A[0-9a-f]{2}/[0-9a-f]{64}\z})
      expect(described_class.for("../../etc/pässwd")).to eq(key)
    end
  end
end
