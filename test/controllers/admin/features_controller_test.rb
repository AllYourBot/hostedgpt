require "test_helper"

class Admin::FeaturesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:keith)
    @user = users(:rob)
  end

  test "should list only the reactions feature for an admin" do
    login_as @admin
    get admin_features_url
    assert_response :success
    assert_select "#features tbody tr", 1
    assert_select "#features tr#feature_chat_reactions", 1, "The reactions feature should be listed"
    assert_select "input[type='checkbox'][name='enabled'][id='enabled_chat_reactions'][checked]", 1
    assert_select "input[type='hidden'][name='enabled'][value='false']", 1
  end

  test "should return not found for index when user IS NOT an admin" do
    login_as @user
    get admin_features_url
    assert_response :not_found
  end

  test "an admin can disable and re-enable reactions" do
    login_as @admin
    patch admin_feature_url("chat_reactions"), params: { enabled: "false" }

    assert_redirected_to admin_features_url
    assert_equal false, FeatureFlag.find_by(name: "chat_reactions").enabled
    Current.set(user: nil) { refute Feature.enabled?(:chat_reactions) }

    patch admin_feature_url("chat_reactions"), params: { enabled: "true" }

    assert_redirected_to admin_features_url
    assert_equal true, FeatureFlag.find_by(name: "chat_reactions").enabled
    Current.set(user: nil) { assert Feature.enabled?(:chat_reactions) }
  end

  test "an update with NO enabled param disables the feature" do
    login_as @admin
    patch admin_feature_url("chat_reactions")

    assert_redirected_to admin_features_url
    assert_equal false, FeatureFlag.find_by(name: "chat_reactions").enabled, "A missing param should store false, not null"
  end

  test "should return not found for update when user IS NOT an admin" do
    login_as @user
    assert_no_difference "FeatureFlag.count" do
      patch admin_feature_url("chat_reactions"), params: { enabled: "false" }
    end
    assert_response :not_found
  end

  test "an unknown feature name is rejected" do
    login_as @admin
    assert_no_difference "FeatureFlag.count" do
      patch admin_feature_url("not_a_feature"), params: { enabled: "false" }
    end
    assert_redirected_to admin_features_url
    assert flash[:alert].present?, "There should be a flash alert"
  end

  test "a known feature outside the admin allowlist is rejected" do
    login_as @admin
    assert_no_difference "FeatureFlag.count" do
      patch admin_feature_url("registration"), params: { enabled: "false" }
    end
    assert_redirected_to admin_features_url
    assert flash[:alert].present?, "There should be a flash alert"
    assert_nil FeatureFlag.find_by(name: "registration")
  end
end
