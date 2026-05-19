require "rails_helper"

RSpec.describe SimpleDrive::Aws::SigV4Signer do
  # https://docs.aws.amazon.com/AmazonS3/latest/API/sig-v4-header-based-auth.html
  let(:access_key_id) { "AKIAIOSFODNN7EXAMPLE" }
  let(:secret_access_key) { "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY" }
  let(:region) { "us-east-1" }
  let(:now) { Time.utc(2013, 5, 24, 0, 0, 0) }

  let(:signer) do
    described_class.new(
      access_key_id: access_key_id,
      secret_access_key: secret_access_key,
      region: region
    )
  end

  describe "#sign" do
    context "with a ranged GET and an empty body" do
      # GET /test.txt against examplebucket.s3.amazonaws.com with Range: bytes=0-9, empty body.
      let(:url) { URI.parse("https://examplebucket.s3.amazonaws.com/test.txt") }
      let(:headers) { { "Range" => "bytes=0-9" } }

      it "produces AWS Authorization, X-Amz-Date, and X-Amz-Content-Sha256" do
        result = signer.sign(method: "GET", url: url, headers: headers, body: "", now: now)

        expect(result["X-Amz-Date"]).to eq("20130524T000000Z")
        expect(result["X-Amz-Content-Sha256"])
          .to eq("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        expect(result["Authorization"]).to eq(
          "AWS4-HMAC-SHA256 " \
          "Credential=AKIAIOSFODNN7EXAMPLE/20130524/us-east-1/s3/aws4_request," \
          "SignedHeaders=host;range;x-amz-content-sha256;x-amz-date," \
          "Signature=f0e8bdb87c964420e857bd35b5d6ed310bd44f0170aba48dd91039c6036bdb41"
        )
      end
    end

    context "with a PUT body and Date plus storage-class headers" do
      # PUT /test$file.text against examplebucket.s3.amazonaws.com with body "Welcome to Amazon S3."
      let(:url) { URI.parse("https://examplebucket.s3.amazonaws.com/test$file.text") }
      let(:headers) do
        {
          "Date" => "Fri, 24 May 2013 00:00:00 GMT",
          "x-amz-storage-class" => "REDUCED_REDUNDANCY"
        }
      end
      let(:body) { "Welcome to Amazon S3." }

      it "produces AWS Authorization, X-Amz-Date, and X-Amz-Content-Sha256" do
        result = signer.sign(method: "PUT", url: url, headers: headers, body: body, now: now)

        expect(result["X-Amz-Date"]).to eq("20130524T000000Z")
        expect(result["X-Amz-Content-Sha256"])
          .to eq("44ce7dd67c959e0d3524ffac1771dfbba87d2b6b4b4e99e42034a8b803f8b072")
        expect(result["Authorization"]).to eq(
          "AWS4-HMAC-SHA256 " \
          "Credential=AKIAIOSFODNN7EXAMPLE/20130524/us-east-1/s3/aws4_request," \
          "SignedHeaders=date;host;x-amz-content-sha256;x-amz-date;x-amz-storage-class," \
          "Signature=98ad721746da40c64f1a55b78f14c238d841ea1380cd77a1b5971af0ece108bd"
        )
      end
    end

    it "produces different signatures for different `now:` values" do
      first = signer.sign(method: "GET", url: url, headers: {}, body: "", now: now)
      second = signer.sign(
        method: "GET",
        url: url,
        headers: {},
        body: "",
        now: now + 60
      )

      expect(first["Authorization"]).not_to eq(second["Authorization"])
    end
  end
end
