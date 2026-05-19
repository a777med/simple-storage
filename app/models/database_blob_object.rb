class DatabaseBlobObject < ApplicationRecord
  validates :blob_id, presence: true, uniqueness: true
  validates :data, presence: true
end
