# frozen_string_literal: true

class Feature
  class << self
    def raw_features = Rails.application.config.options.features

    def features_hash = defined?(@@features_hash) && @@features_hash.present? ? @@features_hash : nil

    def features_hash=(features)
      @@features_hash = features
    end

    def features
      return features_hash if features_hash
      @@features_hash = raw_features

      if @@features_hash[:http_header_authentication]
        @@features_hash[:password_authentication] = false
        @@features_hash[:google_authentication] = false
        @@features_hash[:microsoft_graph_authentication] = false
      end

      @@features_hash
    end

    def enabled?(feature)
      admin_override = feature_flag_override(feature)
      return admin_override unless admin_override.nil?

      feature_value = if defined?(Current)
        Current.user&.feature&.dig(feature.to_s)
      end

      begin
        feature_value = feature_value.to_s.presence || features.fetch(feature.to_sym)
      rescue KeyError
        raise KeyError, "You attempted to reference the Feature '#{feature}' but this is not configured within options.yml. Did you typo a feature name?"
      end

      feature_value.to_b
    end

    def disabled?(feature) = !enabled?(feature)

    def method_missing(method_name, *arguments, &block)
      if method_name.to_s.end_with?("?")
        enabled?(method_name.to_s.chomp("?"))
      else
        super
      end
    end

    private

    def feature_flag_override(feature)
      return nil unless feature_flags_table_exists?

      FeatureFlag.find_by(name: feature.to_s)&.enabled
    rescue ActiveRecord::NoDatabaseError, ActiveRecord::ConnectionNotEstablished, ActiveRecord::StatementInvalid
      nil
    end

    def feature_flags_table_exists?
      # Initializers read features before autoloading is ready; removing this breaks boot.
      return false unless defined?(FeatureFlag)

      ActiveRecord::Base.connection.schema_cache.data_source_exists?(FeatureFlag.table_name)
    rescue ActiveRecord::NoDatabaseError, ActiveRecord::ConnectionNotEstablished, ActiveRecord::StatementInvalid
      false
    end
  end
end
