class Tour < ApplicationRecord
  has_many :shows

  def short_name = name.sub(/\A\d{4} /, "")
end
