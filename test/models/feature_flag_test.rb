require "test_helper"

class FeatureFlagTest < ActiveSupport::TestCase
  test "is valid for a known feature name" do
    assert FeatureFlag.new(name: "chat_reactions", enabled: false).valid?
  end

  test "rejects a blank name" do
    flag = FeatureFlag.new(name: "", enabled: true)

    assert_not flag.valid?
    assert_includes flag.errors[:name], "can't be blank"
  end

  test "rejects an unknown feature name" do
    flag = FeatureFlag.new(name: "not_a_real_feature", enabled: true)

    assert_not flag.valid?
    assert_includes flag.errors[:name], "is not included in the list"
  end

  test "rejects a duplicate name" do
    FeatureFlag.create!(name: "chat_reactions", enabled: false)

    assert_not FeatureFlag.new(name: "chat_reactions", enabled: true).valid?
  end
end
