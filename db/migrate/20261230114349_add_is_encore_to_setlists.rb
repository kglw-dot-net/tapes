class AddIsEncoreToSetlists < ActiveRecord::Migration[8.1]
  def up
    add_column :setlists, :is_encore, :boolean, default: false, null: false

    execute <<~SQL
      DELETE FROM setlists WHERE NOT EXISTS (SELECT 1 FROM set_songs WHERE set_songs.setlist_id = setlists.id)
    SQL

    select_rows("SELECT show_id, MIN(id) FROM setlists WHERE setnumber = 0 GROUP BY show_id").each do |show_id, encore_id|
      show_id = show_id.to_i
      encore_id = encore_id.to_i
      last_set = select_value("SELECT MAX(setnumber) FROM setlists WHERE show_id = #{show_id} AND setnumber > 0").to_i

      execute "UPDATE set_songs SET setlist_id = #{encore_id} WHERE setlist_id IN (SELECT id FROM setlists WHERE show_id = #{show_id} AND setnumber = 0)"
      execute "DELETE FROM setlists WHERE show_id = #{show_id} AND setnumber = 0 AND id <> #{encore_id}"
      execute "UPDATE setlists SET setnumber = #{last_set + 1}, is_encore = 1 WHERE id = #{encore_id}"
    end
  end

  def down
    execute "UPDATE setlists SET setnumber = 0 WHERE is_encore = 1"
    remove_column :setlists, :is_encore
  end
end
