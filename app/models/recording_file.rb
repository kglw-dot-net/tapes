class RecordingFile < ApplicationRecord
  belongs_to :recording, optional: false

  scope :matching_format, ->(format) {
    where("name LIKE ?", "%#{format}")
  }

  def self.download_url(identifier, name)
    path = [ identifier, *name.to_s.split("/") ].map { |segment| ERB::Util.url_encode(segment) }.join("/")
    "https://archive.org/download/#{path}"
  end

  def url
    self.class.download_url(recording_id, name)
  end
end
