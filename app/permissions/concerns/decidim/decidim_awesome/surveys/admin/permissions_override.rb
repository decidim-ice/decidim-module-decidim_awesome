# frozen_string_literal: true

module Decidim
  module DecidimAwesome
    module Surveys
      module Admin
        module PermissionsOverride
          extend ActiveSupport::Concern

          included do
            alias_method :awesome_original_permissions, :permissions

            def permissions
              awesome_original_permissions
              disallow! if awesome_destroy_linked_survey?

              permission_action
            end

            private

            def awesome_destroy_linked_survey?
              return false unless permission_action.scope == :admin &&
                                  permission_action.subject == :questionnaire &&
                                  permission_action.action == :destroy

              questionnaire_id = context[:questionnaire].try(:questionnaire)&.id
              return false if questionnaire_id.blank?

              Decidim::DecidimAwesome::FollowUpQuestionnaire.exists?(decidim_questionnaire_id: questionnaire_id)
            end
          end
        end
      end
    end
  end
end
