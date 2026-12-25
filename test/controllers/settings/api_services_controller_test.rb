require "test_helper"

class Settings::APIServicesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @api_service = api_services(:keith_openai_service)
    @user = @api_service.user
    login_as @user
  end

  test "should get index" do
    get settings_api_services_url
    assert_response :success
    assert_select "table#api-services tbody tr", count: @user.api_services.count
    assert_select "p a", "Add New"
    assert_select "p#no-api-services", false
  end

  test "should get index without table if user has none" do
    @user.api_services.each { it.deleted! }
    get settings_api_services_url
    assert_response :success
    assert_select "table", count: 0
    assert_select "p a", "Add New"
    assert_select "p#no-api-services", "You have no API services configured."
  end

  test "should get new" do
    get new_settings_api_service_url
    assert_response :success
  end

  test "should create api_service" do
    params = @api_service.slice(:url, :driver).merge(name: "new service")

    assert_difference("APIService.count") do
      post settings_api_services_url, params: { api_service: params }
    end

    assert_redirected_to settings_api_services_url
    assert_equal "Saved", flash[:notice]
    assert_equal params, APIService.last.slice(:url, :driver, :name)
    assert_equal @user, APIService.last.user
  end

  test "cannot view a deleted record" do
    @api_service.deleted!
    get edit_settings_api_service_url(@api_service)
    assert_response :see_other
    assert_redirected_to settings_api_services_url
    assert_equal "The API Service could not be found", flash[:alert]
  end

  test "should get edit" do
    get edit_settings_api_service_url(@api_service)
    assert_response :success
    assert_contains_text "div#nav-container", "Your Account"
    assert_select "h1", "Editing OpenAI"
    assert_select "form"
  end

  test "form should display a DELETE button" do
    get edit_settings_api_service_url(@api_service)
    assert_response :success
    assert_contains_text "main", "Delete"
  end

  test "should not update other user's api_service" do
    original_params = api_services(:rob_other_service).slice(:name, :url)
    params = {"name": "New Name", "url": "http://new-url.com"}
    patch settings_api_service_url(api_services(:rob_other_service)), params: { api_service: params }

    assert_redirected_to settings_api_services_url
    assert_equal "The API Service could not be found", flash[:alert]
    assert_equal original_params, api_services(:rob_other_service).reload.slice(:name, :url)
  end

  test "should update api_service" do
    params = {"name" => "New Name", "url" => "http://new-url.com", "token" => "new secret token"}
    patch settings_api_service_url(@api_service), params: { api_service: params }

    assert_redirected_to settings_api_services_url
    assert_equal params, @api_service.reload.slice(:name, :url, :token)
  end

  test "destroy should soft-delete api_service" do
    assert_no_difference "APIService.count" do
      delete settings_api_service_url(@api_service)
    end

    assert @api_service.reload.deleted?
    assert_redirected_to settings_api_services_url
    assert flash[:notice].present?, "There should have been a success message"
    refute flash[:alert].present?, "There should NOT have been an error message"
  end

  test "special instruction link is visible for openai, anthropic, & groq url" do
    get edit_settings_api_service_url(api_services(:keith_openai_service))
    assert_select "button#instructions:not(.hidden)"

    get edit_settings_api_service_url(api_services(:keith_anthropic_service))
    assert_select "button#instructions:not(.hidden)"

    get edit_settings_api_service_url(api_services(:keith_groq_service))
    assert_select "button#instructions:not(.hidden)"
  end

  test "special instruction link is visible for openrouter url" do
    get edit_settings_api_service_url(api_services(:keith_openrouter_service))
    assert_select "button#instructions:not(.hidden)"
    assert_select "ol#openrouter-instructions[data-transition-target=transitionable]"
  end

  test "special instruction link is visible for aimlapi url" do
    service = users(:keith).api_services.create!(name: "AI/ML API", url: APIService::URL_AIMLAPI, driver: :openai)
    get edit_settings_api_service_url(service)
    assert_select "button#instructions:not(.hidden)"
    assert_select "ol#aimlapi-instructions[data-transition-target=transitionable]"
    assert_select "ol#aimlapi-instructions a[href='https://aimlapi.com/app/keys']"
  end

  test "special instruction link is visible for trustedrouter url" do
    service = users(:keith).api_services.create!(name: "TrustedRouter", url: APIService::URL_TRUSTEDROUTER, driver: :openai)
    get edit_settings_api_service_url(service)
    assert_select "button#instructions:not(.hidden)"
    assert_select "ol#trustedrouter-instructions[data-transition-target=transitionable]"
    assert_select "ol#trustedrouter-instructions a[href='https://trustedrouter.com/console/api-keys?utm_source=hostedgpt']"
  end

  test "aimlapi instructions block is not active for other providers" do
    get edit_settings_api_service_url(api_services(:keith_openrouter_service))
    assert_select "ol#aimlapi-instructions[data-transition-target=transitionable]", count: 0
  end

  test "trustedrouter instructions block is not active for other providers" do
    get edit_settings_api_service_url(api_services(:keith_openrouter_service))
    assert_select "ol#trustedrouter-instructions[data-transition-target=transitionable]", count: 0
  end

  test "openrouter instructions block is not active for other providers" do
    get edit_settings_api_service_url(api_services(:keith_openai_service))
    assert_select "ol#openrouter-instructions[data-transition-target=transitionable]", count: 0
  end

  test "special instruction link is NOT visible for other urls" do
    get edit_settings_api_service_url(api_services(:keith_other_service))
    assert_select "button#instructions.hidden"
  end

  test "special instruction link is visible for brave url" do
    get edit_settings_api_service_url(api_services(:keith_brave_service))
    assert_select "button#instructions:not(.hidden)"
  end

  test "test link is NOT shown for brave since it has no ai_backend" do
    get edit_settings_api_service_url(api_services(:keith_brave_service))
    assert_select "a", text: "Test", count: 0
  end

  test "test should return success and a message" do
    TestClient::RubyLLM::Chat.stub :text, "Success." do
      post settings_api_service_test_url(format: :turbo_stream, api_service_id: api_services(:keith_openai_service).id), params: { url: "https://api.openai.com/v1", token: "abc-secret123" }
      assert_response :success
      assert_contains_text "div#test_result", "Success."
    end
  end
end
