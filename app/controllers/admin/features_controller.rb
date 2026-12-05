class Admin::FeaturesController < Admin::ApplicationController
  ADMIN_VISIBLE_FEATURES = [:chat_reactions].freeze

  def index
    @overrides = FeatureFlag.all.index_by(&:name)
    @features = Feature.features.keys.select { |name| ADMIN_VISIBLE_FEATURES.include?(name) }.sort
  end

  def update
    flag = FeatureFlag.find_or_initialize_by(name: params[:name])
    flag.enabled = ActiveModel::Type::Boolean.new.cast(params[:enabled])

    if flag.save
      redirect_to admin_features_path, notice: I18n.t("app.flashes.admin.features.saved"), status: :see_other
    else
      redirect_to admin_features_path, alert: flag.errors.full_messages.to_sentence, status: :see_other
    end
  end
end
