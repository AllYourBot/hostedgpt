class AddAimlapi < ActiveRecord::Migration[8.1]
  class User < ActiveRecord::Base
    self.table_name = "users"
  end

  class APIService < ActiveRecord::Base
    self.table_name = "api_services"
  end

  URL_AIMLAPI = "https://api.aimlapi.com/v1/"

  def up
    # Same shape as AddOpenRouter: the model import matches services by name
    # ("AI/ML API"), so a user who already connected AI/ML API through the
    # settings UI under another name has that openai-driver row adopted and
    # renamed, token untouched. Everyone else gets a keyless row, which stays
    # inert until they add a key; assistants and existing services are not touched.
    User.ids.each do |user_id|
      existing = APIService.find_by(user_id:, url: URL_AIMLAPI, driver: "openai")
      if existing
        existing.update!(name: "AI/ML API") unless existing.name == "AI/ML API"
      else
        APIService.create!(user_id:, url: URL_AIMLAPI, driver: "openai", name: "AI/ML API", service_type: "AI")
      end
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
