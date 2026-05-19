class CreateDatabaseBlobObjects < ActiveRecord::Migration[8.1]
  def change
    create_table :database_blob_objects do |t|
      t.string :blob_id, null: false
      t.binary :data, null: false

      t.timestamps
    end

    add_index :database_blob_objects, :blob_id, unique: true
  end
end
