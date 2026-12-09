require "application_system_test_case"

class ReactionsTest < ApplicationSystemTestCase
  test "a conversation row renders the picker and the owner's selected chips" do
    user = users(:keith)
    conversation = conversations(:greeting)
    conversation.react!(user, "🎉")

    login_as(user)
    visit root_path

    row = find("#conversation-#{conversation.id}")
    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='🎉']")
    assert_no_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")
    assert_no_selector("#conversation-#{conversation.id} [data-role='react-conversation']")

    row.hover
    assert_selector("#conversation-#{conversation.id} [data-role='react-conversation']")
  end

  test "an unselected row's title uses the hover-action space while the actions are hidden" do
    user = users(:keith)
    conversation = conversations(:attachment)

    login_as(user)
    visit root_path

    row = find("#conversation-#{conversation.id}")
    title = row.find("[data-role='title']")
    title_right = page.evaluate_script("arguments[0].getBoundingClientRect().right", title)
    row_right = page.evaluate_script("arguments[0].getBoundingClientRect().right", row)

    assert_in_delta row_right, title_right, 1, "the title should extend to the row edge when the actions are hidden"
  end

  test "selecting an emoji adds a chip and clicking the chip removes it, without a reload" do
    user = users(:keith)
    conversation = conversations(:greeting)

    login_as(user)
    visit root_path

    row = find("#conversation-#{conversation.id}")
    assert_no_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")

    path_before = current_path
    row.hover
    row.find("[data-role='react-conversation']").click
    row.find("[data-role='react-emoji-conversation'][data-emoji='👍']").click

    assert_true "the chip should appear" do
      row.has_selector?("[data-role='react-chip-conversation'][data-emoji='👍']")
    end
    assert_equal path_before, current_path
    assert_true "the reaction should persist" do
      conversation.reload.user_emojis(user).include?("👍")
    end

    row.find("[data-role='react-chip-conversation'][data-emoji='👍']").click

    assert_true "the chip should disappear" do
      !row.has_selector?("[data-role='react-chip-conversation'][data-emoji='👍']")
    end
    assert_equal path_before, current_path
    assert_true "the reaction should be gone" do
      !conversation.reload.user_emojis(user).include?("👍")
    end
  end

  test "a failed fetch reverts the optimistic chip" do
    user = users(:keith)
    conversation = conversations(:greeting)

    login_as(user)
    visit root_path

    # Slow the request down so the optimistic chip is observable before the failure lands.
    page.execute_script(<<~JS)
      window.fetch = () => new Promise((resolve) => {
        setTimeout(() => resolve(new Response(null, { status: 500 })), 500)
      })
    JS

    row = find("#conversation-#{conversation.id}")
    row.hover
    row.find("[data-role='react-conversation']").click
    row.find("[data-role='react-emoji-conversation'][data-emoji='👍']").click

    assert_true "the optimistic chip should appear", wait: 1 do
      row.has_selector?("[data-role='react-chip-conversation'][data-emoji='👍']")
    end
    assert_true "the chip should revert after the failed request", wait: 3 do
      !row.has_selector?("[data-role='react-chip-conversation'][data-emoji='👍']")
    end
    assert_not conversation.reload.user_emojis(user).include?("👍")
  end

  test "a Turbo re-render of the row keeps the owner's reacted state" do
    user = users(:keith)
    conversation = conversations(:greeting)
    conversation.react!(user, "🎉")

    login_as(user)
    visit root_path

    row = find("#conversation-#{conversation.id}")
    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='🎉']")

    # Toggling the bookmark re-renders the whole nav frame; the chip must survive the morph.
    row.hover
    row.find("[data-role='bookmark']").click

    assert_selector("#conversation-#{conversation.id} [data-role='unbookmark']")
    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='🎉']")
  end

  test "rapid react and unreact stay serialized and the last click wins" do
    user = users(:keith)
    conversation = conversations(:greeting)

    login_as(user)
    visit root_path

    page.execute_script(<<~JS)
      window.__reactionFetchLog = []
      const originalFetch = window.fetch
      window.fetch = (url, options) => {
        const path = String(url)
        if (!path.endsWith("/react") && !path.endsWith("/unreact")) return originalFetch(url, options)

        const entry = { path, start: performance.now(), end: null }
        window.__reactionFetchLog.push(entry)
        const delay = window.__reactionFetchLog.length === 1 ? 500 : 0

        return new Promise((resolve, reject) => {
          setTimeout(() => {
            originalFetch(url, options).then((response) => {
              entry.end = performance.now()
              resolve(response)
            }, (error) => {
              entry.end = performance.now()
              reject(error)
            })
          }, delay)
        })
      }
    JS

    row = find("#conversation-#{conversation.id}")
    row.hover
    row.find("[data-role='react-conversation']").click
    row.find("[data-role='react-emoji-conversation'][data-emoji='👍']").click

    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")
    row.find("[data-role='react-chip-conversation'][data-emoji='👍']").click
    assert_no_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")

    assert_true "both requests should complete", wait: 5 do
      page.evaluate_script("window.__reactionFetchLog.length") == 2
    end

    log = page.evaluate_script("window.__reactionFetchLog")
    assert_operator log[1]["start"], :>=, log[0]["end"], "the second request should start after the first finishes"
    assert_true "the reaction should be gone", wait: 5 do
      !conversation.reload.user_emojis(user).include?("👍")
    end
    assert_no_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")
  end

  test "a stale failure does not overwrite newer intent" do
    user = users(:keith)
    conversation = conversations(:greeting)

    login_as(user)
    visit root_path

    page.execute_script(<<~JS)
      window.__failFirstReaction = null
      window.__firstReaction = true
      const originalFetch = window.fetch
      window.fetch = (url, options) => {
        if (String(url).endsWith("/react") && window.__firstReaction) {
          window.__firstReaction = false
          return new Promise((resolve) => {
            window.__failFirstReaction = () => resolve(new Response(null, { status: 500 }))
          })
        }
        return originalFetch(url, options)
      }
    JS

    row = find("#conversation-#{conversation.id}")
    row.hover
    row.find("[data-role='react-conversation']").click
    row.find("[data-role='react-emoji-conversation'][data-emoji='👍']").click
    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")
    assert_true "the first reaction request should be waiting", wait: 3 do
      page.evaluate_script("typeof window.__failFirstReaction === 'function'")
    end

    row.find("[data-role='react-chip-conversation'][data-emoji='👍']").click
    assert_no_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")

    row.hover
    row.find("[data-role='react-conversation']").click
    row.find("[data-role='react-emoji-conversation'][data-emoji='👍']").click
    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")

    page.execute_script("window.__failFirstReaction()")

    assert_true "the final intent should persist", wait: 5 do
      conversation.reload.user_emojis(user).include?("👍")
    end
    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")
  end

  test "a pending reaction reconciles into a Turbo-replaced row" do
    user = users(:keith)
    conversation = conversations(:greeting)

    login_as(user)
    visit root_path

    page.execute_script(<<~JS)
      window.__releaseReaction = null
      const originalFetch = window.fetch
      window.fetch = (url, options) => {
        if (!String(url).endsWith("/react")) return originalFetch(url, options)

        return new Promise((resolve, reject) => {
          window.__releaseReaction = () => originalFetch(url, options).then(resolve, reject)
        })
      }
    JS

    row = find("#conversation-#{conversation.id}")
    row.hover
    row.find("[data-role='react-conversation']").click
    row.find("[data-role='react-emoji-conversation'][data-emoji='👍']").click

    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")
    assert_true "the reaction request should be waiting", wait: 3 do
      page.evaluate_script("typeof window.__releaseReaction === 'function'")
    end

    row = find("#conversation-#{conversation.id}")
    row.hover
    row.find("[data-role='bookmark']").click

    assert_selector("#conversation-#{conversation.id} [data-role='unbookmark']")
    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")

    page.execute_script("window.__releaseReaction()")

    assert_true "the reaction should persist", wait: 5 do
      conversation.reload.user_emojis(user).include?("👍")
    end
    assert_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation'][data-emoji='👍']")
  end

  test "the panel stays inside the sidebar instead of clipping under the chat column" do
    user = users(:keith)
    conversation = conversations(:greeting)

    login_as(user)
    visit root_path

    row = find("#conversation-#{conversation.id}")
    row.hover
    row.find("[data-role='react-conversation']").click

    inside = page.evaluate_script(<<~JS)
      (() => {
        const panel = document.querySelector("#conversation-#{conversation.id} [data-role='reaction-panel']").getBoundingClientRect()
        const sidebar = document.querySelector("#nav-column").getBoundingClientRect()
        return panel.left >= sidebar.left && panel.right <= sidebar.right
      })()
    JS

    assert inside, "the reaction panel should stay within the sidebar"
  end

  test "opening a second picker closes the first" do
    user = users(:keith)
    first = conversations(:greeting)
    second = conversations(:attachment)

    login_as(user)
    visit root_path

    first_row = find("#conversation-#{first.id}")
    first_row.hover
    first_row.find("[data-role='react-conversation']").click
    assert_selector("#conversation-#{first.id} [data-role='reaction-panel']:not(.hidden)")

    second_row = find("#conversation-#{second.id}")
    second_row.hover
    second_row.find("[data-role='react-conversation']").click
    assert_selector("#conversation-#{second.id} [data-role='reaction-panel']:not(.hidden)")
    assert_no_selector("#conversation-#{first.id} [data-role='reaction-panel']:not(.hidden)", visible: :all)
  end

  test "keyboard-only use opens, navigates, selects, and closes the picker" do
    user = users(:keith)
    conversation = conversations(:greeting)

    login_as(user)
    visit root_path

    row = find("#conversation-#{conversation.id}")
    title = row.find("[data-role='title']")
    page.execute_script("arguments[0].focus()", title)
    page.send_keys(:tab)

    trigger = row.find("[data-role='react-conversation']")
    assert_equal trigger, page.active_element
    trigger.send_keys(:enter)

    assert_selector("#conversation-#{conversation.id} [data-role='reaction-panel']:not(.hidden)")
    assert_equal "👍", page.active_element[:title]

    page.send_keys(:arrow_right)
    assert_equal "❤️", page.active_element[:title]

    page.send_keys(:enter)

    assert_true "the chip should appear" do
      find("#conversation-#{conversation.id}").has_selector?("[data-role='react-chip-conversation'][data-emoji='❤️']")
    end
    assert_true "the reaction should persist" do
      conversation.reload.user_emojis(user).include?("❤️")
    end

    trigger = find("#conversation-#{conversation.id} [data-role='react-conversation']")
    trigger.send_keys(:enter)
    assert_selector("#conversation-#{conversation.id} [data-role='reaction-panel']:not(.hidden)")

    page.send_keys(:escape)
    assert_no_selector("#conversation-#{conversation.id} [data-role='reaction-panel']:not(.hidden)")
    assert_equal trigger, page.active_element
  end

  test "Escape closes a picker whose emojis are all selected" do
    user = users(:keith)
    conversation = conversations(:greeting)
    Reaction::EMOJIS.each { |emoji| conversation.react!(user, emoji) }

    login_as(user)
    visit root_path

    row = find("#conversation-#{conversation.id}")
    title = row.find("[data-role='title']")
    page.execute_script("arguments[0].focus()", title)
    page.send_keys(:tab)
    Reaction::EMOJIS.length.times { page.send_keys(:tab) }

    trigger = row.find("[data-role='react-conversation']")
    assert_equal trigger, page.active_element
    trigger.send_keys(:enter)

    assert_selector("#conversation-#{conversation.id} [data-role='reaction-panel']:not(.hidden)")
    assert_equal trigger, page.active_element
    assert_no_selector("#conversation-#{conversation.id} [data-role='reaction-panel'] [data-emoji]:not(.hidden)")

    page.send_keys(:escape)

    assert_no_selector("#conversation-#{conversation.id} [data-role='reaction-panel']:not(.hidden)")
    assert_equal trigger, page.active_element
  end

  test "the picker is operable at a touch breakpoint where hover is unavailable" do
    user = users(:keith)
    conversation = conversations(:greeting)

    login_as(user)
    visit root_path

    resize_browser_to(400, 800)
    # On a narrow screen the sidebar is an overlay drawer; open it with the hamburger.
    find("[data-role='nav-toggle']").click
    assert_selector("#nav-column", visible: true)

    row = find("#conversation-#{conversation.id}")
    # Below the md breakpoint the trigger stays visible, so a touch user never has to hover.
    row.find("[data-role='react-conversation']").click
    assert_selector("#conversation-#{conversation.id} [data-role='reaction-panel']:not(.hidden)")

    row.find("[data-role='react-emoji-conversation'][data-emoji='👍']").click

    assert_true "the chip should appear" do
      row.has_selector?("[data-role='react-chip-conversation'][data-emoji='👍']")
    end
    assert_true "the reaction should persist" do
      conversation.reload.user_emojis(user).include?("👍")
    end
  ensure
    resize_browser_to(1400, 800)
  end

  test "the flag off hides the picker and chips in the sidebar" do
    user = users(:keith)
    conversation = conversations(:greeting)
    conversation.react!(user, "🎉")
    FeatureFlag.create!(name: "chat_reactions", enabled: false)

    login_as(user)
    visit root_path

    assert_no_selector("#conversation-#{conversation.id}[data-controller='emoji-picker']")
    assert_no_selector("#conversation-#{conversation.id} [data-role='react-chip-conversation']")
  end
end
