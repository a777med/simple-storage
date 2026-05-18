class BlobEntry < ApplicationRecord
  validates :blob_id, presence: true, uniqueness: true
  validates :storage_backend, presence: true
  validates :size_bytes, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :checksum, presence: true
end
