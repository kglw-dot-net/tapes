class AddIsRealToTours < ActiveRecord::Migration[8.1]
  def up
    add_column :tours, :is_real, :boolean, default: true, null: false

    execute "UPDATE tours SET is_real = 0 WHERE name = 'Not Part of a Tour'"
  end

  def down
    remove_column :tours, :is_real
  end
end
