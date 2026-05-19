module SimpleDrive
  module Storage
    class DatabaseAdapter
      BACKEND_NAME = "database"

      def backend_name
        BACKEND_NAME
      end

      def store(id:, data:)
        DatabaseBlobObject.create!(
          blob_id: id,
          data: data
        )

        true
      end

      def fetch(id:)
        DatabaseBlobObject.find_by(blob_id: id)&.data
      end
    end
  end
end
