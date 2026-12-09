require "test_helper"

class FeatureTest < ActiveSupport::TestCase

  test "should return value of feature" do
    stub_features(my_feature: true) do
      assert Feature.enabled?(:my_feature)
      assert Feature.my_feature?
    end

    stub_features(my_feature: false) do
      refute Feature.enabled?(:my_feature)
      refute Feature.my_feature?
    end
  end

  test "disabled? returns the opposite" do
    stub_features(my_feature: false) do
      refute Feature.enabled?(:my_feature)
      assert Feature.disabled?(:my_feature)
    end
  end

  test "boolean strings are read as booleans" do
    stub_features(my_feature: "true") do
      assert Feature.enabled?(:my_feature)
    end

    stub_features(my_feature: "false") do
      refute Feature.enabled?(:my_feature)
    end
  end

  test "a user's preferences can ENABLE a feature which is globally DISABLED" do
    user = users(:keith)
    user.update!(feature: { "my_feature" => true })

    stub_features(my_feature: false) do
      Current.set(user: user) do
        assert Feature.enabled?(:my_feature)
      end
    end
  end

  test "a user's preferences can DISABLE a feature which is globally ENABLED" do
    user = users(:keith)
    user.update!(feature: { "my_feature" => false })

    stub_features(my_feature: true) do
      Current.set(user: user) do
        refute Feature.enabled?(:my_feature)
      end
    end
  end

  test "password and google auth are DISABLED if HTTP header auth is ENABLED" do
    stub_features(
      http_header_authentication: true,
      password_authentication: true,
      google_authentication: true,
      microsoft_graph_authentication: true
    ) do
      assert Feature.enabled?(:http_header_authentication)
      assert Feature.http_header_authentication?
      refute Feature.enabled?(:password_authentication)
      refute Feature.password_authentication?
      refute Feature.enabled?(:google_authentication)
      refute Feature.google_authentication?
      refute Feature.enabled?(:microsoft_graph_authentication)
      refute Feature.microsoft_graph_authentication?
    end
  end

  test "password and google auth are ALLOWED if HTTP header auth is DISABLED" do

    stub_features(
      http_header_authentication: false,
      password_authentication: true,
      google_authentication: false,
      microsoft_graph_authentication: false
    ) do
      refute Feature.enabled?(:http_header_authentication)
      refute Feature.http_header_authentication?
      assert Feature.enabled?(:password_authentication)
      assert Feature.password_authentication?
      refute Feature.enabled?(:google_authentication)
      refute Feature.google_authentication?
      refute Feature.enabled?(:microsoft_graph_authentication)
      refute Feature.microsoft_graph_authentication?
    end
  end

  test "referencing a feature that does not exist raises an exception" do
    assert_raises do
      Feature.foobar?
    end
  end

  test "an admin override ENABLES a feature which is globally and per-user DISABLED" do
    user = users(:keith)
    user.update!(feature: { "chat_reactions" => false })
    FeatureFlag.create!(name: "chat_reactions", enabled: true)

    stub_features(chat_reactions: false) do
      Current.set(user: user) do
        assert Feature.enabled?(:chat_reactions)
      end
    end
  end

  test "an admin override DISABLES a feature which is globally and per-user ENABLED" do
    user = users(:keith)
    user.update!(feature: { "chat_reactions" => true })
    FeatureFlag.create!(name: "chat_reactions", enabled: false)

    stub_features(chat_reactions: true) do
      Current.set(user: user) do
        refute Feature.enabled?(:chat_reactions)
      end
    end
  end

  test "falls back to config when the feature flag lookup raises" do
    FeatureFlag.stub :find_by, ->(*) { raise ActiveRecord::StatementInvalid } do
      stub_features(chat_reactions: false) do
        refute Feature.enabled?(:chat_reactions)
      end
    end
  end

  test "falls back to config when the feature flags table is absent" do
    FeatureFlag.stub :table_name, "missing_feature_flags" do
      stub_features(chat_reactions: false) do
        refute Feature.enabled?(:chat_reactions)
      end
    end
  end

  test "feature checks use the schema cache instead of probing on every call" do
    FeatureFlag.stub :find_by, nil do
      Feature.enabled?(:chat_reactions)

      schema_queries = 0
      counter = ->(_name, _start, _finish, _id, payload) {
        schema_queries += 1 if payload[:name] == "SCHEMA"
      }

      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
        5.times { Feature.enabled?(:chat_reactions) }
      end

      assert_equal 0, schema_queries
    end
  end

  test "chat_reactions defaults to true" do
    assert Feature.enabled?(:chat_reactions)
  end
end
