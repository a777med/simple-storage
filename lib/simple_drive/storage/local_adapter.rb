# frozen_string_literal: true

require "fileutils"

module SimpleDrive
  module Storage
    class LocalAdapter
      BACKEND_NAME = "local"

      def initialize(root_path:)
        @root_path = Pathname.new(root_path)
      end

      def backend_name
        BACKEND_NAME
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
        root_path.join(StorageKey.for(id))
      end
    end
  end
end
