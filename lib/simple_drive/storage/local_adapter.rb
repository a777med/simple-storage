require "digest"
require "fileutils"

module SimpleDrive
  module Storage
    class LocalAdapter
      def initialize(root_path:)
        @root_path = Pathname.new(root_path)
      end

      def store(id:, data:)
        path = path_for(id)
        FileUtils.mkdir_p(path.dirname)
        File.binwrite(path, data)
        true
      end

      def fetch(id:)
        path = path_for(id)
        return nil unless path.file?

        File.binread(path)
      end

      private

      attr_reader :root_path

      def path_for(id)
        digest = Digest::SHA256.hexdigest(id.to_s)
        root_path.join(digest[0..1], digest)
      end
    end
  end
end
