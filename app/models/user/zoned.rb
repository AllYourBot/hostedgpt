module User::Zoned
  extend ActiveSupport::Concern

  included do
    store_accessor :preferences, :time_zone

    # Only when preferences change: reading time_zone turns nil preferences into {}.
    validate :time_zone_is_known, if: :will_save_change_to_preferences?
  end

  def zone = Time.find_zone(time_zone) || Time.zone_default

  private

  # Any zone Rails knows, as the select offers some US zones by their IANA name ("America/Adak").
  def time_zone_is_known
    errors.add(:time_zone, :inclusion) if time_zone.present? && Time.find_zone(time_zone).nil?
  end
end
