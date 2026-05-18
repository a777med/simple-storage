class CreateBlobEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :blob_entries do |t|
      t.string :blob_id, null: false
      t.string :storage_backend, null: false
      t.integer :size_bytes, null: false
      t.string :checksum, null: false

      t.timestamps
    end
    add_index :blob_entries, :blob_id, unique: true
  end
end
