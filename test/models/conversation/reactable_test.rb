require "test_helper"

class Conversation::ReactableTest < ActiveSupport::TestCase
  setup do
    @conversation = conversations(:greeting)
    @keith = users(:keith)
  end

  test "has_many reactions" do
    assert_instance_of Reaction, conversations(:ruby_version).reactions.first, "The fixture reaction should belong to its conversation"
  end

  test "#react! is idempotent" do
    @conversation.react!(@keith, "👍")
    @conversation.react!(@keith, "👍")

    assert_equal ["👍"], @conversation.user_emojis(@keith), "Reacting twice should leave one reaction"
  end

  test "#unreact! removes ONLY THE TARGET emoji" do
    @conversation.react!(@keith, "👍")
    @conversation.react!(@keith, "🎉")

    @conversation.unreact!(@keith, "👍")

    assert_equal ["🎉"], @conversation.user_emojis(@keith), "Only the unreacted emoji should be removed"
  end

  test "#unreact! leaves ANOTHER USER'S reaction" do
    @conversation.react!(@keith, "👍")
    @conversation.react!(users(:rob), "👍")

    @conversation.unreact!(@keith, "👍")

    assert_equal ["👍"], @conversation.user_emojis(users(:rob)), "Rob's reaction should survive Keith's unreact"
  end

  test "#unreact! is a no-op when the reaction is absent" do
    assert_nothing_raised { @conversation.unreact!(@keith, "👍") }
  end

  test "#user_emojis reads a PRELOADED association without querying" do
    @conversation.react!(@keith, "👍")
    @conversation.react!(@keith, "🎉")
    @conversation.reactions.load

    queries = 0
    counter = ->(_name, _start, _finish, _id, payload) {
      queries += 1 unless payload[:name] == "SCHEMA" || payload[:cached]
    }

    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      assert_equal %w[👍 🎉].sort, @conversation.user_emojis(@keith).sort, "Both emojis should be read from the preload"
    end

    assert_equal 0, queries, "A preloaded association should not query"
  end

  test "#user_emojis queries when the association is NOT PRELOADED" do
    @conversation.react!(@keith, "👍")

    assert_equal ["👍"], Conversation.find(@conversation.id).user_emojis(@keith), "The reaction should be read from the database"
  end

  test "#user_emojis is empty for a nil user" do
    @conversation.react!(@keith, "👍")

    assert_equal [], @conversation.user_emojis(nil), "A nil user has no reactions"
    @conversation.reactions.load
    assert_equal [], @conversation.user_emojis(nil), "A nil user has no reactions in a preload either"
  end

  test "reacting does not touch the conversation or its bookmarks" do
    bookmark = @conversation.bookmark!(@keith)

    assert_no_changes -> { @conversation.reload.updated_at } do
      @conversation.react!(@keith, "👍")
    end

    assert Bookmark.exists?(bookmark.id), "Reacting should leave the bookmark in place"
  end

  test "destroying the conversation destroys its reactions" do
    conversation = conversations(:ruby_version)

    assert_difference "Reaction.count", -conversation.reactions.count do
      conversation.destroy
    end
  end

  test "grouped_by_increasing_time_interval_for_user preloads reactions" do
    conversations = Conversation.grouped_by_increasing_time_interval_for_user(@keith).values.flatten

    assert conversations.any?, "Keith should have sidebar conversations"
    assert conversations.all? { it.association(:reactions).loaded? }, "Every sidebar conversation should preload reactions"
  end
end
