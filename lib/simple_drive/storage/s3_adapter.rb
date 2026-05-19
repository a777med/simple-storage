# frozen_string_literal: true

require "net/http"
require "uri"

module SimpleDrive
  module Storage
    class S3Adapter
      BACKEND_NAME = "s3"

      NETWORK_ERRORS = [
        SocketError,
        IOError,
        Errno::ECONNREFUSED,
        Errno::ECONNRESET,
        Errno::EHOSTUNREACH,
        Errno::ENETUNREACH,
        Errno::ETIMEDOUT,
        Net::OpenTimeout,
        Net::ReadTimeout,
        OpenSSL::SSL::SSLError
      ].freeze

      def initialize(endpoint:, bucket:, region:, access_key_id:, secret_access_key:,
                     http_client: Net::HTTP, signer: nil)
        @endpoint = URI.parse(endpoint)
        @bucket = bucket
        @http_client = http_client
        @signer = signer || Aws::SigV4Signer.new(
          access_key_id: access_key_id,
          secret_access_key: secret_access_key,
          region: region
        )
      end

      def backend_name
        BACKEND_NAME
      end

      def store(id:, data:)
        url = url_for(id)
        headers = sign("PUT", url, body: data)
        response = send_request(Net::HTTP::Put, url, headers: headers, body: data)
        return true if success?(response)

        raise Error.new(
          "S3 store failed for id=#{id.inspect} with status #{response.code}",
          status: response.code.to_i,
          body: response.body
        )
      rescue *NETWORK_ERRORS
        raise Error, "S3 store network error for id=#{id.inspect}"
      end

      def fetch(id:)
        url = url_for(id)
        headers = sign("GET", url, body: "")
        response = send_request(Net::HTTP::Get, url, headers: headers)

        return response.body if success?(response)
        return nil if response.code.to_i == 404

        raise Error.new(
          "S3 fetch failed for id=#{id.inspect} with status #{response.code}",
          status: response.code.to_i,
          body: response.body
        )
      rescue *NETWORK_ERRORS
        raise Error, "S3 fetch network error for id=#{id.inspect}"
      end

      private

      def url_for(id)
        uri = @endpoint.dup
        base = uri.path.chomp("/")
        uri.path = "#{base}/#{@bucket}/#{StorageKey.for(id)}"
        uri
      end

      def sign(method, url, body:)
        @signer.sign(method: method, url: url, headers: {}, body: body)
      end

      def send_request(request_class, url, headers:, body: nil)
        request = request_class.new(url.request_uri)
        headers.each { |name, value| request[name] = value }
        request.body = body if body

        @http_client.start(url.host, url.port, use_ssl: url.scheme == "https") do |http|
          http.request(request)
        end
      end

      def success?(response)
        code = response.code.to_i
        code >= 200 && code < 300
      end
    end
  end
end
