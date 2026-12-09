require "test_helper"

class ReactionTest < ActiveSupport::TestCase
  # Association tests

  test "belongs_to user" do
    assert_equal users(:keith), reactions(:ruby_version_celebration).user, "The fixture reaction should belong to Keith"
  end

  test "belongs_to conversation" do
    assert_equal conversations(:ruby_version), reactions(:ruby_version_celebration).conversation, "The fixture reaction should belong to its conversation"
  end

  # Creation tests

  test "create with minimal possible attributes" do
    assert_nothing_raised do
      Reaction.create!(user: users(:keith), conversation: conversations(:greeting), emoji: "👍")
    end
  end

  test "new enforces all required attributes and the fixed emoji set" do
    reaction = Reaction.new
    reaction.valid?
    assert_equal ["must exist"], reaction.errors[:user], "A user is required"
    assert_equal ["must exist"], reaction.errors[:conversation], "A conversation is required"
    assert_includes reaction.errors[:emoji], "can't be blank", "An emoji is required"

    reaction = Reaction.new(user: users(:keith), conversation: conversations(:greeting), emoji: "🚀")
    reaction.valid?
    assert_equal ["is not included in the list"], reaction.errors[:emoji], "An emoji outside the set should be rejected"
  end

  test "create with a DUPLICATE user, conversation, and emoji is rejected" do
    existing = reactions(:ruby_version_celebration)
    duplicate = Reaction.new(user: existing.user, conversation: existing.conversation, emoji: existing.emoji)

    assert_not duplicate.valid?, "A duplicate reaction should be invalid"
    assert_equal ["has already been taken"], duplicate.errors[:user_id], "The duplicate should fail uniqueness"
  end

  test "create with the same emoji from a DIFFERENT USER succeeds" do
    existing = reactions(:ruby_version_celebration)

    assert_nothing_raised do
      Reaction.create!(user: users(:rob), conversation: existing.conversation, emoji: existing.emoji)
    end
  end

  test "create with a DIFFERENT EMOJI from the same user succeeds" do
    existing = reactions(:ruby_version_celebration)

    assert_nothing_raised do
      Reaction.create!(user: existing.user, conversation: existing.conversation, emoji: "👍")
    end
  end
end
