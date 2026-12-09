class FeatureFlag < ApplicationRecord
  validates :name, presence: true, uniqueness: true
  validate :name_is_a_known_feature

  private

  def name_is_a_known_feature
    return if name.blank? || Feature.features.key?(name.to_sym)

    errors.add(:name, :inclusion)
  end
end
