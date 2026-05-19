require "digest"
require "openssl"
require "uri"

module SimpleDrive
  module Aws
    # AWS Signature Version 4 signer.
    #
    # The signer owns the signing headers (Host, X-Amz-Date,
    # X-Amz-Content-Sha256, Authorization)
    class SigV4Signer
      ALGORITHM = "AWS4-HMAC-SHA256".freeze
      SIGNING_OVERWRITTEN_HEADERS = %w[host x-amz-date x-amz-content-sha256 authorization].freeze

      def initialize(access_key_id:, secret_access_key:, region:, service: "s3")
        @access_key_id = access_key_id
        @secret_access_key = secret_access_key
        @region = region
        @service = service
      end

      # Returns the complete final header set to apply to the request.
      #
      # @param method  [String]   HTTP method, e.g. "GET", "PUT".
      # @param url     [URI]      Request URL with a DECODED path (raw bytes, no %xx escapes).
      # @param headers [Hash]     Caller-supplied headers. Values for Host, X-Amz-Date,
      #                           X-Amz-Content-Sha256, Authorization are dropped.
      # @param body    [String]   Request body (defaults to "").
      # @param now     [Time]     UTC time for the signature (defaults to Time.now.utc).
      # @return [Hash{String=>String}] final headers to set on the request.
      def sign(method:, url:, headers: {}, body: "", now: Time.now.utc)
        now = now.utc
        amz_date = now.strftime("%Y%m%dT%H%M%SZ")
        date_stamp = now.strftime("%Y%m%d")
        payload_hash = Digest::SHA256.hexdigest(body)

        # Override signing headers
        caller_headers = headers.reject { |name, _| SIGNING_OVERWRITTEN_HEADERS.include?(name.to_s.downcase) }
        final_headers = caller_headers.dup
        final_headers["Host"] = host_for(url)
        final_headers["X-Amz-Date"] = amz_date
        final_headers["X-Amz-Content-Sha256"] = payload_hash

        canonical_headers, signed_headers = canonicalize_headers(final_headers)
        canonical_request = [
          method.to_s.upcase,
          canonical_uri(url),
          canonical_query_string(url),
          canonical_headers,
          signed_headers,
          payload_hash
        ].join("\n")

        credential_scope = "#{date_stamp}/#{@region}/#{@service}/aws4_request"
        string_to_sign = [
          ALGORITHM,
          amz_date,
          credential_scope,
          Digest::SHA256.hexdigest(canonical_request)
        ].join("\n")

        signing_key = derive_signing_key(date_stamp)
        signature = hex_hmac_sha256(signing_key, string_to_sign)

        authorization = "#{ALGORITHM} " \
          "Credential=#{@access_key_id}/#{credential_scope}," \
          "SignedHeaders=#{signed_headers}," \
          "Signature=#{signature}"
        final_headers["Authorization"] = authorization
        final_headers
      end

      private

      def host_for(url)
        if url.port && url.port != url.default_port
          "#{url.host}:#{url.port}"
        else
          url.host
        end
      end

      def canonical_uri(url)
        path = url.path
        return "/" if path.nil? || path.empty?

        # Single-encode each segment per RFC 3986 unreserved set; do not re-encode '/'.
        path.split("/", -1).map { |segment| uri_encode_segment(segment) }.join("/")
      end

      def canonical_query_string(url)
        query = url.query
        return "" if query.nil? || query.empty?

        pairs = query.split("&").map do |pair|
          key, value = pair.split("=", 2)
          [ uri_encode_segment(URI.decode_www_form_component(key.to_s)),
            uri_encode_segment(URI.decode_www_form_component(value.to_s)) ]
        end
        pairs.sort_by { |k, v| [ k, v ] }
             .map { |k, v| "#{k}=#{v}" }
             .join("&")
      end

      def uri_encode_segment(segment)
        segment.b.gsub(/[^A-Za-z0-9\-_.~]/) do |byte|
          "%" + byte.unpack1("H2").upcase
        end
      end

      def canonicalize_headers(headers)
        normalized = headers.each_with_object({}) do |(name, value), acc|
          acc[name.to_s.downcase] = value.to_s.strip.gsub(/\s+/, " ")
        end
        sorted_names = normalized.keys.sort
        canonical = sorted_names.map { |n| "#{n}:#{normalized[n]}\n" }.join
        signed = sorted_names.join(";")
        [ canonical, signed ]
      end

      def derive_signing_key(date_stamp)
        # cache the signing key per date_stamp (date_stamp, region, service, secret)
        cached = @signing_key_cache
        return cached[:key] if cached && cached[:date_stamp] == date_stamp

        k_date = hmac_sha256("AWS4#{@secret_access_key}", date_stamp)
        k_region = hmac_sha256(k_date, @region)
        k_service = hmac_sha256(k_region, @service)
        key = hmac_sha256(k_service, "aws4_request")
        @signing_key_cache = { date_stamp: date_stamp, key: key }.freeze
        key
      end

      def hmac_sha256(key, data)
        OpenSSL::HMAC.digest("sha256", key, data)
      end

      def hex_hmac_sha256(key, data)
        OpenSSL::HMAC.hexdigest("sha256", key, data)
      end
    end
  end
end
