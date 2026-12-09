require "test_helper"
require_relative "../../db/migrate/20261209120000_add_aimlapi"

class AddAimlapiMigrationTest < ActiveSupport::TestCase
  setup do
    @user = users(:taylor)
  end

  test "creates a keyless AI/ML API service for users without one" do
    AddAimlapi.new.up
    service = @user.api_services.find_by(url: APIService::URL_AIMLAPI)
    assert service
    assert_equal "AI/ML API", service.name
    assert_equal "openai", service.driver
    assert_equal "AI", service.service_type
    assert_nil service.token
  end

  test "leaves an existing user's services, tokens and assistants as they were" do
    services_before = @user.api_services.order(:id).map { [it.id, it.name, it.url, it.driver, it.token] }
    assistants_before = @user.assistants.order(:id).map { [it.id, it.language_model_id] }

    AddAimlapi.new.up

    assert_equal services_before, @user.api_services.where.not(url: APIService::URL_AIMLAPI).order(:id).map { [it.id, it.name, it.url, it.driver, it.token] }
    assert_equal assistants_before, @user.assistants.reload.order(:id).map { [it.id, it.language_model_id] }
  end

  test "adopts a service the user already pointed at AI/ML API, keeping the token" do
    custom = @user.api_services.create!(name: "My AIML", url: APIService::URL_AIMLAPI, driver: :openai, token: "aiml-key")

    AddAimlapi.new.up

    assert_equal 1, @user.api_services.where(url: APIService::URL_AIMLAPI).count
    assert_equal "AI/ML API", custom.reload.name
    assert_equal "aiml-key", custom.token
  end

  test "is idempotent" do
    2.times { AddAimlapi.new.up }
    assert_equal 1, @user.api_services.where(url: APIService::URL_AIMLAPI).count
  end
end
